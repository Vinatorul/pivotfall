extends SceneTree

const ARENA := preload("res://scenes/level_runtime_arena.tscn")
const DECK := {"type": "solid_rect", "id": "deck", "rect": [100, 280, 560, 20], "bouncy": true}
const LIFT := {
	"type": "vertical_platform",
	"id": "lift",
	"position": [380, 290],
	"size": [560, 20],
	"bouncy": true
}
const BORDERS := {"bouncy_left_wall": true, "bouncy_ceiling": true, "bouncy_right_wall": true}

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_validation()
	await _test_landings()
	await _test_repeated_bounces()
	await _test_walk_onto_spring()
	await _test_one_way()
	await _test_wall()
	await _test_sniper_target()
	await _test_borders()
	await _test_lift()
	await _test_side_of_lift()
	if failures.is_empty():
		print("BOUNCY_SURFACE_SMOKE_OK")
		quit(0)
		return
	for failure in failures:
		push_error(failure)
	quit(1)


func _level(surfaces: Array, enemy := "patrol_enemy", borders := {}) -> Dictionary:
	return {
		"schema_version": 1,
		"level_id": "bounce",
		"title": "Bounce",
		"canvas": {"width": 960, "height": 540, "grid_size": 20}.merged(borders),
		"objects":
		(
			[
				{"type": "player_spawn", "id": "hero", "position": [240, 220]},
				{"type": enemy, "id": "foe", "position": [520, 220]},
			]
			+ surfaces
		)
	}


func _build(surfaces: Array, enemy := "patrol_enemy", borders := {}) -> LevelRuntimeArena:
	var arena := ARENA.instantiate() as LevelRuntimeArena
	arena.configure_embedded_snapshot(JSON.stringify(_level(surfaces, enemy, borders)))
	root.add_child(arena)
	_expect(arena.level_loaded, "Could not load bounce fixture: %s" % [arena.load_errors])
	return arena


func _test_validation() -> void:
	var plain := _level(
		[DECK.merged({"bouncy": false}, true)], "patrol_enemy", {"bouncy_ceiling": false}
	)
	var encoded := LevelDataCodec.encode(plain)
	_expect(encoded.ok and not "bouncy" in encoded.text, "Default flags changed the schema.")
	for bad in [1, null, "true"]:
		var level := _level([DECK.merged({"bouncy": bad}, true)])
		_expect(not LevelDataCodec.encode(level).ok, "Non-boolean surface flag was accepted.")
		level = _level([], "patrol_enemy", {"bouncy_left_wall": bad})
		_expect(not LevelDataCodec.encode(level).ok, "Non-boolean wall flag was accepted.")
	var invalid := _level([])
	invalid.objects[0].bouncy = true
	_expect(not LevelDataCodec.encode(invalid).ok, "Player spawn accepted a surface flag.")


func _test_landings() -> void:
	var surfaces := [
		DECK,
		DECK.merged({"shoot_through": true}),
		DECK.merged({"one_way": true}),
		DECK.merged({"type": "toggle_platform"}, true),
		{
			"type": "catapult_platform",
			"id": "cat",
			"position": [100, 290],
			"size": [560, 20],
			"bouncy": true
		},
	]
	for deck: Dictionary in surfaces:
		var arena := _build([deck])
		var player := arena.level_objects.hero as Player
		player.unlock_double_jump()
		player.air_jump_available = false
		await _frames(20)
		for actor: CharacterBody2D in [player, arena.level_objects.foe]:
			_expect(
				actor.velocity.y < -300 and actor.position.y < 240,
				"%s did not bounce on %s" % [actor.name, deck]
			)
		_expect(player.air_jump_available, "Spring did not restore double jump.")
		arena.free()


func _test_repeated_bounces() -> void:
	var arena := _build([DECK], "shooter_enemy")
	var player := arena.level_objects.hero as Player
	var speeds: Array[float] = []
	for frame in 200:
		await physics_frame
		if player.is_on_floor():
			speeds.append(-player.velocity.y)
	_expect(speeds.size() >= 4, "Player stopped bouncing.")
	for speed in speeds:
		_expect(is_equal_approx(speed, speeds.front()), "Repeated bounces changed height.")
	arena.free()


func _test_walk_onto_spring() -> void:
	var plain := {"type": "solid_rect", "id": "floor", "rect": [32, 280, 248, 20]}
	var spring := DECK.merged({"rect": [280, 280, 440, 20]}, true)
	var arena := _build([plain, spring])
	var player := arena.level_objects.hero as Player
	player.position.y = 195
	await _frames(35)
	_expect(player.is_on_floor() and is_zero_approx(player.velocity.y), "Ordinary floor bounced.")
	Input.action_press("ui_right")
	await _frames(23)
	Input.action_release("ui_right")
	_expect(
		player.velocity.y < 0 and player.position.y < 250,
		"Walking onto a spring did not launch the player."
	)
	arena.free()


