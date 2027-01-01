extends SceneTree

const LEVEL_STORAGE := preload(
	"res://scripts/levels/level_storage.gd"
)
const LEVEL_DATA_CODEC := preload(
	"res://scripts/levels/level_data_codec.gd"
)
const RUNTIME_SCENE := preload(
	"res://scenes/level_runtime_arena.tscn"
)

const EXPECTED_LEVELS: Array[Dictionary] = [
	{
		"id": "jailbreak",
		"path": "res://levels/jailbreak.json",
		"catalog_title": "Arena 13 / Побег",
		"title": "JAILBREAK",
		"objective": "СТОЛКНИ ВРАГА В ЯМУ",
		"enemy_count": 1,
		"object_ids": [
			"bridge",
			"floor",
			"floor_2",
			"hinge",
			"left_floor",
			"player_start",
			"right_floor",
			"shooter_7",
		],
		"type_counts": {
			"hinge": 1,
			"player_spawn": 1,
			"shooter_enemy": 1,
			"solid_rect": 4,
			"toggle_platform": 1,
		},
		"links": [["hinge", "bridge"]],
	},
	{
		"id": "sniper_party",
		"path": "res://levels/sniper_party.json",
		"catalog_title": "Arena 15 / Снайперы",
		"title": "SNIPER PARTY",
		"objective": "СТОЛКНИ ВРАГОВ В ЯМУ",
		"enemy_count": 2,
		"object_ids": [
			"bridge",
			"bridge_2",
			"floor",
			"floor_2",
			"hinge",
			"hinge_2",
			"left_floor",
			"lift",
			"player_start",
			"right_floor",
			"shooter",
			"shooter_2",
		],
		"type_counts": {
			"hinge": 2,
			"player_spawn": 1,
			"shooter_enemy": 2,
			"solid_rect": 4,
			"toggle_platform": 2,
			"vertical_platform": 1,
		},
		"links": [
			["hinge", "lift"],
			["hinge_2", "lift"],
		],
	},
	{
		"id": "tower_assault",
		"path": "res://levels/tower_assault.json",
		"catalog_title": "Arena 16 / Штурм",
		"title": "TOWER ASSAULT",
		"objective": "СТОЛКНИ ВРАГОВ В ЯМУ",
		"enemy_count": 5,
		"object_ids": [
			"bridge_2",
			"hinge",
			"left_floor",
			"lift",
			"lift_2",
			"patrol",
			"patrol_13",
			"player_start",
			"right_floor",
			"shooter",
			"shove",
			"shove_2",
		],
		"type_counts": {
			"hinge": 1,
			"patrol_enemy": 2,
			"player_spawn": 1,
			"shooter_enemy": 1,
			"shove_enemy": 2,
			"solid_rect": 2,
			"toggle_platform": 1,
			"vertical_platform": 2,
		},
		"links": [["hinge", "lift_2"]],
	},
	{
		"id": "smb_v1",
		"path": "res://levels/smb_v1.json",
		"catalog_title": "Arena 17 / Стейк с овощами",
		"title": "STEAK AND VEGGIES",
		"objective": "СТОЛКНИ ВРАГОВ В ЯМУ ИЛИ НА ШИПЫ",
		"enemy_count": 5,
		"object_ids": [
			"bridge",
			"double_jump",
			"hinge",
			"hinge_2",
			"hinge_3",
			"hinge_copy",
			"hinge_copy_copy",
			"hinge_copy_copy_2",
			"hinge_copy_copy_copy",
			"left_floor",
			"lift",
			"lift_2",
			"lift_5",
			"lift_5_copy",
			"lift_5_copy_copy",
			"lift_5_copy_copy_copy",
			"lift_5_copy_copy_copy_copy",
			"plate",
			"player_start",
			"right_floor",
			"shooter",
			"shove",
			"shove_3",
			"shove_8",
			"shove_9",
			"spikes",
			"spikes_2",
			"spikes_2_copy",
			"spikes_2_copy_copy",
			"spikes_2_copy_copy_copy",
			"spikes_2_copy_copy_copy_copy",
			"spikes_2_copy_copy_copy_copy_copy",
		],
		"type_counts": {
			"double_jump_pickup": 1,
			"hinge": 7,
			"player_spawn": 1,
			"pressure_plate": 1,
			"shooter_enemy": 1,
			"shove_enemy": 4,
			"solid_rect": 2,
			"spike_trap": 7,
			"toggle_platform": 1,
			"vertical_platform": 7,
		},
		"links": [
			["hinge", "lift_5"],
			["hinge_2", "lift"],
			["hinge_3", "lift_2"],
			["hinge_copy", "lift_5_copy_copy"],
			["hinge_copy_copy", "lift_5_copy_copy_copy"],
			["hinge_copy_copy_copy", "lift_5_copy_copy_copy_copy"],
			["hinge_copy_copy_2", "lift_5_copy"],
			["plate", "bridge"],
		],
	},
]

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var catalog := LEVEL_STORAGE.list_builtin_levels()
	_expect(
		catalog.size() >= EXPECTED_LEVELS.size(),
		"Built-in catalog is shorter than the community level set."
	)
	if catalog.size() < EXPECTED_LEVELS.size():
		_finish()
		return
	var selector := root.get_node_or_null("DebugLevelSelector")
	if is_instance_valid(selector):
		selector.call("_render_menu")
	var selector_list := (
		selector.get_node_or_null("Menu/Panel/ArenaList") as RichTextLabel
		if is_instance_valid(selector)
		else null
	)
	var selector_entries: Array = (
		selector.get("campaign_entries") as Array
		if is_instance_valid(selector)
		else []
	)
	_expect(
		is_instance_valid(selector)
		and selector_entries.size() == catalog.size()
		and is_instance_valid(selector_list)
		and ("[%d]" % catalog.size()) in selector_list.text
		and str(catalog[-1].get("title", "")) in selector_list.text
		and selector_list.get_content_height() <= selector_list.size.y,
		(
			"Debug selector did not expose every manifest arena: "
			+ "selector=%s entries=%d content=%s height=%s text=%s"
			% [
				is_instance_valid(selector),
				selector_entries.size(),
				(
					selector_list.get_content_height()
					if is_instance_valid(selector_list)
					else -1
				),
				selector_list.size.y if is_instance_valid(selector_list) else -1,
				selector_list.text if is_instance_valid(selector_list) else "",
			]
		)
	)

	var catalog_by_id := {}
	for catalog_entry: Dictionary in catalog:
		catalog_by_id[str(catalog_entry.get("id", ""))] = catalog_entry
	for index in EXPECTED_LEVELS.size():
		var expected: Dictionary = EXPECTED_LEVELS[index]
		var catalog_entry: Dictionary = catalog_by_id.get(
			str(expected["id"]),
			{}
		)
		_expect(
			catalog_entry.get("id") == expected["id"]
			and catalog_entry.get("path") == expected["path"]
			and catalog_entry.get("title")
			== expected["catalog_title"],
			"Community catalog entry %d drifted." % index
		)
		await _test_level(expected)

	_finish()


