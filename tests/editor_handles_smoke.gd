extends SceneTree

const EDITOR := preload("res://scenes/level_editor.tscn")
const MOUSE := preload("res://tests/editor_canvas_input.gd")
const TRAJECTORY := preload("res://scripts/editor/catapult_trajectory.gd")
const CATALOG := preload("res://scripts/levels/level_object_catalog.gd")

var failures: Array[String] = []
var editor: LevelEditor
var canvas: LevelEditorCanvas
var draft: LevelDraft


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	editor = EDITOR.instantiate()
	root.add_child(editor)
	current_scene = editor
	canvas = editor.canvas
	draft = editor.draft
	await process_frame
	_test_sides_and_corners()
	await _test_cancel()
	_test_mechanism_size()
	await _test_travel()
	_test_horizontal_travel()
	await _test_aim()
	_test_detection()
	_test_spike_edges()
	_test_attached_edit()
	editor.free()
	if failures.is_empty():
		print("EDITOR_HANDLES_SMOKE_OK")
		quit(0)
		return
	for failure in failures:
		push_error(failure)
	quit(1)


func _select(object: Dictionary, extras: Array = []) -> void:
	var level: Dictionary = LevelDataCodec.load_file("res://levels/arena_01.json")["data"]
	level["objects"].append(object)
	level["objects"].append_array(extras)
	var result := LevelDataValidator.validate_and_normalize(level)
	_expect(result.ok, "Invalid editor fixture: %s" % [result.errors])
	draft.replace(result.data)
	editor._set_tool("select")
	editor._select_object(object["id"])


func _test_sides_and_corners() -> void:
	var rect := Rect2(300, 180, 160, 40)
	_select({"id": "step", "type": "solid_rect", "rect": [300, 180, 160, 40], "one_way": true})
	var sides := [Vector2.LEFT, Vector2.UP, Vector2.RIGHT, Vector2.DOWN]
	sides.append_array([Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)])
	for side: Vector2 in sides:
		var point := rect.get_center() + rect.size * side * 0.5
		MOUSE.drag(canvas, point, point + side * 22)
		var step := draft.find_object("step")
		var expected := rect.expand(point + side * 20)
		_expect(CATALOG.object_rect(step) == expected, "Wrong resize from %s" % side)
		_expect(step["one_way"], "Changing dimensions lost the wall properties.")
		draft.undo()
		_expect(not draft.is_dirty(), "Resizing should take one Undo.")
		draft.redo()
		_expect(draft.find_object("step") == step, "Redo lost a resized wall.")
		draft.undo()
	MOUSE.drag(canvas, rect.position, rect.end + Vector2.ONE * 100)
	var small := CATALOG.object_rect(draft.find_object("step"))
	_expect(small.has_area() and small.end == rect.end, "A crossed handle inverted the rectangle.")


func _test_cancel() -> void:
	_select({"id": "step", "type": "toggle_platform", "rect": [300, 180, 160, 40]})
	editor._toggle_inspector()
	await process_frame
	MOUSE.press(canvas, Vector2(460, 200))
	canvas._update_drag(MOUSE._local_point(canvas, Vector2(540, 200)))
	await process_frame
	_expect(not draft.is_dirty() and canvas.is_drag_active(), "Resize committed before release.")
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_ESCAPE
	editor._input(key)
	_expect(not draft.can_undo() and not canvas.is_drag_active(), "Esc left a pending resize.")
	MOUSE.drag(canvas, Vector2(460, 200), Vector2(540, 200))
	_expect(draft.find_object("step")["rect"] == [300, 180, 240, 40], "Wrong zoomed resize.")
	editor._toggle_inspector()


