extends SceneTree

const RUNTIME := preload("res://scenes/level_runtime_arena.tscn")
const EDITOR := preload("res://scenes/level_editor.tscn")
const CANVAS_INPUT := preload("res://tests/editor_canvas_input.gd")
const JUMP := LevelObjectCatalog.TYPE_DOUBLE_JUMP_PICKUP
const ARMOR := LevelObjectCatalog.TYPE_ARMOR_PICKUP
const INVINCIBILITY := LevelObjectCatalog.TYPE_INVINCIBILITY_PICKUP
const SHOOTING := LevelObjectCatalog.TYPE_SHOOTING_PICKUP
const EQUIPMENT := {JUMP: "Boots", ARMOR: "Shield", INVINCIBILITY: "Aura", SHOOTING: "Blaster"}

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_codec()
	await _test_editor()
	await _test_pickups_and_pause()
	await _test_protection()
	await _test_contact_expiry()
	await _test_removed_enemy()
	await _test_shooting()
	await _test_blocked_shot()
	await _test_mobile_shot()
	if failures.is_empty():
		print("UPGRADES_SMOKE_OK")
	else:
		for failure in failures:
			push_error(failure)
	quit(0 if failures.is_empty() else 1)


func _level() -> Dictionary:
	return {
		"schema_version": 1,
		"level_id": "upgrades",
		"title": "UPGRADES",
		"canvas": {"width": 960, "height": 540, "grid_size": 20},
		"objects":
		[
			{"id": "floor", "type": "solid_rect", "rect": [32, 496, 896, 44]},
			{"id": "hero", "type": "player_spawn", "position": [400, 476]},
			{"id": "enemy", "type": "patrol_enemy", "position": [180, 478], "speed": 0},
			{"id": "spikes", "type": "spike_trap", "rect": [550, 476, 100, 20]},
		]
	}


func _test_codec() -> void:
	for kind: String in EQUIPMENT:
		var data := _level()
		var pickup := {"type": kind, "id": "pickup", "position": [200, 320]}
		data.objects.append(pickup)
		for seconds in [0.25, 30, 3600]:
			pickup["duration_seconds"] = seconds
			var result := LevelDataCodec.encode(data)
			var decoded := LevelDataCodec.decode_text(result.get("text", ""))
			_expect(
				decoded.ok and decoded.data.objects.back().duration_seconds == seconds,
				kind + " lost duration"
			)
		for invalid in [0, -1, 3601, "1", false, null, INF]:
			pickup["duration_seconds"] = invalid
			_expect(not LevelDataCodec.encode(data).ok, "%s accepted %s" % [kind, invalid])
	var data := _level()
	data.objects[1]["duration_seconds"] = 3
	_expect(not LevelDataCodec.encode(data).ok, "Spawn accepted pickup duration")


func _test_editor() -> void:
	var editor := EDITOR.instantiate() as LevelEditor
	root.add_child(editor)
	editor.draft.replace(LevelDataValidator.validate_and_normalize(_level()).data)
	await process_frame
	var shortcut := InputEventKey.new()
	shortcut.physical_keycode = KEY_V
	shortcut.pressed = true
	editor._unhandled_key_input(shortcut)
	_expect(editor.active_tool == INVINCIBILITY, "V did not select invincibility")
	var position := Vector2(260, 200)
	for kind: String in EQUIPMENT:
		var button := editor._palette_button_for_tool(kind)
		button.pressed.emit()
		await process_frame
		CANVAS_INPUT.press(editor.canvas, position)
		await process_frame
		var bounds := editor.tool_scroll.get_global_rect()
		_expect(bounds.encloses(button.get_global_rect()), kind + " button clipped")
		var item := editor.draft.find_object(editor.selected_id)
		_expect(item.get("type") == kind, "Could not place " + kind)
		_expect(item.has("duration_seconds") == (kind == INVINCIBILITY), "Default for " + kind)
		await _edit_duration(editor, kind)
		position.x += 80
	_test_playtest(editor)
	editor.queue_free()
	await editor.tree_exited


func _test_playtest(editor: LevelEditor) -> void:
	editor._start_playtest()
	if not is_instance_valid(editor.playtest_runtime):
		failures.append("Playtest failed: %s" % [editor.validation_result.errors])
		return
	for kind: String in EQUIPMENT:
		var item := editor.draft.find_first_object_of_type(kind)
		var pickup := editor.playtest_runtime.get_level_object(item.id) as UpgradePickup
		_expect(pickup.upgrade_type == kind and pickup.duration_seconds == 1.25, "Test " + kind)
	editor._stop_playtest()


