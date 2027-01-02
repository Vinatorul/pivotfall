class_name LevelBuilder
extends RefCounted

const LEVEL_OBJECT_CATALOG := preload(
	"res://scripts/levels/level_object_catalog.gd"
)
const SOLID_RECT_SCENE := preload(
	"res://scenes/level_solid_rect.tscn"
)
const LIQUID_SCENE := preload("res://scenes/liquid_zone.tscn")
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
const UPGRADE_SCENE := preload("res://scenes/upgrade_pickup.tscn")
const TOGGLE_PLATFORM_SCENE := preload(
	"res://scenes/toggle_platform.tscn"
)
const HINGE_SCENE := preload("res://scenes/hinge.tscn")
const PRESSURE_PLATE_SCENE := preload(
	"res://scenes/pressure_plate.tscn"
)

const OBJECT_SCENES := {
	LEVEL_OBJECT_CATALOG.TYPE_SOLID_RECT: SOLID_RECT_SCENE,
	LEVEL_OBJECT_CATALOG.TYPE_WATER: LIQUID_SCENE,
	LEVEL_OBJECT_CATALOG.TYPE_LAVA: LIQUID_SCENE,
	LEVEL_OBJECT_CATALOG.TYPE_SPIKE_TRAP: SPIKE_TRAP_SCENE,
	LEVEL_OBJECT_CATALOG.TYPE_PRESSURE_PLATE: PRESSURE_PLATE_SCENE,
	LEVEL_OBJECT_CATALOG.TYPE_TOGGLE_PLATFORM: TOGGLE_PLATFORM_SCENE,
	LEVEL_OBJECT_CATALOG.TYPE_TOGGLE_WALL: TOGGLE_PLATFORM_SCENE,
	LEVEL_OBJECT_CATALOG.TYPE_PLAYER_SPAWN: PLAYER_SCENE,
	LEVEL_OBJECT_CATALOG.TYPE_PATROL_ENEMY: PATROL_ENEMY_SCENE,
	LEVEL_OBJECT_CATALOG.TYPE_SHOVE_ENEMY: SHOVE_ENEMY_SCENE,
	LEVEL_OBJECT_CATALOG.TYPE_SHOOTER_ENEMY: SHOOTER_ENEMY_SCENE,
	LEVEL_OBJECT_CATALOG.TYPE_CATAPULT_PLATFORM: CATAPULT_PLATFORM_SCENE,
	LEVEL_OBJECT_CATALOG.TYPE_PISTON: VERTICAL_PLATFORM_SCENE,
	LEVEL_OBJECT_CATALOG.TYPE_VERTICAL_PLATFORM: VERTICAL_PLATFORM_SCENE,
	LEVEL_OBJECT_CATALOG.TYPE_DOUBLE_JUMP_PICKUP: UPGRADE_SCENE,
	LEVEL_OBJECT_CATALOG.TYPE_ARMOR_PICKUP: UPGRADE_SCENE,
	LEVEL_OBJECT_CATALOG.TYPE_INVINCIBILITY_PICKUP: UPGRADE_SCENE,
	LEVEL_OBJECT_CATALOG.TYPE_SHOOTING_PICKUP: UPGRADE_SCENE,
	LEVEL_OBJECT_CATALOG.TYPE_HINGE: HINGE_SCENE,
}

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
		if node is SpikeTrap or node is LiquidZone:
			var hazard_resolver := Callable(arena, "resolve_lethal_hazard")
			if not hazard_resolver.is_valid():
				errors.append("Runtime arena cannot resolve %s hazards." % definition["type"])
				node.free()
				_discard_placements(placements)
				return _failure(errors)
			if node is LiquidZone:
				node.lethal_contact.connect(
					hazard_resolver.bind(Player.DefeatCause.LAVA, Vector2.UP)
				)
			else:
				node.body_entered.connect(_spike_hit.bind(node, hazard_resolver))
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

	_configure_borders(arena, data["canvas"])
	for placement: Dictionary in placements:
		var parent := placement["parent"] as Node
		var node := placement["node"] as Node
		if node is SpikeTrap:
			parent = _spike_parent(node, data["objects"], objects_by_id, parent)
		parent.add_child(node)

	return {
		"ok": true,
		"errors": [] as Array[String],
		"objects": objects_by_id,
	}


static func _configure_borders(arena: Node, canvas: Dictionary) -> void:
	for key: String in LEVEL_OBJECT_CATALOG.BOUNCY_BORDERS:
		if canvas.get(key, false):
			var wall := arena.get_node("Geometry/" + LEVEL_OBJECT_CATALOG.BOUNCY_BORDERS[key])
			var collision := wall.get_node("CollisionShape2D") as CollisionShape2D
			BouncySurface.attach(wall, collision.shape.get_rect())


