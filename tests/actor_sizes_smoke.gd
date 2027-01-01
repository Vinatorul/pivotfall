extends SceneTree

const ACTOR_SCENES := [
	preload("res://scenes/player.tscn"),
	preload("res://scenes/patrol_enemy.tscn"),
	preload("res://scenes/shove_enemy.tscn"),
	preload("res://scenes/shooter_enemy.tscn"),
]
const SENSOR_SCENES := [
	preload("res://scenes/hinge.tscn"),
	preload("res://scenes/double_jump_pickup.tscn"),
]

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for dimensions: Vector2 in [Vector2(53, 17), Vector2(1, 41), Vector2(33, 33)]:
		for scene: PackedScene in ACTOR_SCENES:
			_test_actor(scene, dimensions)
		for scene: PackedScene in SENSOR_SCENES:
			_test_sensor(scene, dimensions)
	if failures.is_empty():
		print("ACTOR_SIZES_SMOKE_OK")
		quit(0)
		return
	for failure: String in failures:
		push_error(failure)
	quit(1)


func _test_actor(scene: PackedScene, dimensions: Vector2) -> void:
	var actor := scene.instantiate() as CharacterBody2D
	var original := scene.instantiate() as CharacterBody2D
	var initial := _size(original)
	actor.call("configure_size", dimensions)
	root.add_child(actor)
	_expect(_size(actor) == dimensions and actor.scale == Vector2.ONE, actor, "body")
	_expect(_size(original) == initial, actor, "unchanged sibling")
	if actor is PatrolEnemy:
		_expect(_size(actor.contact_hazard) == dimensions, actor, "contact")
		actor.call("_turn_around")
	var body := actor.get_node("FallVisualPivot/Visual/Body" if actor is Player else "Visual/Body")
	_expect(_bounds(body).is_equal_approx(dimensions), actor, "body visual")
	if actor is Player or actor is ShoveEnemy:
		_test_attack(actor, original, dimensions / initial)
	if actor is ShooterEnemy:
		_test_gun(actor, dimensions)
	actor.free()
	original.free()


func _test_attack(actor: Node, original: Node, ratio: Vector2) -> void:
	var area := actor.get_node("AttackPivot/AttackArea") as Area2D
	var base_area := original.get_node("AttackPivot/AttackArea") as Area2D
	_expect(area.position.is_equal_approx(base_area.position * ratio), actor, "attack origin")
	_expect(_size(area).is_equal_approx(_size(base_area) * ratio), actor, "attack area")
	var strike := actor.get_node("AttackPivot/AttackVisual") as Polygon2D
	_expect(strike.scale.is_equal_approx(ratio), actor, "strike visual")


func _test_gun(shooter: ShooterEnemy, dimensions: Vector2) -> void:
	var pivot := Vector2(0, -4.0 * dimensions.y / 38.0)
	var muzzle := Vector2(28.0 * dimensions.x / 34.0, 0)
	_expect(shooter.gun_pivot.position.is_equal_approx(pivot), shooter, "gun pivot")
	_expect(shooter.muzzle.position.is_equal_approx(muzzle), shooter, "muzzle")
	var barrel := shooter.get_node("GunPivot/Barrel") as Polygon2D
	_expect(is_equal_approx(barrel.polygon[1].x * barrel.scale.x, muzzle.x), shooter, "barrel")


func _test_sensor(scene: PackedScene, dimensions: Vector2) -> void:
	var sensor := scene.instantiate() as Area2D
	sensor.call("configure_size", dimensions)
	if sensor is DoubleJumpPickup:
		sensor.pulse_scale = 0.0
	root.add_child(sensor)
	var shape := (sensor.get_node("CollisionShape2D") as CollisionShape2D).shape
	var visual := sensor.get_node("Outer" if sensor is Hinge else "Visual/Glow")
	_expect((shape is CircleShape2D) == (dimensions.x == dimensions.y), sensor, "shape")
	_expect(_size(sensor).is_equal_approx(dimensions), sensor, "trigger area")
	_expect(_bounds(visual).is_equal_approx(dimensions), sensor, "sensor visual")
	sensor.free()


func _size(node: Node) -> Vector2:
	return (node.get_node("CollisionShape2D") as CollisionShape2D).shape.get_rect().size


func _bounds(polygon: Polygon2D) -> Vector2:
	var bounds := Rect2(polygon.to_global(polygon.polygon[0]), Vector2.ZERO)
	for point: Vector2 in polygon.polygon:
		bounds = bounds.expand(polygon.to_global(point))
	return bounds.size


func _expect(condition: bool, node: Node, description: String) -> void:
	if not condition:
		failures.append("%s has incorrect %s." % [node.name, description])