func _edit_duration(editor: LevelEditor, kind: String) -> void:
	var id := editor.selected_id
	if not editor.inspector_panel.visible:
		editor._toggle_inspector()
	await process_frame
	await process_frame
	var mode := _field(editor, "ДЕЙСТВИЕ") as OptionButton
	var panel := editor.inspector_panel.get_global_rect()
	_expect(panel.encloses(mode.get_global_rect()), "Clipped duration menu for " + kind)
	if mode.selected == 0:
		mode.item_selected.emit(1)
		await process_frame
	var field := _field(editor, "ВРЕМЯ, С") as LineEdit
	field.text = "1.25"
	field.text_submitted.emit(field.text)
	await process_frame
	_expect(editor.draft.find_object(id).get("duration_seconds") == 1.25, "Set time for " + kind)
	mode = _field(editor, "ДЕЙСТВИЕ")
	mode.item_selected.emit(0)
	await process_frame
	_expect(not editor.draft.find_object(id).has("duration_seconds"), "Permanent " + kind)
	_expect(_field(editor, "ВРЕМЯ, С") == null, "Permanent upgrade still offers timer")
	editor._undo()
	await process_frame
	editor._toggle_inspector()


func _field(editor: LevelEditor, label: String) -> Control:
	for row in editor.properties.get_children():
		if row.get_child(0).text == label:
			return row.get_child(1)
	return null


func _arena(data: Dictionary) -> LevelRuntimeArena:
	var arena := RUNTIME.instantiate() as LevelRuntimeArena
	arena.configure_embedded_snapshot(JSON.stringify(data))
	root.add_child(arena)
	_expect(arena.level_loaded, "Could not load upgrade level: %s" % [arena.load_errors])
	return arena


func _test_pickups_and_pause() -> void:
	var data := _level()
	for kind: String in EQUIPMENT:
		data.objects.append(
			{"id": kind, "type": kind, "position": [400, 476], "duration_seconds": 0.3}
		)
	var arena := _arena(data)
	var hero := arena.get_level_object("hero") as Player
	await _frames(4)
	for kind: String in EQUIPMENT:
		_expect(hero.visual.get_node(EQUIPMENT[kind]).visible, kind + " did not appear")
		_expect(not arena.has_node("Geometry/LevelObjects/" + kind), kind + " not consumed")
	hero.jump_requested = true
	await _frames(2)
	paused = true
	await _frames(22)
	paused = false
	_expect(hero.has_double_jump and hero.air_jump_available, "Pause consumed the upgrade")
	hero.collect_upgrade(ARMOR, 0.5)
	await _frames(16)
	_expect(not hero.has_double_jump and not hero.air_jump_available, "Jump survived expiry")
	for kind: String in EQUIPMENT:
		var shown: bool = hero.visual.get_node(EQUIPMENT[kind]).visible
		_expect(shown == (kind == ARMOR), "Wrong expiry for " + kind)
	await _frames(18)
	_expect(not hero.visual.get_node("Shield").visible, "Armor did not expire after refresh")
	arena.free()


func _test_protection() -> void:
	var arena := _arena(_level())
	var hero := arena.get_level_object("hero") as Player
	hero.collect_upgrade(ARMOR)
	hero.collect_upgrade(ARMOR, 0.01)
	hero.collect_upgrade(INVINCIBILITY, 0.15)
	_expect(not hero.receive_lethal_hit(), "Combat bypassed invincibility")
	_expect(not hero.receive_lethal_hit(Player.DefeatCause.HAZARD), "Spikes bypassed immunity")
	await _frames(12)
	_expect(hero.visual.get_node("Shield").visible, "Invincibility spent the shield")
	_expect(not hero.receive_lethal_hit(), "First strike defeated armored player")
	_expect(not hero.visual.get_node("Shield").visible, "Spent shield stayed visible")
	_expect(hero.receive_lethal_hit(), "Armor absorbed two hits")
	arena.free()
	arena = _arena(_level())
	hero = arena.get_level_object("hero")
	for kind: String in EQUIPMENT:
		_expect(not hero.visual.get_node(EQUIPMENT[kind]).visible, kind + " leaked across arenas")
		hero.collect_upgrade(kind)
	_expect(hero.receive_lethal_hit(Player.DefeatCause.FALL), "Protection prevented pit defeat")
	_expect(not hero.collect_upgrade(ARMOR), "Defeated player accepted armor")
	arena.free()


