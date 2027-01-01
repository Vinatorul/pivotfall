extends SceneTree

const TRAJECTORY := preload("res://scripts/editor/catapult_trajectory.gd")
const CATAPULT := preload("res://scenes/rotating_platform.tscn")
const PLATFORM := preload("res://scenes/level_solid_rect.tscn")
const PLAYER := preload("res://scenes/player.tscn")
const PATROL := preload("res://scenes/patrol_enemy.tscn")
const SHOOTER := preload("res://scenes/shooter_enemy.tscn")
const LAUNCH := {"type": "catapult_platform", "position": [360, 310]}

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_empty_deck()
	_test_multiple_actors()
	_test_limits()
	await _test_landing(PLAYER, "player_spawn", Vector2(740, 180))
	await _test_landing(PATROL, "patrol_enemy", Vector2(180, 490))
	await _test_landing(SHOOTER, "shooter_enemy", Vector2(160, 300))
	if failures.is_empty():
		print("CATAPULT_TRAJECTORY_SMOKE_OK")
		quit(0)
		return
	for failure: String in failures:
		push_error(failure)
	quit(1)


func _test_empty_deck() -> void:
	var deck := LAUNCH.merged({"size": [260, 30]})
	var target: Dictionary = TRAJECTORY.targets(deck, [deck])[0]
	_expect(target["origin"] == Vector2(490, 295), "Wrong origin on a resized deck.")
	_expect(target["point"].y == 295, "The default target must be at deck height.")
	var goal := Vector2(700, 160)
	var aimed := deck.merged(TRAJECTORY.aim(target, goal))
	var points: PackedVector2Array = TRAJECTORY.targets(aimed, [])[0]["points"]
	_expect(points[-1].distance_to(goal) < 0.1, "The preview missed the requested point.")
	_expect(points[-2].y < points[-1].y, "The landing point must be on the way down.")


func _test_multiple_actors() -> void:
	var actors := [
		{"type": "player_spawn", "position": [420, 280]},
		{"type": "shove_enemy", "position": [500, 281], "patrol_speed": 0.0},
		{"type": "patrol_enemy", "position": [600, 282]},
	]
	var targets := TRAJECTORY.targets(LAUNCH, actors)
	_expect(targets.size() == 2, "Only actors in the launch area should have a marker.")
	for target: Dictionary in targets:
		_expect(target["origin"].x == target["bounds"].get_center().x, "Wrong launch origin.")
		var goal := Vector2(target["origin"].x - 3, 300)
		var aimed := LAUNCH.merged(TRAJECTORY.aim(target, goal))
		var marker: Vector2 = TRAJECTORY.targets(aimed, actors)[targets.find(target)]["point"]
		_expect(marker.distance_to(goal) < 0.1, "Missed a nearby goal after deceleration.")


func _test_limits() -> void:
	var invalid := LAUNCH.merged({"launch_impulse": [1e20, -1e20]})
	var maximum := LAUNCH.merged({"launch_impulse": [10000, -10000]})
	var target: Dictionary = TRAJECTORY.targets(invalid, [])[0]
	_expect(target["points"] == TRAJECTORY.targets(maximum, [])[0]["points"], "Unbounded preview.")
	var goal := Vector2(450, 50)
	var settings := TRAJECTORY.aim(target, goal)
	_expect(settings["launch_impulse"] == [0.0, -10000.0], "Invalid impulse at ceiling.")
	var player := {"type": "player_spawn", "position": [450, 280]}
	var marker: Vector2 = TRAJECTORY.targets(LAUNCH.merged(settings), [player])[0]["point"]
	_expect(marker == Vector2(450, 72), "A vertical launch missed the ceiling.")


func _test_landing(scene: PackedScene, kind: String, goal: Vector2) -> void:
	var actor := scene.instantiate() as CharacterBody2D
	var half_height := LevelObjectCatalog.actor_half_extents(kind).y
	actor.position = Vector2(450, 300 - half_height)
	var definition := {"type": kind, "position": [450, actor.position.y]}
	var target: Dictionary = TRAJECTORY.targets(LAUNCH, [definition])[0]
	var deck := _make_catapult(TRAJECTORY.aim(target, goal))
	if kind == "patrol_enemy":
		actor.patrol_speed = 0.0
		deck.launched.connect(
			func(_count: int): actor.patrol_speed = LevelDataValidator.DEFAULT_PATROL_SPEED
		)
	var platform := PLATFORM.instantiate() as LevelSolidRect
	platform.configure(Rect2(goal - Vector2(80, 0), Vector2(160, 20)), true)
	root.add_child(platform)
	root.add_child(actor)
	for frame in 3:
		await physics_frame
	var airborne := false
	deck.request_toggle()
	for frame in 120:
		await physics_frame
		if not actor.is_on_floor():
			airborne = true
		elif airborne:
			break
	var feet := actor.position + Vector2(0, half_height)
	_expect(feet.distance_to(goal) < 5.0, "%s landed at %s instead of %s." % [kind, feet, goal])
	for node: Node in [actor, deck, platform]:
		node.free()


func _make_catapult(settings: Dictionary) -> RotatingPlatform:
	var deck := CATAPULT.instantiate() as RotatingPlatform
	deck.position = Vector2(360, 310)
	var impulse: Array = settings["launch_impulse"]
	deck.launch_impulse = Vector2(impulse[0], impulse[1])
	deck.launch_direction = settings["launch_direction"]
	deck.warning_time = 0.0
	root.add_child(deck)
	return deck


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
