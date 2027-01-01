class_name LevelBuilder
extends RefCounted

const LEVEL_BEHAVIOR_PRESETS := preload(
	"res://scripts/levels/level_behavior_presets.gd"
)
const LEVEL_OBJECT_CATALOG := preload(
	"res://scripts/levels/level_object_catalog.gd"
)
const SOLID_RECT_SCENE := preload(
	"res://scenes/level_solid_rect.tscn"
)
const SPIKE_TRAP_SCENE := preload("res://scenes/spike_trap.tscn")
const PLAYER_SCENE := preload("res://scenes/player.tscn")
const PATROL_ENEMY_SCENE := preload(
	"res://scenes/patrol_enemy.tscn"
)
const SHOVE_ENEMY_SCENE := preload(
	"res://scenes/shove_enemy.tscn"
)
const SHOOTER_ENEMY_SCENE := preload(
	"res://scenes/shooter_enemy.tscn"
)
const CATAPULT_PLATFORM_SCENE := preload(
	"res://scenes/rotating_platform.tscn"
)
const VERTICAL_PLATFORM_SCENE := preload(
	"res://scenes/vertical_platform.tscn"
)
const DOUBLE_JUMP_PICKUP_SCENE := preload(
	"res://scenes/double_jump_pickup.tscn"
)
const TOGGLE_PLATFORM_SCENE := preload(
	"res://scenes/toggle_platform.tscn"
)
const HINGE_SCENE := preload("res://scenes/hinge.tscn")
const PRESSURE_PLATE_SCENE := preload(
	"res://scenes/pressure_plate.tscn"
)

const LINK_COLOR := Color(0.439, 0.827, 0.816, 0.48)
const PRESSURE_LINK_COLOR := Color(1.0, 0.82, 0.36, 0.62)
const LINK_WIDTH := 3.0


static func build_into(arena: Node, data: Dictionary) -> Dictionary:
	var geometry_parent := arena.get_node_or_null("Geometry/LevelObjects")
	var actors_parent := arena.get_node_or_null("Actors")
	var errors: Array[String] = []

	if not is_instance_valid(geometry_parent):
		errors.append(
			"Runtime arena is missing Geometry/LevelObjects."
		)
	if not is_instance_valid(actors_parent):
		errors.append("Runtime arena is missing Actors.")
	if not errors.is_empty():
		return _failure(errors)

	if (
		geometry_parent.get_child_count() > 0
		or actors_parent.get_child_count() > 0
	):
		return _failure(
			["Runtime arena already contains generated level objects."]
		)

	var placements: Array[Dictionary] = []
	var objects_by_id: Dictionary = {}

	for definition: Dictionary in data["objects"]:
		var build_result := _create_object(definition)
		if not bool(build_result["ok"]):
			errors.append_array(build_result["errors"])
			_discard_placements(placements)
			return _failure(errors)

		var node := build_result["node"] as Node
		var object_id: String = definition["id"]
		if objects_by_id.has(object_id):
			errors.append(
				"Builder received duplicate object ID '%s'." % object_id
			)
			node.free()
			_discard_placements(placements)
			return _failure(errors)
		if node is SpikeTrap:
			var hazard_resolver := Callable(arena, "resolve_lethal_hazard")
			if not hazard_resolver.is_valid():
				errors.append(
					"Runtime arena cannot resolve spike_trap hazards."
				)
				node.free()
				_discard_placements(placements)
				return _failure(errors)
			(node as SpikeTrap).body_entered.connect(
				hazard_resolver.bind(
					Player.DefeatCause.HAZARD,
					Vector2.UP
				)
			)
		var parent := (
			geometry_parent
			if build_result["parent"] == "geometry"
			else actors_parent
		)
		node.name = StringName(object_id)
		node.set_meta("level_object_id", object_id)
		placements.append({"parent": parent, "node": node})
		objects_by_id[object_id] = node

	var link_result := _resolve_links(
		data["objects"],
		objects_by_id,
		placements,
		geometry_parent
	)
	if not bool(link_result["ok"]):
		_discard_placements(placements)
		return _failure(link_result["errors"])

	for placement: Dictionary in placements:
		var parent := placement["parent"] as Node
		var node := placement["node"] as Node
		if node is SpikeTrap:
			parent = _spike_parent(node, objects_by_id, parent)
		parent.add_child(node)

	return {
		"ok": true,
		"errors": [] as Array[String],
		"objects": objects_by_id,
	}


