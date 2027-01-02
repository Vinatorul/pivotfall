extends SceneTree

const LIFT := {"id": "lift", "type": "vertical_platform", "position": [300, 300], "size": [115, 37]}
const SHOOTER := {
	"id": "shooter",
	"type": "shooter_enemy",
	"position": [340, 242],
	"size": [68, 57],
	"line_length": 100.0,
}
const CATAPULT := {
	"id": "catapult",
	"type": "catapult_platform",
	"position": [100, 300],
	"size": [241, 53],
	"launch_direction": -1,
	"launch_impulse": [220, -111],
	"swing_angle_degrees": 30.0,
}

var failures: Array[String] = []
var canvas := LevelEditorCanvas.new()
var placement: Array = []
var move: Array = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.add_child(canvas)
	canvas.size = Vector2(960, 540)
	canvas.placement_requested.connect(func(_type: String, rect: Array): placement = rect)
	canvas.move_requested.connect(func(_id: String, point: Array): move = point)
	await _test_drag_rects()
	await _test_point_bounds()
	await _test_lift_preview()
	await _test_spike_snap()
	await _test_catapult_preview()
	_test_actor_preview()
	canvas.free()
	if failures.is_empty():
		print("CANVAS_SIZES_SMOKE_OK")
		quit(0)
		return
	for failure: String in failures:
		push_error(failure)
	quit(1)


func _test_drag_rects() -> void:
	canvas.set_document({"canvas": {"grid_size": 5}})
	for type_id in LevelObjectCatalog.category_types(LevelObjectCatalog.Category.RECT):
		placement = []
		canvas.set_tool(type_id)
		canvas._begin_primary_action(Vector2(400, 200))
		canvas._update_drag(Vector2(375, 245))
		await process_frame
		canvas._finish_primary_action(Vector2(375, 245))
		_expect(placement == [375, 200, 25, 45], "%s drag ignored a dimension." % type_id)
	canvas.set_tool("select")


func _test_point_bounds() -> void:
	for type_id in LevelObjectCatalog.category_types(LevelObjectCatalog.Category.POINT):
		if LevelObjectCatalog.is_lift(type_id) or type_id == "catapult_platform":
			continue
		var point := {"id": "test", "type": type_id, "position": [200, 200], "size": [91, 13]}
		canvas.set_document({"objects": [point]})
		canvas.set_selected_id("test")
		await process_frame
		var bounds := canvas._bounds_for_object(point)
		_expect(bounds == Rect2(154.5, 193.5, 91, 13), "%s bounds are incorrect." % type_id)
		_expect(canvas._hit_test(Vector2(244, 200)) == point, "%s width ignored." % type_id)
		_expect(canvas._hit_test(Vector2(200, 215)).is_empty(), "%s height ignored." % type_id)


func _test_lift_preview() -> void:
	canvas.set_document({"objects": [LIFT, SHOOTER]})
	canvas.set_selected_id("lift")
	await process_frame
	var bounds := canvas._bounds_for_object(LIFT)
	_expect(bounds == Rect2(242.5, 281.5, 115, 173), "Lift corridor missed the lower stop.")
	var center := Vector2(300, 300)
	_expect(canvas._vertical_platform_passengers(center, "lift") == [SHOOTER], "Missing rider.")
	var blockers := canvas._vertical_platform_destination_blockers(center, "lift")
	_expect(blockers[0].rect == Rect2(242.5, 417.5, 115, 37), "Incorrect lower blocker.")
	var destination := canvas._vertical_platform_passenger_destination(SHOOTER, blockers)
	_expect(destination == Vector2(340, 389), "Wrong rider height at the lower stop.")
	blockers.append({"id": "crossing", "rect": Rect2(372, 350, 60, 10)})
	destination = canvas._vertical_platform_passenger_destination(SHOOTER, blockers)
	_expect(destination == Vector2(340, 321.5), "Resized passenger missed the crossing platform.")
	var minimum := LevelEditorCanvas.clamp_vertical_platform_position(Vector2.ZERO, LIFT)
	_expect(minimum == Vector2(90, 51), "Lift should reach the ceiling without clipping it.")
	canvas._begin_primary_action(center)
	canvas._update_drag(canvas.size)
	await process_frame
	canvas._finish_primary_action(canvas.size)
	_expect(move == [870, 385], "Lift drag clipped its lower stop.")


func _test_spike_snap() -> void:
	canvas.set_document({"objects": [LIFT]})
	canvas.set_tool("spike_trap")
	var start := Vector2(280, 300)
	canvas._begin_primary_action(start)
	canvas._finish_primary_action(start)
	_expect(placement == [243, 261, 114, 20], "Spikes overhang the half-pixel edges of the lift.")
	canvas._begin_primary_action(start)
	canvas._finish_primary_action(Vector2(340, 340))
	_expect(placement == [280, 241, 60, 40], "Snapping changed the drawn spike height.")
	var spikes := {"id": "spikes", "type": "spike_trap", "rect": placement}
	var rect := LevelObjectCatalog.object_rect(spikes)
	var deck := LevelObjectCatalog.object_rect(LIFT)
	_expect(LevelObjectCatalog.spikes_on_surface(rect, deck), "Snapped spikes missed the lift.")
	canvas.set_document({"objects": [LIFT, spikes]})
	canvas.set_tool("select")
	canvas.set_selected_id("lift")
	await process_frame


func _test_catapult_preview() -> void:
	canvas.set_document({"objects": [CATAPULT]})
	canvas.set_selected_id("catapult")
	await process_frame
	var pivot := Vector2(100, 300)
	var blockers := canvas._shooter_blockers()
	_expect(blockers[0].rect == Rect2(100, 273.5, 241, 53), "Incorrect catapult blocker.")
	var launch := LevelEditorCanvas.catapult_launch_area_rect(pivot, CATAPULT)
	_expect(launch == Rect2(100, 225.5, 241, 52), "Wrong launch zone.")
	var guide := LevelEditorCanvas.catapult_guide_points(pivot, CATAPULT)
	_expect(guide[0] == launch.get_center() and guide[-1].x < guide[0].x, "Incorrect direction.")
	var swing := LevelEditorCanvas.catapult_swing_polygon(pivot, CATAPULT)
	var corner := pivot + Vector2(241, -26.5).rotated(deg_to_rad(30))
	_expect(swing[1].is_equal_approx(corner), "Wrong deck angle or size.")
	canvas._begin_primary_action(Vector2(330, 300))
	canvas._update_drag(Vector2(960, 0))
	await process_frame
	canvas._finish_primary_action(Vector2(960, 0))
	_expect(move == [687, 111], "Catapult drag ignores pivot or launch zone.")


func _test_actor_preview() -> void:
	var aim := LevelEditorCanvas.shooter_aim_preview(
		Vector2(340, 242), Vector2(540, 236), [], SHOOTER
	)
	_expect(aim.muzzle == Vector2(396, 236) and not aim.in_range, "Wrong muzzle or aim range.")
	var shove := {"type": "shove_enemy", "detection_range": 66, "vertical_detection_tolerance": 20}
	var area := LevelEditorCanvas.shove_detection_rect(Vector2(250, 200), shove)
	_expect(area == Rect2(184, 180, 132, 40), "Incorrect shove detection area.")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
