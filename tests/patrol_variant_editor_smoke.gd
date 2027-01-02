extends SceneTree

const EDITOR_SCENE := preload("res://scenes/level_editor.tscn")
const VARIANTS := ["armored", "sniper_only", "drowns", "lava_proof", "normal"]

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var editor := EDITOR_SCENE.instantiate() as LevelEditor
	root.add_child(editor)
	current_scene = editor
	await process_frame
	var patrol := editor.draft.find_first_object_of_type("patrol_enemy")
	_test_schema(editor.draft.to_dictionary())
	editor.call("_select_object", patrol["id"])
	editor.inspector_button.pressed.emit()
	await process_frame
	for kind: String in VARIANTS:
		await _test_choice(editor, kind)
	editor.queue_free()
	await editor.tree_exited
	if failures.is_empty():
		print("PATROL_VARIANT_EDITOR_SMOKE_OK")
		quit(0)
		return
	for failure: String in failures:
		push_error(failure)
	quit(1)


func _test_schema(level: Dictionary) -> void:
	for patrol: Dictionary in level["objects"]:
		if patrol["type"] != "patrol_enemy":
			continue
		var original := LevelDataCodec.encode(level)
		_expect(original.ok and not patrol.has("variant"), "Legacy patrol gained a variant.")
		patrol["variant"] = "normal"
		_expect(LevelDataCodec.encode(level).text == original.text, "Normal changed legacy JSON.")
		patrol["variant"] = "crush_only"
		var legacy := LevelDataCodec.decode_text(JSON.stringify(level))
		_expect(legacy.ok and legacy.data == original.data, "Legacy patrol did not become normal.")
		for invalid: Variant in ["unknown", "", 1, null]:
			patrol["variant"] = invalid
			_expect(not LevelDataCodec.encode(level).ok, "Accepted variant %s." % str(invalid))
		patrol.erase("variant")
		patrol.erase("speed")
		patrol["type"] = "shove_enemy"
		_expect(LevelDataCodec.encode(level).ok, "Invalid shove fixture.")
		patrol["variant"] = "armored"
		_expect(not LevelDataCodec.encode(level).ok, "Shove enemy accepted a patrol variant.")
		return


func _test_choice(editor: LevelEditor, kind: String) -> void:
	var options := _variant_options(editor)
	if not is_instance_valid(options):
		failures.append("Patrol inspector has no variant selector.")
		return
	var before := editor.draft.to_dictionary()
	var ids: Array = []
	for index in options.item_count:
		ids.append(options.get_item_metadata(index))
	if ids.size() != VARIANTS.size() or kind not in ids:
		failures.append("Unexpected patrol variants: %s." % [ids])
		return
	options.item_selected.emit(ids.find(kind))
	var patrol := editor.draft.find_object(editor.selected_id)
	_expect(patrol.get("variant", "normal") == kind, "Draft lost %s." % kind)
	editor.call("_undo")
	_expect(editor.draft.to_dictionary() == before, "Undo failed for %s." % kind)
	editor.call("_redo")
	await process_frame
	options = _variant_options(editor)
	_expect(options.get_item_metadata(options.selected) == kind, "Redo lost %s." % kind)
	_expect(
		editor.inspector_panel.get_global_rect().encloses(options.get_global_rect()),
		"Variant selector extends beyond the inspector."
	)
	await _test_playtest(editor, patrol["id"], kind)


func _test_playtest(editor: LevelEditor, patrol_id: String, kind: String) -> void:
	editor.test_button.pressed.emit()
	await process_frame
	var runtime := editor.playtest_runtime
	if not is_instance_valid(runtime):
		failures.append("Playtest failed for %s." % kind)
		return
	var enemy := runtime.get_level_object(patrol_id) as PatrolEnemy
	_expect(is_instance_valid(enemy) and enemy.variant_id == kind, "Playtest lost %s." % kind)
	if kind != "normal":
		_expect(editor.inspector_hint.text in runtime.get_help_text(), "Missing hint for " + kind)
	editor.return_button.pressed.emit()
	await process_frame


func _variant_options(editor: LevelEditor) -> OptionButton:
	for row: Node in editor.properties.get_children():
		if row is HBoxContainer and row.get_child(0).text == "ВАРИАНТ":
			return row.get_child(1) as OptionButton
	return null


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