static func _spike_hit(body: Node2D, spike: SpikeTrap, resolver: Callable) -> void:
	if spike.catapult_above and spike.catapult_above.is_launching(body):
		return
	if body is Player and body.defer_protected_contact(spike, _spike_hit.bind(spike, resolver)):
		return
	resolver.call(body, Player.DefeatCause.HAZARD, -spike.global_transform.y)


static func _spike_parent(
	spike: SpikeTrap, definitions: Array, objects_by_id: Dictionary, geometry: Node
) -> Node:
	var rect := Rect2(spike.position - spike.trap_size * 0.5, spike.trap_size)
	var support := LEVEL_OBJECT_CATALOG.spike_support(rect, definitions)
	var below := LEVEL_OBJECT_CATALOG.spikes_below(rect, support)
	if below:
		spike.rotation = PI
	if support.is_empty() or support["type"] == LEVEL_OBJECT_CATALOG.TYPE_SOLID_RECT:
		return geometry
	var mechanism := objects_by_id[support["id"]] as Node2D
	spike.position -= mechanism.position
	if mechanism is VerticalPlatform:
		return mechanism.get_node("Platform")
	if mechanism is RotatingPlatform:
		if below:
			spike.catapult_above = mechanism
		return mechanism.get_node("VisualPivot")
	return mechanism


static func _create_object(definition: Dictionary) -> Dictionary:
	var type: String = definition["type"]
	var scene: PackedScene = OBJECT_SCENES.get(type)
	if not is_instance_valid(scene):
		return _object_failure("Builder does not support object type '%s'." % type)
	var node := scene.instantiate() as Node2D
	if not is_instance_valid(node):
		return _object_failure("Could not instantiate %s." % type)
	if LEVEL_OBJECT_CATALOG.is_in_category(type, LEVEL_OBJECT_CATALOG.Category.RECT):
		_configure_rect_object(node, definition)
	else:
		_configure_point_object(node, definition)
	if definition.get("bouncy", false):
		var rect := LEVEL_OBJECT_CATALOG.object_rect(definition)
		rect.position -= node.position
		BouncySurface.attach(node, rect)
	var actor := LEVEL_OBJECT_CATALOG.is_in_category(type, LEVEL_OBJECT_CATALOG.Category.ACTOR)
	return _object_success(node, "actors" if actor else "geometry")


static func _configure_rect_object(node: Node2D, definition: Dictionary) -> void:
	var rect := LEVEL_OBJECT_CATALOG.object_rect(definition)
	match definition["type"]:
		LEVEL_OBJECT_CATALOG.TYPE_SOLID_RECT:
			(node as LevelSolidRect).configure(
				rect,
				definition.get("one_way", false),
				definition.get("shoot_through", false),
				definition.get("ice", false)
			)
		LEVEL_OBJECT_CATALOG.TYPE_WATER, LEVEL_OBJECT_CATALOG.TYPE_LAVA:
			(node as LiquidZone).configure(rect, definition["type"])
		LEVEL_OBJECT_CATALOG.TYPE_SPIKE_TRAP:
			(node as SpikeTrap).configure(rect)
		LEVEL_OBJECT_CATALOG.TYPE_PRESSURE_PLATE:
			(node as PressurePlate).configure(rect, definition["active_while_pressed"])
		LEVEL_OBJECT_CATALOG.TYPE_TOGGLE_PLATFORM, LEVEL_OBJECT_CATALOG.TYPE_TOGGLE_WALL:
			var wall: bool = definition["type"] == LEVEL_OBJECT_CATALOG.TYPE_TOGGLE_WALL
			(node as TogglePlatform).configure(rect, definition["starts_active"], wall)


static func _configure_point_object(node: Node2D, definition: Dictionary) -> void:
	var type: String = definition["type"]
	node.position = _vector_from(definition["position"])
	node.call("configure_size", LEVEL_OBJECT_CATALOG.object_size(definition))
	if node is UpgradePickup:
		node.upgrade_type = type
		node.duration_seconds = definition.get("duration_seconds", INF)
	if node is VerticalPlatform:
		node.is_piston = type == LEVEL_OBJECT_CATALOG.TYPE_PISTON
		node.travel_offset = LEVEL_OBJECT_CATALOG.lift_offset(definition)
	if type == LEVEL_OBJECT_CATALOG.TYPE_PATROL_ENEMY:
		(node as PatrolEnemy).patrol_speed = float(definition["speed"])
		(node as PatrolEnemy).variant_id = definition.get("variant", "normal")
	if type in [LEVEL_OBJECT_CATALOG.TYPE_PATROL_ENEMY, LEVEL_OBJECT_CATALOG.TYPE_SHOVE_ENEMY]:
		(node as PatrolEnemy).patrol_direction = float(definition["direction"])
	var behavior := LEVEL_OBJECT_CATALOG.behavior(definition)
	for key: String in behavior:
		var value: Variant = behavior[key]
		node.set(key, _vector_from(value) if value is Array else value)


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