func _test_one_way() -> void:
	var bridge := DECK.merged({"type": "toggle_platform"}, true)
	var arena := _build([bridge])
	var player := arena.level_objects.hero as Player
	player.position.y = 330
	player.velocity.y = -600
	await _frames(13)
	_expect(player.position.y < 260 and player.velocity.y < 0, "Bridge blocked upward travel.")
	arena.free()
	arena = _build([bridge.merged({"starts_active": false})])
	await _frames(25)
	_expect(arena.level_objects.hero.position.y > 320, "Inactive bridge bounced.")
	arena.free()


func _test_wall() -> void:
	var wall := {"id": "gate", "type": "toggle_wall", "rect": [335, 100, 20, 300], "bouncy": true}
	for enemy: String in ["patrol_enemy", "shove_enemy", "shooter_enemy"]:
		var arena := _build([wall], enemy)
		var player := arena.level_objects.hero as Player
		var foe := arena.level_objects.foe as PatrolEnemy
		player.position.x = 309
		foe.position.x = 384
		player.receive_impulse(Vector2(400, -150))
		if foe is ShoveEnemy:
			foe._begin_lunge()
		else:
			foe.receive_impulse(Vector2(-400, -150))
		await _frames(7)
		_expect(player.velocity.x < -250 and player.position.x < 310, "Player stuck on gate.")
		_expect(foe.velocity.x > 250 and foe.position.x > 384, enemy + " stuck on gate.")
		_expect(foe.patrol_direction == 1, enemy + " turned back towards the gate.")
		arena.free()


func _test_sniper_target() -> void:
	var wall := DECK.merged({"rect": [480, 100, 20, 300]}, true)
	for shot in [false, true]:
		var arena := _build([wall])
		var foe := arena.level_objects.foe as PatrolEnemy
		foe.variant_id = "sniper_only"
		if shot:
			foe.receive_impulse(Vector2(-400, -150), true)
		await _frames(8)
		_expect(foe.position.x > 530 and foe.velocity.x > 0, "Target stuck against spring.")
		_expect(foe.patrol_direction == 1, "Target turned back towards spring.")
		_expect(foe.survives_fall() != shot, "Bounce changed the cause of the knockback.")
		arena.free()


func _test_borders() -> void:
	var arena := _build([], "patrol_enemy", BORDERS)
	var player := arena.level_objects.hero as Player
	var foe := arena.level_objects.foe as PatrolEnemy
	player.position = Vector2(59, 67)
	foe.position.x = 900
	player.receive_impulse(Vector2(-400, -450))
	foe.receive_impulse(Vector2(400, 0))
	await _frames(6)
	_expect(
		player.velocity.x > 250 and player.velocity.y > 300, "Left wall or ceiling did not rebound."
	)
	_expect(foe.velocity.x < -250, "Right wall did not rebound.")
	arena.free()


func _test_lift() -> void:
	var arena := _build([LIFT], "shooter_enemy")
	var lift := arena.level_objects.lift as VerticalPlatform
	lift.warning_time = 0.01
	lift.request_toggle()
	for actor: CharacterBody2D in [arena.level_objects.hero, arena.level_objects.foe]:
		actor.position.y = 115
	await _frames(36)
	_expect(lift.is_moving and lift.platform.position.y > 40, "Lift was not moving.")
	for actor: CharacterBody2D in [arena.level_objects.hero, arena.level_objects.foe]:
		var gap := lift.platform.global_position.y - actor.position.y
		_expect(actor.velocity.y < -100 and gap > 50, "No moving lift bounce: " + actor.name)
	arena.free()


func _test_side_of_lift() -> void:
	var floor := DECK.merged({"bouncy": false}, true)
	for direction in ["left", "right"]:
		var travel := {"travel_direction": direction, "position": [330, 200], "size": [20, 160]}
		var arena := _build([floor, LIFT.merged(travel, true)], "shooter_enemy")
		var lift := arena.level_objects.lift as VerticalPlatform
		lift.warning_time = 0.01
		arena.level_objects.foe.position.x = 410
		lift.request_toggle()
		await _frames(38)
		var sign_x := signf(lift.travel_offset.x)
		var actor: CharacterBody2D = (
			arena.level_objects.hero if sign_x < 0 else arena.level_objects.foe
		)
		var distance := sign_x * (actor.position.x - lift.platform.global_position.x)
		_expect(
			distance > 40 and sign_x * actor.velocity.x > 300, "Lift failed to push " + direction
		)
		arena.free()


func _frames(count: int) -> void:
	for frame in count:
		await physics_frame


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