func _test_level(expected: Dictionary) -> void:
	var level_id := str(expected["id"])
	var loaded: Dictionary = LEVEL_STORAGE.load_builtin_level(level_id)
	_expect(
		bool(loaded.get("ok", false)),
		"Could not load community level '%s': %s"
		% [level_id, loaded.get("errors", [])]
	)
	if not bool(loaded.get("ok", false)):
		return

	var data: Dictionary = loaded["data"]
	var object_ids: Array[String] = []
	var type_counts := {}
	for object: Dictionary in data.get("objects", []):
		object_ids.append(str(object.get("id", "")))
		var object_type := str(object.get("type", ""))
		type_counts[object_type] = int(type_counts.get(object_type, 0)) + 1
	object_ids.sort()
	var expected_ids: Array = expected["object_ids"].duplicate()
	expected_ids.sort()

	_expect(
		data.get("level_id") == level_id
		and data.get("title") == expected["title"]
		and data.get("objective") == expected["objective"]
		and object_ids == expected_ids
		and type_counts == expected["type_counts"],
		"Community level '%s' metadata or composition drifted."
		% level_id
	)

	var encoded: Dictionary = LEVEL_DATA_CODEC.encode(data)
	_expect(
		bool(encoded.get("ok", false)),
		"Community level '%s' could not be encoded." % level_id
	)
	if not bool(encoded.get("ok", false)):
		return

	var runtime := RUNTIME_SCENE.instantiate() as LevelRuntimeArena
	runtime.configure_embedded_snapshot(str(encoded["text"]))
	root.add_child(runtime)
	_expect(
		runtime.level_loaded
		and runtime.load_errors.is_empty()
		and runtime.level_objects.size() == object_ids.size()
		and runtime.enemies_remaining == int(expected["enemy_count"])
		and is_instance_valid(
			runtime.get_level_object("player_start")
		),
		"Community level '%s' did not build a complete runtime."
		% level_id
	)

	for raw_link: Variant in expected["links"]:
		var link := raw_link as Array
		var trigger := runtime.get_level_object(str(link[0]))
		var target := runtime.get_level_object(str(link[1]))
		_expect(
			(trigger is Hinge or trigger is PressurePlate)
			and is_instance_valid(target)
			and trigger.get("target") == target,
			"Community level '%s' lost link '%s' -> '%s'."
			% [level_id, link[0], link[1]]
		)

	if runtime.level_loaded:
		await _test_gameplay(runtime, level_id)
	runtime.queue_free()
	await runtime.tree_exited