func _test_mechanism_size() -> void:
	_select({"id": "lift", "type": "vertical_platform", "position": [400, 200], "size": [81, 21]})
	MOUSE.drag(canvas, Vector2(359.5, 189.5), Vector2(319.5, 169.5))
	var lift := draft.find_object("lift")
	_expect(lift["position"] == [380, 190] and lift["size"] == [121, 41], "Lift anchor drifted.")
	_select({"id": "deck", "type": "catapult_platform", "position": [300, 250]})
	MOUSE.drag(canvas, Vector2(300, 260), Vector2(240, 300))
	var deck := draft.find_object("deck")
	_expect(deck["position"] == [240, 270] and deck["size"] == [240, 60], "Pivot drifted.")
	MOUSE.drag(canvas, Vector2(480, 240), Vector2(950, 0))
	var bounds := CATALOG.object_rect(draft.find_object("deck"))
	_expect(bounds.end.x == 928 and bounds.position.y == 84, "Launch area outside the field.")


func _test_travel() -> void:
	var extra := [
		{"id": "gate", "type": "toggle_wall", "rect": [440, 300, 20, 40]},
		{"id": "trap", "type": "spike_trap", "rect": [420, 380, 80, 20]},
		{"id": "actor", "type": "patrol_enemy", "position": [460, 265]},
	]
	_select({"id": "lift", "type": "vertical_platform", "position": [460, 160]}, extra)
	MOUSE.drag(canvas, Vector2(460, 296), Vector2(466, 441))
	var lift := draft.find_object("lift")
	_expect(lift.get("travel_distance") == 280, "Stop drag did not change lift travel.")
	_expect(lift["position"] == [460, 160], "Stop drag moved the first stop.")
	_round_trip("lift")
	if not editor.validation_result["ok"]:
		return
	editor._start_playtest()
	await physics_frame
	var node := editor.playtest_runtime.get_level_object("lift") as VerticalPlatform
	node.warning_time = 0.0
	node.travel_time = 0.35
	node.request_toggle()
	for frame in 40:
		await physics_frame
		if node.is_lowered:
			break
	_expect(node.platform.global_position == Vector2(460, 440), "Lift stopped at a crossing.")
	editor._stop_playtest()
	await process_frame


func _test_horizontal_travel() -> void:
	var lift := {"id": "lift", "type": "vertical_platform", "position": [460, 200]}
	_select(lift.merged({"travel_direction": "left"}))
	MOUSE.drag(canvas, Vector2(324, 200), Vector2(0, 220))
	_expect(draft.find_object("lift").get("travel_distance") == 388, "Left stop crossed the wall.")
	draft.undo()
	_expect(not draft.is_dirty(), "Undo did not restore the implicit 136 px.")
	for value: Variant in [0, -1, 3.5, "12", 389]:
		draft.update_object("lift", {"travel_distance": value})
		_expect(not editor.validation_result["ok"], "Invalid travel accepted: %s" % value)
		draft.undo()


func _test_aim() -> void:
	var landing := {"id": "floor", "type": "solid_rect", "rect": [100, 230, 120, 20]}
	_select({"id": "deck", "type": "catapult_platform", "position": [300, 330]}, [landing])
	var start: Vector2 = TRAJECTORY.targets(draft.find_object("deck"), [])[0]["point"]
	await _drag_marker(start, Vector2(180, 233))
	var deck := draft.find_object("deck")
	_expect(deck.get("launch_direction") == -1, "The aim marker cannot change launch direction.")
	_expect(deck.get("landing_y") == 230, "Aim marker missed the top of a platform.")
	draft.undo()
	_expect(not draft.is_dirty(), "Undo should restore direction, height and both components.")
	draft.redo()
	_round_trip("deck")
	var target: Vector2 = TRAJECTORY.targets(draft.find_object("deck"), [])[0]["point"]
	_expect(target.distance_to(Vector2(180, 230)) < 1, "Landing changed on reload.")
	draft.update_object("deck", {"launch_impulse": [300.0, -150.0]})
	_expect(not draft.find_object("deck").has("landing_y"), "Manual aim retained stale height.")


