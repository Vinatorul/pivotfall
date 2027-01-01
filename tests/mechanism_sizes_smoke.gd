extends SceneTree

const LIFT := preload("res://scenes/vertical_platform.tscn")
const CATAPULT := preload("res://scenes/rotating_platform.tscn")
const TOGGLE := preload("res://scenes/toggle_platform.tscn")
const PLATE := preload("res://scenes/pressure_plate.tscn")
const SPIKES := preload("res://scenes/spike_trap.tscn")

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for dimensions: Vector2 in [Vector2(137, 35), Vector2(17, 81), Vector2.ONE]:
		_test_lift(dimensions)
		_test_catapult(dimensions)
		_test_toggle(dimensions)
		_test_sensors(dimensions)
	await _test_launch_zone()
	await _test_wall_ejection()
	if failures.is_empty():
		print("MECHANISM_SIZES_SMOKE_OK")
		quit(0)
		return
	for failure: String in failures:
		push_error(failure)
	quit(1)


func _test_lift(dimensions: Vector2) -> void:
	var lift := LIFT.instantiate() as VerticalPlatform
	lift.configure_size(dimensions)
	root.add_child(lift)
	var deck := Rect2(-dimensions * 0.5, dimensions)
	_check_deck(lift.platform, deck)
	_check_polygon(lift.target_preview.get_node("Body"), deck)
	_check_collision(lift.platform.get_node("CollisionShape2D"), deck)
	_expect(lift.platform.scale == Vector2.ONE, "The lift body must remain unscaled.")
	lift.free()


func _test_catapult(dimensions: Vector2) -> void:
	var catapult := CATAPULT.instantiate() as RotatingPlatform
	catapult.configure_size(dimensions)
	catapult.launch_direction = -1.0
	root.add_child(catapult)
	var rest := Rect2(Vector2(0.0, -dimensions.y * 0.5), dimensions)
	_check_deck(catapult.visual_pivot, rest)
	_check_polygon(catapult.target_preview.get_node("Body"), rest)
	_check_collision(catapult.rest_collision, rest)
	_check_collision(catapult.rest_target_area.get_node("CollisionShape2D"), rest)
	var top := rest.position.y + minf(4.0, dimensions.y) - 52.0
	var launch := Rect2(0.0, top, dimensions.x, 52.0)
	_check_collision(catapult.launch_area.get_node("CollisionShape2D"), launch)
	var guide := catapult.launch_guide.points
	_expect(
		guide[0] == launch.get_center() and guide[-1].x < guide[0].x,
		"Launch guide missed the resized sensor or selected direction."
	)
	_expect(
		catapult.safe_above.position == Vector2(dimensions.x * 0.5, rest.position.y - 32),
		"Catapult fallback missed the resized deck."
	)
	catapult.free()


func _test_toggle(dimensions: Vector2) -> void:
	var rect := Rect2(Vector2(37, 91), dimensions)
	for wall: bool in [true, false]:
		var toggle := TOGGLE.instantiate() as TogglePlatform
		toggle.configure(rect, true, wall)
		root.add_child(toggle)
		_expect(toggle.position == rect.get_center(), "Toggle origin shifted.")
		_expect(toggle.collision_shape.one_way_collision != wall, "Wrong collision mode.")
		var deck := Rect2(-dimensions * 0.5, dimensions)
		_check_deck(toggle, deck)
		_check_collision(toggle.collision_shape, deck)
		toggle.free()


func _test_sensors(dimensions: Vector2) -> void:
	var rect := Rect2(Vector2(37, 91), dimensions)
	var bounds := Rect2(-dimensions * 0.5, dimensions)
	var plate := PLATE.instantiate() as PressurePlate
	plate.configure(rect, true)
	root.add_child(plate)
	_check_collision(plate.collision_shape, bounds)
	_check_polygon(plate.base_visual, bounds)
	plate.is_pressed = true
	plate._apply_pressed_visual()
	_expect(bounds.encloses(_bounds(plate.pad_visual)), "Button protrudes from plate.")
	plate.free()
	var spikes := SPIKES.instantiate() as SpikeTrap
	spikes.configure(rect)
	root.add_child(spikes)
	_check_collision(spikes.collision_shape, bounds)
	_check_polygon(spikes.spikes_visual, bounds)
	_expect(bounds.encloses(_bounds(spikes.base_visual)), "Spike base exceeds the trap.")
	spikes.free()


func _test_launch_zone() -> void:
	var catapult := CATAPULT.instantiate() as RotatingPlatform
	catapult.configure_size(Vector2(263, 65))
	catapult.position = Vector2(40, 300)
	root.add_child(catapult)
	var inside := _probe(Vector2(295, 249))
	var outside := _probe(Vector2(311, 249))
	var below := _probe(Vector2(295, 285))
	for _frame in 3:
		await physics_frame
	var bodies := catapult.launch_area.get_overlapping_bodies()
	_expect(
		inside in bodies and outside not in bodies and below not in bodies,
		"Catapult launch area does not follow the resized deck."
	)
	for node: Node in [inside, outside, below, catapult]:
		node.queue_free()
	await process_frame


func _test_wall_ejection() -> void:
	var wall := TOGGLE.instantiate() as TogglePlatform
	var rect := Rect2(400, 200, 55, 127)
	wall.configure(rect, false, true)
	wall.transition_time = 0.01
	root.add_child(wall)
	var dimensions := Vector2(39, 61)
	var actor := _probe(rect.get_center(), dimensions)
	await physics_frame
	wall.request_active(true)
	for _frame in 12:
		await physics_frame
		if not wall.is_transitioning:
			break
	var clearance := actor.position.x - dimensions.x * 0.5 - rect.end.x
	_expect(
		wall.is_active and is_equal_approx(clearance, TogglePlatform.EJECTION_CLEARANCE),
		"Gate closed without clearing the resized actor."
	)
	actor.queue_free()
	wall.queue_free()
	await process_frame


func _probe(position: Vector2, dimensions := Vector2(8, 8)) -> CharacterBody2D:
	var probe := CharacterBody2D.new()
	probe.position = position
	probe.collision_layer = 2
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = dimensions
	collision.shape = shape
	probe.add_child(collision)
	root.add_child(probe)
	return probe


func _check_deck(visual: Node2D, expected: Rect2) -> void:
	_check_polygon(visual.get_node("Body"), expected)
	var edge := visual.get_node("TopEdge") as Polygon2D
	_expect(expected.encloses(_bounds(edge)), "Platform edge exceeds the deck.")
	var outline := visual.get_node("Outline") as Line2D
	var body := visual.get_node("Body") as Polygon2D
	_expect(outline.points == body.polygon, "Outline does not match the deck.")


func _check_collision(collision: CollisionShape2D, expected: Rect2) -> void:
	var bounds := collision.transform * collision.shape.get_rect()
	_expect(bounds == expected, "Expected collision %s, got %s" % [expected, bounds])


func _check_polygon(visual: Polygon2D, expected: Rect2) -> void:
	var bounds := _bounds(visual)
	_expect(bounds == expected, "Expected visual %s, got %s" % [expected, bounds])


func _bounds(visual: Polygon2D) -> Rect2:
	var bounds := Rect2(visual.polygon[0], Vector2.ZERO)
	for point: Vector2 in visual.polygon:
		bounds = bounds.expand(point)
	return visual.transform * bounds


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