func _test_gameplay(arena: LevelRuntimeArena, level_id: String) -> void:
	match level_id:
		"jailbreak":
			await _test_escape_bridge(arena)
		"sniper_party":
			await _test_shared_lift(arena)
		"tower_assault":
			await _test_tower_shot(arena)
		"smb_v1":
			await _test_bridge_release(arena)
		_:
			failures.append("Missing gameplay scenario for '%s'." % level_id)


func _test_escape_bridge(arena: LevelRuntimeArena) -> void:
	var player := arena.get_level_object("player_start") as Player
	var bridge := arena.get_level_object("bridge") as TogglePlatform
	_expect(not bridge.is_active, "Jailbreak started with the escape bridge enabled.")
	Input.action_press("ui_right")
	await _wait_until(func(): return player.position.x >= 220, "Player did not reach takeoff.")
	player.jump_requested = true
	await _wait_until(func(): return bridge.is_active, "The baited shot missed the hinge.")
	Input.action_release("ui_right")
	_expect(
		not player.is_defeated and not bridge.collision_shape.disabled,
		"The shot did not leave the player safe with a usable escape bridge."
	)


func _test_shared_lift(arena: LevelRuntimeArena) -> void:
	var player := arena.get_level_object("player_start") as Player
	var lift := arena.get_level_object("lift") as VerticalPlatform
	var first := arena.get_level_object("hinge") as Hinge
	var second := arena.get_level_object("hinge_2") as Hinge
	for id in ["shooter", "shooter_2"]:
		(arena.get_level_object(id) as ShooterEnemy).line_length = 0.0
	player.attack_requested = true
	await _wait_until(func(): return lift.is_moving, "The first hinge did not start the lift.")
	second.receive_impulse(Vector2.RIGHT)
	_expect(not first.is_ready and second.is_ready, "A busy lift locked the second hinge.")
	await _wait_until(func(): return not lift.is_transitioning, "The lift never stopped.")
	_expect(lift.is_lowered and first.is_ready, "The first hinge did not finish lowering the lift.")
	player.global_position = lift.platform.global_position + Vector2(-24, -30)
	player.attack_requested = true
	await _wait_until(
		func(): return not lift.is_lowered, "The second hinge did not raise the lift."
	)
	_expect(
		second.is_ready and player.is_on_floor() and player.position.y < lift.position.y,
		"The return trip left the passenger behind or the second hinge locked."
	)


func _test_tower_shot(arena: LevelRuntimeArena) -> void:
	var shooter := arena.get_level_object("shooter") as ShooterEnemy
	var shove := arena.get_level_object("shove") as ShoveEnemy
	var patrol := arena.get_level_object("patrol") as PatrolEnemy
	var hits: Array[Node] = []
	shooter.shot_fired.connect(
		func(shot: ShooterProjectile) -> void:
			shot.impacted.connect(func(body: CollisionObject2D) -> void: hits.append(body))
	)
	await _wait_until(func(): return not hits.is_empty(), "No projectile hit the tower.")
	_expect(
		hits == [shove] and shove.velocity.x < 0, "The shot did not knock the shove enemy left."
	)
	await _wait_until(
		func(): return shove.is_on_floor() and shove.position.x < 400,
		"The shove enemy did not land on the player's side."
	)
	_expect(
		(
			patrol.is_on_floor()
			and patrol.position.y < shove.position.y
			and arena.enemies_remaining == 5
		),
		"The patrol fell off the tower or the shot removed an enemy."
	)


func _test_bridge_release(arena: LevelRuntimeArena) -> void:
	var player := arena.get_level_object("player_start") as Player
	var plate := arena.get_level_object("plate") as PressurePlate
	var bridge := arena.get_level_object("bridge") as TogglePlatform
	var start := player.position
	_expect(bridge.is_active and not plate.is_pressed, "The final bridge did not start active.")
	player.position = plate.position
	await _wait_until(func(): return not bridge.is_active, "The plate did not disable the bridge.")
	_expect(plate.is_pressed and bridge.collision_shape.disabled, "The bridge stayed solid.")
	player.position = start
	await _wait_until(func(): return bridge.is_active, "The released plate left the bridge off.")
	_expect(not plate.is_pressed and not bridge.collision_shape.disabled, "The bridge stayed open.")


func _wait_until(condition: Callable, message: String) -> void:
	for _frame in 180:
		await physics_frame
		if condition.call():
			return
	failures.append(message)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _finish() -> void:
	if failures.is_empty():
		print("COMMUNITY_LEVELS_SMOKE_OK")
		quit(0)
		return
	for failure: String in failures:
		push_error(failure)
	quit(1)