func _drag_marker(start: Vector2, finish: Vector2) -> void:
	var mouse := InputEventMouseButton.new()
	mouse.position = MOUSE._local_point(canvas, start)
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	canvas._gui_input(mouse)
	var motion := InputEventMouseMotion.new()
	motion.position = MOUSE._local_point(canvas, finish)
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	canvas._gui_input(motion)
	await process_frame
	_expect(canvas.is_drag_active() and not draft.is_dirty(), "Mouse motion wrote the draft.")
	mouse.position = motion.position
	mouse.pressed = false
	canvas._gui_input(mouse)
	await process_frame


func _round_trip(id: String) -> void:
	var encoded := LevelDataCodec.encode(draft.to_dictionary())
	_expect(encoded["ok"], "Invalid edit: %s" % [encoded["errors"]])
	if not encoded["ok"]:
		return
	var before := draft.find_object(id)
	var decoded := LevelDataCodec.decode_text(encoded["text"])
	_expect(decoded["ok"], "Edited level failed to reload.")
	if decoded["ok"]:
		draft.replace(decoded["data"])
		var after := draft.find_object(id)
		for key in before:
			if key == "launch_impulse":
				continue
			_expect(after.get(key) == before[key], "Reload changed %s." % key)


func _test_detection() -> void:
	_select({"id": "enemy", "type": "shove_enemy", "position": [400, 200]})
	MOUSE.drag(canvas, Vector2(220, 200), Vector2(320, 220))
	MOUSE.drag(canvas, Vector2(400, 248), Vector2(360, 264))
	var enemy := draft.find_object("enemy")
	_expect(enemy.get("detection_range") == 80, "Failed to adjust detection range.")
	_expect(enemy.get("vertical_detection_tolerance") == 64, "Wrong vertical tolerance.")
	_select({"id": "enemy", "type": "shooter_enemy", "position": [150, 200], "line_length": 100})
	MOUSE.drag(canvas, Vector2(150, 300), Vector2(150, 480))
	_expect(draft.find_object("enemy").get("line_length") == 280, "Incorrect aim range.")
	draft.undo()
	_expect(not draft.is_dirty(), "Undo should restore the original aim range.")


func _test_spike_edges() -> void:
	for kind: String in CATALOG.category_types(CATALOG.Category.SUPPORT):
		var support := {"id": "support", "type": kind, "rect": [300, 200, 80, 20]}
		if kind == "vertical_platform" or kind == "catapult_platform":
			support = {"id": "support", "type": kind, "position": [340, 210]}
		_select(support)
		var deck := CATALOG.object_rect(support)
		editor._set_tool("spike_trap")
		for below: bool in [true, false]:
			var y := deck.end.y - 2 if below else deck.position.y + 2
			var point := Vector2(deck.get_center().x, y)
			MOUSE.drag(canvas, point, point)
			var spikes := CATALOG.object_rect(draft.find_object(editor.selected_id))
			_expect(CATALOG.spikes_on_surface(spikes, deck), "Detached spikes on %s" % kind)
			_expect(CATALOG.spikes_below(spikes, support) == below, "Inverted spikes on %s" % kind)
			_expect(editor.validation_result["ok"], "Invalid spikes on %s" % kind)
	for y in [32, 540]:
		var pos := Vector2(420, y)
		MOUSE.drag(canvas, pos, pos)
		var strip := CATALOG.object_rect(draft.find_object(editor.selected_id))
		_expect(strip.position.y == (32 if y == 32 else 520), "Missed arena boundary.")
		_expect(editor.validation_result["ok"], "Invalid boundary spikes.")


func _test_attached_edit() -> void:
	var gate := {"id": "gate", "type": "toggle_wall", "rect": [420, 200, 60, 120]}
	var strip := {"id": "strip", "type": "spike_trap", "rect": [420, 320, 60, 20]}
	_select(gate, [strip])
	MOUSE.drag(canvas, Vector2(480, 320), Vector2(460, 380))
	_expect(draft.find_object("strip")["rect"] == [420, 380, 40, 20], "Strip left its gate.")
	draft.undo()
	_expect(not draft.is_dirty(), "Restoring the gate failed to restore its spikes.")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
