extends SceneTree

const EDITOR := preload("res://scenes/level_editor.tscn")

var failures: Array[String] = []
var editor: LevelEditor


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	editor = EDITOR.instantiate()
	root.add_child(editor)
	editor.draft.replace(LevelDataCodec.load_file("res://levels/arena_08.json").data)
	editor._select_object("player_start")
	editor._toggle_inspector()
	await process_frame
	_expect(_property("ПРУЖИНИТ") == null, "Player spawn offered a bounce setting.")
	for id: String in ["left_floor", "bridge_1", "lift_1", "catapult_1"]:
		await _enable_bounce(id)
	_check_saved_level()
	editor.draft.replace(LevelDataCodec.load_file("res://levels/arena_12.json").data)
	await _enable_bounce("gate")
	await _enable_bounce("approach_platform")
	await _change_collision()
	await _test_borders()
	_check_saved_level()
	editor.free()
	if failures.is_empty():
		print("BOUNCY_EDITOR_SMOKE_OK")
		quit(0)
		return
	for failure in failures:
		push_error(failure)
	quit(1)


func _enable_bounce(id: String) -> void:
	editor._select_object(id)
	await process_frame
	var toggle := _property("ПРУЖИНИТ") as CheckButton
	if not is_instance_valid(toggle):
		failures.append("Missing bounce control for " + id)
		return
	_expect(not toggle.button_pressed, "Unexpected bounce by default for " + id)
	var original := editor.draft.find_object(id)
	toggle.button_pressed = true
	var changed := editor.draft.find_object(id)
	_expect(changed == original.merged({"bouncy": true}), "Wrong bounce edit for " + id)
	editor._undo()
	_expect(editor.draft.find_object(id) == original, "Undo lost properties for " + id)
	editor._redo()
	await process_frame
	var restored := _property("ПРУЖИНИТ") as CheckButton
	_expect(restored.button_pressed, "Redo did not restore the bounce control for " + id)
	restored.button_pressed = false
	_expect(editor.draft.find_object(id) == original, "Disabling bounce left a flag on " + id)
	editor._undo()
	await process_frame


func _change_collision() -> void:
	var options := _property("COLLISION") as OptionButton
	for index in options.item_count:
		if options.get_item_metadata(index).get("shoot_through", false):
			options.item_selected.emit(index)
			break
	await process_frame
	var platform := editor.draft.find_object(editor.selected_id)
	_expect(platform.get("shoot_through", false), "One-way platform did not become a grate.")
	_expect(platform.get("bouncy", false), "Changing collision type cleared bounce.")


func _test_borders() -> void:
	editor.settings_button.pressed.emit()
	await process_frame
	var panel := editor.settings_panel
	var original: Dictionary = editor.draft.to_dictionary().canvas
	for key: String in LevelObjectCatalog.BOUNCY_BORDERS:
		var name: String = LevelObjectCatalog.BOUNCY_BORDERS[key]
		var toggle := panel.get_node("BouncyBorders/" + name) as CheckButton
		_expect(toggle.is_visible_in_tree(), "Missing toggle for " + name)
		_expect(panel.get_global_rect().encloses(toggle.get_global_rect()), "Clipped " + name)
		_expect(not toggle.button_pressed, "Unexpected bounce by default for " + name)
		toggle.button_pressed = true
		_expect(editor.draft.to_dictionary().canvas == original.merged({key: true}), "Wrong " + key)
		editor._undo()
		_expect(not toggle.button_pressed, "Stale toggle after undo for " + name)
		editor._redo()
		_expect(toggle.button_pressed, "Stale toggle after redo for " + name)
		toggle.button_pressed = false
		_expect(editor.draft.to_dictionary().canvas == original, "Reset left " + key)
		toggle.button_pressed = true
		original[key] = true
	editor._close_panel()


func _check_saved_level() -> void:
	var available := LevelStorage.next_available_level_id("bouncy_editor_smoke")
	if not available.ok:
		failures.append("Could not allocate a temporary level ID.")
		return
	editor.draft.set_root_value("level_id", available.data)
	var level := editor.draft.to_dictionary()
	editor.save_button.pressed.emit()
	if editor.draft.is_dirty():
		failures.append("Could not save bouncy level: " + editor.notice_text)
		return
	var loaded := LevelStorage.load_user_level(level.level_id)
	DirAccess.remove_absolute(available.path)
	_expect(loaded.ok and loaded.data == level, "Saving and reloading lost surface settings.")


func _property(label: String) -> Control:
	for row: Node in editor.properties.get_children():
		if row.get_child(0).text == label:
			return row.get_child(1)
	return null


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
