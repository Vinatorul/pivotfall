extends SceneTree

const RUNTIME_SCENE := preload("res://scenes/level_runtime_arena.tscn")

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var arena := RUNTIME_SCENE.instantiate() as LevelRuntimeArena
	arena.configure_embedded_snapshot(JSON.stringify(_level()))
	root.add_child(arena)
	if arena.level_loaded:
		await _check_extension(arena)
		await _check_return(arena)
	else:
		failures.append("Could not load pistons: %s" % str(arena.load_errors))
	arena.queue_free()
	await process_frame
	if failures.is_empty():
		print("PISTON_SMOKE_OK")
		quit(0)
		return
	for failure: String in failures:
		push_error(failure)
	quit(1)


func _level() -> Dictionary:
	return {
		"schema_version": 1,
		"level_id": "piston_smoke",
		"title": "Piston test",
		"canvas": {"width": 960, "height": 540, "grid_size": 20},
		"objects":
		[
			{"id": "floor", "type": "solid_rect", "rect": [32, 420, 896, 120]},
			{"id": "player", "type": "player_spawn", "position": [220, 400]},
			{"id": "patrol", "type": "patrol_enemy", "position": [700, 382], "speed": 0},
			{"id": "hinge", "type": "hinge", "position": [80, 390], "target_id": "ram"},
			{
				"id": "plate",
				"type": "pressure_plate",
				"rect": [300, 404, 80, 16],
				"target_id": "jack",
				"active_while_pressed": true,
			},
			{
				"id": "ram",
				"type": "piston",
				"position": [150, 390],
				"size": [20, 60],
				"travel_direction": "right",
			},
			{"id": "teeth", "type": "spike_trap", "rect": [660, 380, 16, 20]},
			{"id": "jack", "type": "piston", "position": [700, 410], "travel_direction": "up"},
		],
	}


func _check_extension(arena: LevelRuntimeArena) -> void:
	var hinge := arena.get_level_object("hinge") as Hinge
	var ram := arena.get_level_object("ram") as VerticalPlatform
	var plate := arena.get_level_object("plate") as PressurePlate
	var jack := arena.get_level_object("jack") as VerticalPlatform
	var player := arena.get_level_object("player") as Player
	var patrol := arena.get_level_object("patrol") as PatrolEnemy
	var teeth := arena.get_level_object("teeth") as SpikeTrap
	hinge.receive_impulse(Vector2.ZERO)
	_expect(
		ram.target_preview.visible and not ram.is_moving,
		"Hitting the hinge should show a warning before the piston moves."
	)
	_expect(is_equal_approx(ram.travel_time, 0.3), "Legacy piston lost its travel time.")
	for frame in 80:
		await physics_frame
	_expect(
		ram.platform.position == Vector2(136, 0) and player.position.x >= 309 and plate.is_pressed,
		"The horizontal piston did not push the player onto the plate."
	)
	_expect(
		jack.platform.position == Vector2(0, -136) and absf(patrol.position.y - 246.0) < 1.0,
		"The pressure plate did not raise the second piston and its passenger."
	)
	_expect(teeth.global_position == Vector2(668, 254), "Spikes stayed behind the piston.")


func _check_return(arena: LevelRuntimeArena) -> void:
	var hinge := arena.get_level_object("hinge") as Hinge
	var player := arena.get_level_object("player") as Player
	var ram := arena.get_level_object("ram") as VerticalPlatform
	var jack := arena.get_level_object("jack") as VerticalPlatform
	player.position = Vector2(460, 400)
	hinge.receive_impulse(Vector2.ZERO)
	for frame in 50:
		await physics_frame
	_expect(ram.platform.position.is_zero_approx(), "Second hinge hit failed to retract piston.")
	_expect(
		jack.platform.position.is_zero_approx(), "Releasing the plate failed to retract piston."
	)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