func _test_contact_expiry() -> void:
	var data := _level()
	data.objects.append({"id": "lava", "type": "lava", "rect": [700, 456, 60, 40]})
	for x in [180, 600, 720]:
		var arena := _arena(data)
		var hero := arena.get_level_object("hero") as Player
		hero.collect_upgrade(INVINCIBILITY, 0.2)
		hero.position.x = x
		await _frames(5)
		_expect(not hero.is_defeated, "Contact defeated invincible player")
		await _frames(10)
		_expect(hero.is_defeated, "Standing in danger after expiry was safe at %d" % x)
		arena.free()
	var arena := _arena(_level())
	var hero := arena.get_level_object("hero") as Player
	hero.collect_upgrade(INVINCIBILITY, 0.2)
	hero.position.x = 600
	await _frames(4)
	hero.position.x = 400
	await _frames(12)
	_expect(not hero.is_defeated, "Old contact applied after leaving spikes")
	arena.free()


func _test_removed_enemy() -> void:
	var arena := _arena(_level())
	var hero := arena.get_level_object("hero") as Player
	hero.collect_upgrade(INVINCIBILITY, 0.2)
	hero.position.x = 180
	await _frames(4)
	arena.get_level_object("enemy").queue_free()
	await _frames(12)
	_expect(not hero.is_defeated, "Contact with removed enemy applied after expiry")
	arena.free()


func _test_shooting() -> void:
	var data := _level()
	data.objects[1].size = [14, 10]
	data.objects[1].position = [400, 491]
	var arena := _arena(data)
	var hero := arena.get_level_object("hero") as Player
	var enemy := arena.get_level_object("enemy") as PatrolEnemy
	hero.collect_upgrade(SHOOTING, 0.15)
	Input.action_press("ui_left")
	hero.attack_requested = true
	await _frames(2)
	Input.action_release("ui_left")
	_expect(not hero.attack_area.monitoring and not hero.attack_visual.visible, "Shot also punched")
	Input.action_press("ui_right")
	hero.attack_requested = true
	await _frames(3)
	Input.action_release("ui_right")
	var shots := hero.get_parent().find_children("*", "ShooterProjectile", false, false)
	_expect(
		shots.size() == 1 and shots[0].direction == Vector2.LEFT, "Turn or cooldown changed shot"
	)
	_expect(hero.facing_direction > 0, "Player did not turn after shooting")
	await _frames(14)
	_expect(enemy.velocity.x < 0 and not hero.is_defeated, "Shot vanished on expiry or hit player")
	await _frames(5)
	hero.attack_requested = true
	await _frames(2)
	_expect(hero.attack_area.monitoring and hero.attack_visual.visible, "Melee did not return")
	arena.free()


func _test_blocked_shot() -> void:
	var data := _level()
	data.objects.append({"type": "solid_rect", "id": "wall", "rect": [382, 420, 4, 76]})
	var arena := _arena(data)
	var hero := arena.get_level_object("hero") as Player
	var enemy := arena.get_level_object("enemy") as PatrolEnemy
	hero.collect_upgrade(SHOOTING)
	hero.facing_direction = -1
	hero.attack_requested = true
	await _frames(22)
	_expect(enemy.velocity.x == 0 and not hero.is_defeated, "Shot crossed adjacent wall")
	arena.free()


func _test_mobile_shot() -> void:
	var data := _level()
	data.objects[2].position = [740, 478]
	data.objects.append(
		{"id": "grate", "type": "solid_rect", "rect": [460, 420, 4, 76], "shoot_through": true}
	)
	data.objects.append({"id": "bridge", "type": "toggle_platform", "rect": [480, 300, 100, 20]})
	data.objects.append(
		{"id": "switch", "type": "hinge", "position": [500, 470], "target_id": "bridge"}
	)
	var arena := _arena(data)
	var hero := arena.get_level_object("hero") as Player
	var enemy := arena.get_level_object("enemy") as PatrolEnemy
	var bridge := arena.get_level_object("bridge") as TogglePlatform
	hero.collect_upgrade(SHOOTING)
	await _frames(3)
	Input.action_press("mobile_attack")
	await _frames(2)
	Input.action_release("mobile_attack")
	await _frames(28)
	_expect(not bridge.is_active, "Shot did not activate hinge behind grate")
	_expect(enemy.velocity.x > 0, "Mobile shot did not continue past hinge")
	arena.free()


func _frames(count: int) -> void:
	for index in count:
		await physics_frame


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
