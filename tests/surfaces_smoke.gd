extends SceneTree

const RUNTIME_SCENE := preload("res://scenes/level_runtime_arena.tscn")

var failures: Array[String] = []


class LiquidProbe:
	extends CharacterBody2D

	var contacts: Array[String] = []

	func is_liquid_lethal(kind: String) -> bool:
		contacts.append(kind)
		return kind == "water"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var snapshot := LevelDataCodec.encode(_level())
	if snapshot.ok:
		for test: Callable in [
			_test_ice, _test_water, _test_player_lava, _test_enemy_lava, _test_override
		]:
			var arena := RUNTIME_SCENE.instantiate() as LevelRuntimeArena
			arena.configure_embedded_snapshot(snapshot.text)
			root.add_child(arena)
			if arena.level_loaded:
				await test.call(arena)
			else:
				failures.append(str(arena.load_errors))
			arena.queue_free()
			await process_frame
	else:
		failures.append(str(snapshot.errors))

	if failures.is_empty():
		print("SURFACES_SMOKE_OK")
		quit(0)
		return
	for failure: String in failures:
		push_error(failure)
	quit(1)


func _level() -> Dictionary:
	return {
		"schema_version": 1,
		"level_id": "surfaces",
		"title": "Surfaces",
		"canvas": {"width": 960, "height": 540, "grid_size": 20},
		"objects":
		[
			{"id": "ice", "type": "solid_rect", "rect": [32, 480, 208, 60], "ice": true},
			{"id": "floor", "type": "solid_rect", "rect": [240, 480, 688, 60]},
			{"id": "pool", "type": "water", "rect": [360, 100, 140, 380]},
			{"id": "overlap", "type": "water", "rect": [440, 100, 160, 380]},
			{"id": "lava", "type": "lava", "rect": [640, 300, 100, 180]},
			{"id": "player", "type": "player_spawn", "position": [100, 460]},
			{
				"id": "enemy",
				"type": "patrol_enemy",
				"position": [800, 462],
				"direction": 1,
				"speed": 120,
			},
		],
	}


func _test_ice(arena: LevelRuntimeArena) -> void:
	var player := arena.get_level_object("player") as Player
	var icy_speed := await _accelerate(player, 100)
	player.velocity.x = player.move_speed
	await _advance(8)
	_expect(player.velocity.x > 0.0, "The player stopped instead of sliding on ice.")
	player.jump_requested = true
	await _advance(8)
	_expect(
		not player.is_on_floor() and is_zero_approx(player.velocity.x),
		"Ice still affected braking in midair."
	)
	var dry_speed := await _accelerate(player, 280)
	_expect(icy_speed > 0.0 and icy_speed < dry_speed, "Ice did not reduce acceleration.")
	player.velocity.x = player.move_speed
	await _advance(8)
	_expect(is_zero_approx(player.velocity.x), "The player kept sliding after leaving ice.")


func _accelerate(player: Player, x: float) -> float:
	player.position = Vector2(x, 460)
	player.velocity = Vector2.ZERO
	await _advance(4)
	_expect(player.is_on_floor(), "Player did not settle on the floor at x=%s." % x)
	Input.action_press("ui_right")
	await _advance(4)
	Input.action_release("ui_right")
	return player.velocity.x


func _test_water(arena: LevelRuntimeArena) -> void:
	var player := arena.get_level_object("player") as Player
	var enemy := arena.get_level_object("enemy") as PatrolEnemy
	Input.action_press("ui_right")
	await _check_travel(player, enemy, 390, 0.5)
	await _check_travel(player, enemy, 455, 0.5)
	await _check_travel(player, enemy, 540, 0.5)
	await _check_travel(player, enemy, 270, 1.0)
	Input.action_release("ui_right")
	_expect(arena.pending_outcome == Arena.Outcome.NONE, "Water killed an ordinary actor.")


func _check_travel(player: Player, enemy: PatrolEnemy, x: float, factor: float) -> void:
	player.position = Vector2(x, 150)
	enemy.position = Vector2(x, 310)
	await _advance(3)
	var start_player := player.position
	var start_enemy := enemy.position
	var run := Vector2(player.move_speed, player.maximum_fall_speed)
	var patrol := Vector2(enemy.patrol_speed, enemy.maximum_fall_speed)
	player.velocity = run
	enemy.velocity = patrol
	await _advance(6)
	var duration := 6.0 / Engine.physics_ticks_per_second
	_expect(
		(player.position - start_player).is_equal_approx(run * duration * factor),
		"Wrong player displacement at x=%s: %s." % [x, player.position - start_player]
	)
	_expect(
		(enemy.position - start_enemy).is_equal_approx(patrol * duration * factor),
		"Wrong enemy displacement at x=%s: %s." % [x, enemy.position - start_enemy]
	)


func _test_player_lava(arena: LevelRuntimeArena) -> void:
	var player := arena.get_level_object("player") as Player
	player.position = Vector2(680, 240)
	await _advance(20)
	_expect(
		(
			player.is_defeated
			and player.defeat_cause == Player.DefeatCause.LAVA
			and "ЛАВА" in arena.status_label.text
			and arena.pending_outcome == Arena.Outcome.FALL
		),
		"Falling into lava did not trigger a lava defeat."
	)


func _test_enemy_lava(arena: LevelRuntimeArena) -> void:
	var enemy := arena.get_level_object("enemy") as PatrolEnemy
	enemy.position = Vector2(660, 240)
	await _advance(20)
	_expect(
		(
			not is_instance_valid(enemy)
			and arena.enemies_remaining == 0
			and arena.pending_outcome == Arena.Outcome.CLEAR
		),
		"Lava did not eliminate the last patrol and clear the arena."
	)


func _test_override(arena: LevelRuntimeArena) -> void:
	var actor := arena.get_level_object("enemy")
	actor.set_script(LiquidProbe)
	var probe := actor as LiquidProbe
	var contacts := probe.contacts
	probe.position = Vector2(680, 380)
	await _advance(3)
	_expect(contacts == ["lava"], "Lava did not ask the enemy about contact.")
	if not is_instance_valid(probe):
		failures.append("Lava ignored the enemy's immunity.")
		return
	probe.position = Vector2(400, 380)
	await _advance(3)
	_expect(contacts == ["lava", "water"], "Water did not ask the enemy about contact.")
	_expect(
		not is_instance_valid(probe) and arena.pending_outcome == Arena.Outcome.CLEAR,
		"The enemy marked water as lethal but survived."
	)


func _advance(frames: int) -> void:
	for _frame in frames:
		await physics_frame


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