static func _spike_parent(spike: SpikeTrap, objects_by_id: Dictionary, geometry: Node) -> Node:
	var rect := Rect2(spike.position - spike.trap_size * 0.5, spike.trap_size)
	for node: Node in objects_by_id.values():
		var lift := node as VerticalPlatform
		if lift != null and LEVEL_OBJECT_CATALOG.spikes_on_lift(rect, lift.position):
			spike.position -= lift.position
			return lift.get_node("Platform")
	return geometry


static func _create_object(definition: Dictionary) -> Dictionary:
	var object_type: String = definition["type"]

	match object_type:
		LEVEL_OBJECT_CATALOG.TYPE_SOLID_RECT:
			var solid := SOLID_RECT_SCENE.instantiate()
			if not is_instance_valid(solid):
				return _object_failure(
					"Could not instantiate solid_rect."
				)

			var values: Array = definition["rect"]
			solid.call(
				"configure",
				Rect2(
					float(values[0]),
					float(values[1]),
					float(values[2]),
					float(values[3])
				),
				bool(definition.get("one_way", false)),
				bool(definition.get("shoot_through", false))
			)
			return _object_success(solid, "geometry")

		LEVEL_OBJECT_CATALOG.TYPE_SPIKE_TRAP:
			var spike := SPIKE_TRAP_SCENE.instantiate() as SpikeTrap
			if not is_instance_valid(spike):
				return _object_failure(
					"Could not instantiate spike_trap."
				)

			var values: Array = definition["rect"]
			spike.configure(
				Rect2(
					float(values[0]),
					float(values[1]),
					float(values[2]),
					float(values[3])
				)
			)
			return _object_success(spike, "geometry")

		LEVEL_OBJECT_CATALOG.TYPE_PLAYER_SPAWN:
			var player := PLAYER_SCENE.instantiate() as Player
			if not is_instance_valid(player):
				return _object_failure(
					"Could not instantiate player_spawn."
				)

			player.position = _vector_from(definition["position"])
			return _object_success(player, "actors")

		LEVEL_OBJECT_CATALOG.TYPE_PATROL_ENEMY:
			var enemy := (
				PATROL_ENEMY_SCENE.instantiate() as PatrolEnemy
			)
			if not is_instance_valid(enemy):
				return _object_failure(
					"Could not instantiate patrol_enemy."
				)

			enemy.position = _vector_from(definition["position"])
			enemy.patrol_speed = float(definition["speed"])
			enemy.patrol_direction = float(definition["direction"])
			return _object_success(enemy, "actors")

		LEVEL_OBJECT_CATALOG.TYPE_SHOVE_ENEMY:
			var enemy := (
				SHOVE_ENEMY_SCENE.instantiate() as ShoveEnemy
			)
			if not is_instance_valid(enemy):
				return _object_failure(
					"Could not instantiate shove_enemy."
				)

			enemy.position = _vector_from(definition["position"])
			enemy.patrol_direction = float(definition["direction"])
			var preset_result := _apply_shove_preset(
				enemy,
				str(
					definition.get(
						"behavior_preset",
						LEVEL_BEHAVIOR_PRESETS.STANDARD_PRESET
					)
				)
			)
			if not preset_result.is_empty():
				enemy.free()
				return _object_failure(preset_result)
			return _object_success(enemy, "actors")

		LEVEL_OBJECT_CATALOG.TYPE_SHOOTER_ENEMY:
			var enemy := (
				SHOOTER_ENEMY_SCENE.instantiate() as ShooterEnemy
			)
			if not is_instance_valid(enemy):
				return _object_failure(
					"Could not instantiate shooter_enemy."
				)

			enemy.position = _vector_from(definition["position"])
			var preset_result := _apply_shooter_preset(
				enemy,
				str(
					definition.get(
						"behavior_preset",
						LEVEL_BEHAVIOR_PRESETS.STANDARD_PRESET
					)
				)
			)
			if not preset_result.is_empty():
				enemy.free()
				return _object_failure(preset_result)
			return _object_success(enemy, "actors")

		LEVEL_OBJECT_CATALOG.TYPE_CATAPULT_PLATFORM:
			var platform := (
				CATAPULT_PLATFORM_SCENE.instantiate()
				as RotatingPlatform
			)
			if not is_instance_valid(platform):
				return _object_failure(
					"Could not instantiate catapult_platform."
				)

			platform.position = _vector_from(definition["position"])
			var preset_result := _apply_catapult_preset(
				platform,
				str(
					definition.get(
						"behavior_preset",
						LEVEL_BEHAVIOR_PRESETS.STANDARD_PRESET
					)
				)
			)
			if not preset_result.is_empty():
				platform.free()
				return _object_failure(preset_result)
			return _object_success(platform, "geometry")

		LEVEL_OBJECT_CATALOG.TYPE_VERTICAL_PLATFORM:
			var platform := (
				VERTICAL_PLATFORM_SCENE.instantiate()
				as VerticalPlatform
			)
			if not is_instance_valid(platform):
				return _object_failure(
					"Could not instantiate vertical_platform."
				)

			platform.position = _vector_from(definition["position"])
			return _object_success(platform, "geometry")

		LEVEL_OBJECT_CATALOG.TYPE_DOUBLE_JUMP_PICKUP:
			var pickup := (
				DOUBLE_JUMP_PICKUP_SCENE.instantiate()
				as DoubleJumpPickup
			)
			if not is_instance_valid(pickup):
				return _object_failure(
					"Could not instantiate double_jump_pickup."
				)

			pickup.position = _vector_from(definition["position"])
			return _object_success(pickup, "geometry")

		LEVEL_OBJECT_CATALOG.TYPE_TOGGLE_PLATFORM:
			var platform := (
				TOGGLE_PLATFORM_SCENE.instantiate()
				as TogglePlatform
			)
			if not is_instance_valid(platform):
				return _object_failure(
					"Could not instantiate toggle_platform."
				)

			var values: Array = definition["rect"]
			platform.configure(
				Rect2(
					float(values[0]),
					float(values[1]),
					float(values[2]),
					float(values[3])
				),
				bool(definition["starts_active"])
			)
			return _object_success(platform, "geometry")

		LEVEL_OBJECT_CATALOG.TYPE_TOGGLE_WALL:
			var wall := (
				TOGGLE_PLATFORM_SCENE.instantiate()
				as TogglePlatform
			)
			if not is_instance_valid(wall):
				return _object_failure(
					"Could not instantiate toggle_wall."
				)

			var values: Array = definition["rect"]
			wall.configure(
				Rect2(
					float(values[0]),
					float(values[1]),
					float(values[2]),
					float(values[3])
				),
				bool(definition["starts_active"]),
				true
			)
			return _object_success(wall, "geometry")

		LEVEL_OBJECT_CATALOG.TYPE_HINGE:
			var hinge := HINGE_SCENE.instantiate() as Hinge
			if not is_instance_valid(hinge):
				return _object_failure(
					"Could not instantiate hinge."
				)

			hinge.position = _vector_from(definition["position"])
			return _object_success(hinge, "geometry")

		LEVEL_OBJECT_CATALOG.TYPE_PRESSURE_PLATE:
			return _create_pressure_plate(definition)

	return _object_failure(
		"Builder does not support object type '%s'." % object_type
	)


