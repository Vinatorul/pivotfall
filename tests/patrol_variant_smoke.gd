extends SceneTree

const ARENA := preload("res://scenes/level_runtime_arena.tscn")
const SPIKES := {"id": "spikes", "type": "spike_trap", "rect": [300, 476, 100, 20]}

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await _test_liquids()
	await _test_pit("armored")
	await _test_pit("crush_only")
	await _test_sniper_only()
	await _test_player_projectile()
	await _test_unassisted_fall()
	if failures.is_empty():
		print("PATROL_VARIANT_SMOKE_OK")
		quit(0)
		return
	for failure: String in failures:
		push_error(failure)
	quit(1)


func _arena(kind: String, extra: Array = [], spawn: Array = [360, 450]) -> LevelRuntimeArena:
	var level: Dictionary = LevelStorage.make_default_level("patrol_test").data
	var patrol: Dictionary = level.objects.back()
	patrol.merge({"variant": kind, "speed": 0, "position": spawn}, true)
	level.objects.append_array(extra)
	var arena := ARENA.instantiate() as LevelRuntimeArena
	arena.configure_embedded_snapshot(JSON.stringify(level))
	root.add_child(arena)
	_expect(arena.level_loaded, "Failed to build %s fixture: %s" % [kind, arena.load_errors])
	return arena


func _test_liquids() -> void:
	for kind: String in ["normal", "armored", "sniper_only", "drowns", "lava_proof"]:
		var arena := _arena(kind)
		var enemy := arena.get_level_object("patrol_1") as PatrolEnemy
		_expect(enemy.is_liquid_lethal("water") == (kind == "drowns"), "Water: " + kind)
		var burns := kind != "lava_proof"
		_expect(enemy.is_liquid_lethal("lava") == burns, "Lava: " + kind)
		arena.queue_free()
		await process_frame


func _test_pit(kind: String) -> void:
	var arena := _arena(kind, [SPIKES] if kind == "armored" else [])
	var enemy := arena.get_level_object("patrol_1") as PatrolEnemy
	await _frames(20)
	if kind == "armored":
		var spikes := arena.get_level_object("spikes") as SpikeTrap
		_expect(spikes.overlaps_body(enemy) and arena.enemies_remaining == 1, "Spikes: " + kind)
	enemy.receive_impulse(Vector2(520, -140))
	await _frames(12)
	_expect(enemy.position.x > 400, "Knockback did not reach pit: " + kind)
	await _frames(36)
	_expect(not is_instance_valid(enemy) and arena.enemies_remaining == 0, "Survived pit: " + kind)
	_expect(arena.pending_outcome == Arena.Outcome.CLEAR, "Pit did not clear arena: " + kind)
	_expect(arena.outcome_generation == 1, "Expected one outcome: " + kind)
	arena.queue_free()
	await process_frame


func _test_sniper_only() -> void:
	var gate := {
		"id": "gate", "type": "toggle_wall", "rect": [350, 430, 20, 66], "starts_active": false
	}
	var shooter := {"id": "shooter", "type": "shooter_enemy", "position": [100, 477]}
	var arena := _arena("sniper_only", [shooter, gate], [360, 478])
	var target := arena.get_level_object("patrol_1") as PatrolEnemy
	var player := arena.get_level_object("player_start") as Player
	var wall := arena.get_level_object("gate") as TogglePlatform
	player.position = Vector2(310, 476)
	player.attack_requested = true
	await _frames(6)
	_expect(player.struck_targets.has(target.get_instance_id()), "Melee missed the target.")
	_expect(target.velocity.is_zero_approx() and target.position.x == 360, "Melee moved target.")
	player.position = Vector2(640, 476)
	wall.request_toggle()
	await _frames(20)
	_expect(not wall.is_active and target.position.x == 360, "Wall ejected target.")
	await _frames(48)
	_expect(target.velocity.x > 0 and target.knockback_time_remaining > 0, "Shot did not push.")
	await _frames(40)
	_expect(not is_instance_valid(target) and arena.enemies_remaining == 1, "Shot missed pit.")
	arena.queue_free()
	await process_frame


func _test_player_projectile() -> void:
	var blaster := {"id": "blaster", "type": "shooting_pickup", "position": [150, 476]}
	var arena := _arena("sniper_only", [blaster], [360, 478])
	var target := arena.get_level_object("patrol_1") as PatrolEnemy
	var player := arena.get_level_object("player_start") as Player
	await _frames(20)
	player.attack_requested = true
	await _frames(22)
	_expect(target.velocity.x > 0 and target.knockback_time_remaining > 0, "Blaster did not push.")
	await _frames(40)
	_expect(arena.pending_outcome == Arena.Outcome.CLEAR, "Blaster did not knock target into pit.")
	arena.queue_free()
	await process_frame


func _test_unassisted_fall() -> void:
	var lift := {
		"id": "lift",
		"type": "vertical_platform",
		"position": [220, 478],
		"travel_direction": "right",
		"travel_distance": 170,
	}
	var arena := _arena("sniper_only", [lift], [360, 478])
	var target := arena.get_level_object("patrol_1") as PatrolEnemy
	(arena.get_level_object("lift") as VerticalPlatform).request_toggle()
	await _frames(100)
	_expect(arena.enemies_remaining == 1 and target.position.x < 400, "Lift beat sniper target.")
	arena.queue_free()
	await process_frame


func _frames(count: int) -> void:
	for frame in count:
		await physics_frame


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
