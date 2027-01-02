extends SceneTree

const EDITOR := preload("res://scenes/level_editor.tscn")
const MOUSE := preload("res://tests/editor_canvas_input.gd")

var editor: LevelEditor
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	editor = EDITOR.instantiate()
	root.add_child(editor)
	current_scene = editor
	await process_frame
	await _test_ice()
	_test_liquids()
	await _test_piston()
	await _test_playtest()
	editor.free()
	if failures.is_empty():
		print("OBJECT_TOOLS_SMOKE_OK")
		quit(0)
		return
	for failure in failures:
		push_error(failure)
	quit(1)


func _test_ice() -> void:
	_key(KEY_I)
	_expect(editor.ice_button.button_pressed, "Ice shortcut did not select the tool.")
	MOUSE.drag(editor.canvas, Vector2(220, 180), Vector2(340, 200))
	await process_frame
	var ice := editor.draft.find_object(editor.selected_id)
	_expect(ice.type == "solid_rect" and ice.get("ice", false), "Ice preset lost its flag.")
	var options := _options("COLLISION")
	_expect(options.text == "ICE", "Inspector did not recognize ice.")
	options.item_selected.emit(2)
	await process_frame
	var grate := editor.draft.find_object(editor.selected_id)
	_expect(grate.shoot_through and not grate.has("ice"), "Grate kept the ice flag.")
	_options("COLLISION").item_selected.emit(3)
	_expect(editor.draft.find_object(editor.selected_id) == ice, "Switching back to ice failed.")


func _test_liquids() -> void:
	_key(KEY_W)
	_expect(editor.water_button.button_pressed, "Water shortcut did not select the tool.")
	MOUSE.drag(editor.canvas, Vector2(100, 400), Vector2(220, 480))
	_key(KEY_Q)
	MOUSE.drag(editor.canvas, Vector2(220, 440), Vector2(260, 440))
	var water := editor.draft.find_object(editor.selected_id)
	_expect(water.type == "water" and water.rect == [100, 400, 160, 80], "Water resize failed.")
	var hit := editor.canvas._hit_test(Vector2(150, 450))
	_expect(hit.get("type") == "player_spawn", "Water blocked selection of the player.")
	_key(KEY_L)
	_expect(editor.lava_button.button_pressed, "Lava shortcut did not select the tool.")
	MOUSE.drag(editor.canvas, Vector2(440, 400), Vector2(520, 500))
	var lava := editor.draft.find_object(editor.selected_id)
	_expect(lava.type == "lava" and lava.rect == [440, 400, 80, 100], "Lava placement failed.")
	editor._undo()
	_expect(editor.draft.find_object(lava.id).is_empty(), "Undo did not remove lava.")
	editor._redo()


func _test_piston() -> void:
	_key(KEY_T)
	_expect(editor.piston_button.button_pressed, "Piston shortcut did not select the tool.")
	MOUSE.press(editor.canvas, Vector2(680, 300))
	_key(KEY_Q)
	await process_frame
	var options := _options("TRAVEL")
	_expect(options.item_count == 4, "Piston does not offer four directions.")
	for index in options.item_count:
		if options.get_item_metadata(index) == "up":
			options.item_selected.emit(index)
			break
	MOUSE.drag(editor.canvas, Vector2(680, 164), Vector2(680, 0))
	var piston := editor.draft.find_object(editor.selected_id)
	_expect(
		piston.type == "piston" and piston.get("travel_direction") == "up", "Lost upward travel."
	)
	_expect(piston.get("travel_distance") == 258, "Upward stop did not clamp at the ceiling.")
	var corridor := editor.canvas._bounds_for_object(piston)
	_expect(corridor == Rect2(640, 32, 80, 278), "Piston corridor missed its upper stop.")
	editor._undo()
	_expect(not editor.draft.find_object(piston.id).has("travel_distance"), "Lost default stroke.")
	editor.pressure_plate_button.pressed.emit()
	MOUSE.drag(editor.canvas, Vector2(240, 460), Vector2(320, 480))
	var target := editor.canvas._hit_test_link_target(Vector2(680, 220))
	editor._on_link_target_requested(target.get("id", ""))
	var plate := editor.draft.find_object(editor.selected_id)
	_expect(plate.get("target_id") == piston.id, "Plate could not target the piston.")


func _test_playtest() -> void:
	var data := editor.draft.to_dictionary()
	var result := LevelDataCodec.encode(data)
	_expect(result.ok, "Cannot export the edited arena: %s" % [result.errors])
	if not result.ok:
		return
	_expect(LevelDataCodec.decode_text(result.text).data == data, "Round trip changed the draft.")
	editor._start_playtest()
	await physics_frame
	var arena := editor.playtest_runtime
	_expect(is_instance_valid(arena) and arena.level_loaded, "Could not play the edited arena.")
	if is_instance_valid(arena) and arena.level_loaded:
		for object: Dictionary in data.objects:
			var node := arena.get_level_object(object.id)
			_expect(is_instance_valid(node), "Playtest lost %s." % object.id)
			if object.get("ice", false):
				_expect((node as LevelSolidRect).is_ice, "Playtest lost the ice flag.")
	editor._stop_playtest()
	await process_frame
	_expect(editor.draft.to_dictionary() == data, "Playtest changed the draft.")


func _options(label: String) -> OptionButton:
	for row: Node in editor.properties.get_children():
		if row.get_child(0).text == label:
			return row.get_child(1) as OptionButton
	return null


func _key(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	editor._unhandled_key_input(event)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