static func _create_pressure_plate(definition: Dictionary) -> Dictionary:
	var plate := (
		PRESSURE_PLATE_SCENE.instantiate() as PressurePlate
	)
	if not is_instance_valid(plate):
		return _object_failure(
			"Could not instantiate pressure_plate."
		)
	var values: Array = definition["rect"]
	plate.configure(
		Rect2(
			float(values[0]),
			float(values[1]),
			float(values[2]),
			float(values[3])
		),
		bool(definition["active_while_pressed"])
	)
	return _object_success(plate, "geometry")


static func _apply_shove_preset(
	enemy: ShoveEnemy,
	preset: String
) -> String:
	var values := LEVEL_BEHAVIOR_PRESETS.values_for(
		LEVEL_OBJECT_CATALOG.TYPE_SHOVE_ENEMY,
		preset
	)
	if values.is_empty():
		return (
			"Behavior preset '%s' is not supported for shove_enemy."
			% preset
		)

	enemy.patrol_speed = float(values["patrol_speed"])
	enemy.detection_range = float(values["detection_range"])
	enemy.vertical_detection_tolerance = float(
		values["vertical_detection_tolerance"]
	)
	enemy.telegraph_time = float(values["telegraph_time"])
	enemy.lunge_speed = float(values["lunge_speed"])
	enemy.lunge_time = float(values["lunge_time"])
	enemy.recovery_time = float(values["recovery_time"])
	enemy.shove_horizontal_impulse = float(
		values["shove_horizontal_impulse"]
	)
	enemy.shove_vertical_impulse = float(
		values["shove_vertical_impulse"]
	)
	return ""


static func _apply_shooter_preset(
	enemy: ShooterEnemy,
	preset: String
) -> String:
	var values := LEVEL_BEHAVIOR_PRESETS.values_for(
		LEVEL_OBJECT_CATALOG.TYPE_SHOOTER_ENEMY,
		preset
	)
	if values.is_empty():
		return (
			"Behavior preset '%s' is not supported for shooter_enemy."
			% preset
		)

	enemy.line_length = float(values["line_length"])
	enemy.aim_time = float(values["aim_time"])
	enemy.aim_lock_time = float(values["aim_lock_time"])
	enemy.cooldown_time = float(values["cooldown_time"])
	enemy.muzzle_flash_time = float(values["muzzle_flash_time"])
	return ""


static func _apply_catapult_preset(
	platform: RotatingPlatform,
	preset: String
) -> String:
	var values := LEVEL_BEHAVIOR_PRESETS.values_for(
		LEVEL_OBJECT_CATALOG.TYPE_CATAPULT_PLATFORM,
		preset
	)
	if values.is_empty():
		return (
			"Behavior preset '%s' is not supported for catapult_platform."
			% preset
		)

	platform.warning_time = float(values["warning_time"])
	platform.swing_out_time = float(values["swing_out_time"])
	platform.swing_hold_time = float(values["swing_hold_time"])
	platform.return_time = float(values["return_time"])
	platform.clearance_time = float(values["clearance_time"])
	platform.clearance_attempts = int(values["clearance_attempts"])
	platform.swing_angle_degrees = float(
		values["swing_angle_degrees"]
	)
	platform.launch_direction = float(values["launch_direction"])
	platform.launch_impulse = Vector2(values["launch_impulse"])
	platform.clearance_impulse = Vector2(
		values["clearance_impulse"]
	)
	return ""


static func _resolve_links(
	definitions: Array,
	objects_by_id: Dictionary,
	placements: Array[Dictionary],
	geometry_parent: Node
) -> Dictionary:
	var errors: Array[String] = []
	for definition: Dictionary in definitions:
		var error := _resolve_link(
			definition,
			objects_by_id,
			placements,
			geometry_parent
		)
		if not error.is_empty():
			errors.append(error)

	if not errors.is_empty():
		return {"ok": false, "errors": errors}
	return {"ok": true, "errors": [] as Array[String]}


static func _resolve_link(
	definition: Dictionary,
	objects_by_id: Dictionary,
	placements: Array[Dictionary],
	geometry_parent: Node
) -> String:
	match str(definition["type"]):
		LEVEL_OBJECT_CATALOG.TYPE_HINGE:
			return _resolve_hinge_link(
				definition, objects_by_id, placements, geometry_parent
			)
		LEVEL_OBJECT_CATALOG.TYPE_PRESSURE_PLATE:
			return _resolve_pressure_link(
				definition, objects_by_id, placements, geometry_parent
			)
	return ""


static func _resolve_hinge_link(
	definition: Dictionary,
	objects_by_id: Dictionary,
	placements: Array[Dictionary],
	geometry_parent: Node
) -> String:
	var source_id: String = definition["id"]
	var source := objects_by_id.get(source_id) as Hinge
	if not is_instance_valid(source):
		return "Object '%s' is not a hinge during link resolution." % source_id
	var targets: Array[Node] = []
	for target_id in LEVEL_OBJECT_CATALOG.link_target_ids(definition):
		var target := objects_by_id.get(target_id) as Node
		if not _is_hinge_target(target):
			return (
				"Hinge '%s' target '%s' is missing or is not a supported mechanism."
				% [source_id, target_id]
			)
		targets.append(target)
	if targets.is_empty():
		return "Hinge '%s' has no targets." % source_id
	source.configure_targets(targets)
	_append_links(placements, geometry_parent, source, targets, LINK_COLOR)
	return ""


static func _resolve_pressure_link(
	definition: Dictionary,
	objects_by_id: Dictionary,
	placements: Array[Dictionary],
	geometry_parent: Node
) -> String:
	var source_id: String = definition["id"]
	var source := objects_by_id.get(source_id) as PressurePlate
	if not is_instance_valid(source):
		return "Object '%s' is not a pressure plate during link resolution." % source_id
	var targets: Array[Node] = []
	for target_id in LEVEL_OBJECT_CATALOG.link_target_ids(definition):
		var target := objects_by_id.get(target_id) as Node
		if not (target is TogglePlatform or target is VerticalPlatform):
			return (
				"Pressure plate '%s' target '%s' is missing or incompatible."
				% [source_id, target_id]
			)
		targets.append(target)
	if targets.is_empty():
		return "Pressure plate '%s' has no targets." % source_id
	source.configure_targets(targets)
	_append_links(placements, geometry_parent, source, targets, PRESSURE_LINK_COLOR, "PressureLink")
	return ""


static func _is_hinge_target(target: Node) -> bool:
	return (
		target is TogglePlatform
		or target is RotatingPlatform
		or target is VerticalPlatform
	)


static func _append_links(
	placements: Array[Dictionary],
	parent: Node,
	source: Node2D,
	targets: Array,
	color: Color,
	prefix := "Link"
) -> void:
	for target: Node2D in targets:
		var suffix := "-%s" % target.name if targets.size() > 1 else ""
		var cable_name := "%s_%s%s" % [prefix, source.name, suffix]
		var cable := _create_link_line(source, target, color, cable_name)
		placements.append({"parent": parent, "node": cable})


static func _create_link_line(
	source: Node2D, target: Node2D, color: Color, cable_name: String
) -> Line2D:
	var cable := Line2D.new()
	cable.name = StringName(cable_name)
	cable.z_index = -2
	cable.width = LINK_WIDTH
	cable.default_color = color
	cable.points = PackedVector2Array([source.position, target.position])
	cable.set_meta("level_link_source_id", str(source.name))
	cable.set_meta("level_link_target_id", str(target.name))
	return cable


static func _vector_from(values: Array) -> Vector2:
	return Vector2(float(values[0]), float(values[1]))


static func _object_success(node: Node, parent: String) -> Dictionary:
	return {
		"ok": true,
		"errors": [] as Array[String],
		"node": node,
		"parent": parent,
	}


static func _object_failure(message: String) -> Dictionary:
	var errors: Array[String] = [message]
	return {
		"ok": false,
		"errors": errors,
		"node": null,
		"parent": "",
	}


static func _failure(errors: Array[String]) -> Dictionary:
	return {
		"ok": false,
		"errors": errors,
		"objects": {},
	}


static func _discard_placements(
	placements: Array[Dictionary]
) -> void:
	for placement: Dictionary in placements:
		var node := placement["node"] as Node
		if is_instance_valid(node):
			node.free()
