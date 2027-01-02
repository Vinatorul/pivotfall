class_name LevelObjectCatalog
extends RefCounted

const TYPE_SOLID_RECT: String = "solid_rect"
const TYPE_WATER: String = "water"
const TYPE_LAVA: String = "lava"
const TYPE_SPIKE_TRAP: String = "spike_trap"
const TYPE_PLAYER_SPAWN: String = "player_spawn"
const TYPE_PATROL_ENEMY: String = "patrol_enemy"
const TYPE_SHOVE_ENEMY: String = "shove_enemy"
const TYPE_SHOOTER_ENEMY: String = "shooter_enemy"
const TYPE_CATAPULT_PLATFORM: String = "catapult_platform"
const TYPE_PISTON: String = "piston"
const TYPE_VERTICAL_PLATFORM: String = "vertical_platform"
const TYPE_DOUBLE_JUMP_PICKUP: String = "double_jump_pickup"
const TYPE_ARMOR_PICKUP: String = "armor_pickup"
const TYPE_INVINCIBILITY_PICKUP: String = "invincibility_pickup"
const TYPE_SHOOTING_PICKUP: String = "shooting_pickup"
const TYPE_TOGGLE_PLATFORM: String = "toggle_platform"
const TYPE_TOGGLE_WALL: String = "toggle_wall"
const TYPE_PRESSURE_PLATE: String = "pressure_plate"
const TYPE_HINGE: String = "hinge"
const BOUNCY_BORDERS := {
	"bouncy_ceiling": "Ceiling",
	"bouncy_left_wall": "LeftWall",
	"bouncy_right_wall": "RightWall",
}

enum Category {
	RECT,
	POINT,
	ACTOR,
	ENEMY,
	SUPPORT,
	HINGE_TARGET,
	PRESSURE_TARGET,
	PROJECTILE_BLOCKER,
}

const PICKUP_TYPES: Array[String] = [
	TYPE_DOUBLE_JUMP_PICKUP,
	TYPE_ARMOR_PICKUP,
	TYPE_INVINCIBILITY_PICKUP,
	TYPE_SHOOTING_PICKUP,
]
const _SUPPORTED_TYPES: Array[String] = [
	TYPE_SOLID_RECT,
	TYPE_WATER,
	TYPE_LAVA,
	TYPE_SPIKE_TRAP,
	TYPE_PLAYER_SPAWN,
	TYPE_PATROL_ENEMY,
	TYPE_SHOVE_ENEMY,
	TYPE_SHOOTER_ENEMY,
	TYPE_CATAPULT_PLATFORM,
	TYPE_PISTON,
	TYPE_VERTICAL_PLATFORM,
	TYPE_DOUBLE_JUMP_PICKUP,
	TYPE_ARMOR_PICKUP,
	TYPE_INVINCIBILITY_PICKUP,
	TYPE_SHOOTING_PICKUP,
	TYPE_TOGGLE_PLATFORM,
	TYPE_TOGGLE_WALL,
	TYPE_PRESSURE_PLATE,
	TYPE_HINGE,
]
const _RECT_TYPES: Array[String] = [
	TYPE_SOLID_RECT,
	TYPE_WATER,
	TYPE_LAVA,
	TYPE_SPIKE_TRAP,
	TYPE_TOGGLE_PLATFORM,
	TYPE_TOGGLE_WALL,
	TYPE_PRESSURE_PLATE,
]
const _POINT_TYPES: Array[String] = [
	TYPE_PLAYER_SPAWN,
	TYPE_DOUBLE_JUMP_PICKUP,
	TYPE_ARMOR_PICKUP,
	TYPE_INVINCIBILITY_PICKUP,
	TYPE_SHOOTING_PICKUP,
	TYPE_PATROL_ENEMY,
	TYPE_SHOVE_ENEMY,
	TYPE_SHOOTER_ENEMY,
	TYPE_CATAPULT_PLATFORM,
	TYPE_PISTON,
	TYPE_VERTICAL_PLATFORM,
	TYPE_HINGE,
]
const _ENEMY_TYPES: Array[String] = [
	TYPE_PATROL_ENEMY,
	TYPE_SHOVE_ENEMY,
	TYPE_SHOOTER_ENEMY,
]
const _SUPPORT_TYPES: Array[String] = [
	TYPE_SOLID_RECT,
	TYPE_TOGGLE_PLATFORM,
	TYPE_TOGGLE_WALL,
	TYPE_CATAPULT_PLATFORM,
	TYPE_PISTON,
	TYPE_VERTICAL_PLATFORM,
]
const _HINGE_TARGET_TYPES: Array[String] = [
	TYPE_TOGGLE_PLATFORM,
	TYPE_TOGGLE_WALL,
	TYPE_CATAPULT_PLATFORM,
	TYPE_PISTON,
	TYPE_VERTICAL_PLATFORM,
]
const _PRESSURE_TARGET_TYPES: Array[String] = [
	TYPE_TOGGLE_PLATFORM,
	TYPE_TOGGLE_WALL,
	TYPE_PISTON,
	TYPE_VERTICAL_PLATFORM,
]
const _ACTOR_HALF_EXTENTS: Dictionary[String, Vector2i] = {
	TYPE_PLAYER_SPAWN: Vector2i(14, 20),
	TYPE_PATROL_ENEMY: Vector2i(15, 18),
	TYPE_SHOVE_ENEMY: Vector2i(16, 19),
	TYPE_SHOOTER_ENEMY: Vector2i(17, 19),
}
const LIFT_TRAVEL := 136.0
const LIFT_DIRECTIONS := {
	"down": Vector2.DOWN, "left": Vector2.LEFT, "right": Vector2.RIGHT, "up": Vector2.UP
}
const CATAPULT_CLEARANCE := 52.0
const _POINT_SIZES := {
	TYPE_CATAPULT_PLATFORM: Vector2(180, 20),
	TYPE_PISTON: Vector2(80, 20),
	TYPE_VERTICAL_PLATFORM: Vector2(80, 20),
	TYPE_HINGE: Vector2(36, 36),
}
const PATROL_VARIANTS := {
	"normal": "Обычный",
	"armored": "Броня",
	"sniper_only": "Мишень",
	"crush_only": "Глыба",
	"drowns": "Тонет",
	"lava_proof": "Огнеупорный",
}
const _BEHAVIOR_DEFAULTS := {
	TYPE_SHOVE_ENEMY:
	{
		"patrol_speed": 55.0,
		"detection_range": 180.0,
		"vertical_detection_tolerance": 48.0,
		"telegraph_time": 0.5,
		"lunge_speed": 420.0,
		"lunge_time": 0.28,
		"recovery_time": 0.55,
		"shove_horizontal_impulse": 520.0,
		"shove_vertical_impulse": -140.0,
	},
	TYPE_SHOOTER_ENEMY:
	{
		"line_length": 900.0,
		"aim_time": 0.7,
		"aim_lock_time": 0.23,
		"cooldown_time": 1.3,
		"muzzle_flash_time": 0.1,
	},
	TYPE_CATAPULT_PLATFORM:
	{
		"launch_impulse": [700.0, -280.0],
		"launch_direction": 1,
		"swing_angle_degrees": 55.0,
		"warning_time": 0.3,
		"swing_out_time": 0.18,
		"swing_hold_time": 0.08,
		"return_time": 0.28,
		"clearance_time": 0.1,
		"clearance_attempts": 2,
		"clearance_impulse": [420.0, -360.0],
	},
}


static func behavior(object: Dictionary) -> Dictionary:
	var defaults: Dictionary = _BEHAVIOR_DEFAULTS.get(object.get("type", ""), {})
	var values := {}
	for key: String in defaults:
		values[key] = object.get(key, defaults[key])
	return values


static func object_size(object: Dictionary) -> Vector2:
	if object.has("rect"):
		var rect: Array = object["rect"]
		return Vector2(rect[2], rect[3])
	if object.has("size"):
		var dimensions: Array = object["size"]
		return Vector2(dimensions[0], dimensions[1])
	var type_id: String = object.get("type", "")
	if type_id in PICKUP_TYPES:
		return Vector2(24, 24)
	if has_actor_half_extents(type_id):
		return Vector2(actor_half_extents(type_id)) * 2.0
	return _POINT_SIZES.get(type_id, Vector2.ZERO)


static func object_rect(object: Dictionary) -> Rect2:
	var dimensions := object_size(object)
	if object.has("rect"):
		var rect: Array = object["rect"]
		return Rect2(Vector2(rect[0], rect[1]), dimensions)
	var point: Array = object["position"]
	var offset := dimensions * 0.5
	if object["type"] == TYPE_CATAPULT_PLATFORM:
		offset.x = 0.0
	return Rect2(Vector2(point[0], point[1]) - offset, dimensions)


static func is_lift(type_id: String) -> bool:
	return type_id == TYPE_VERTICAL_PLATFORM or type_id == TYPE_PISTON


static func lift_offset(object: Dictionary) -> Vector2:
	var direction: Vector2 = LIFT_DIRECTIONS[object.get("travel_direction", "down")]
	return direction * float(object.get("travel_distance", LIFT_TRAVEL))


static func lift_corridor(deck: Rect2, object: Dictionary) -> Rect2:
	var destination := Rect2(deck.position + lift_offset(object), deck.size)
	return deck.merge(destination)


static func passenger_height(objects: Array) -> float:
	var height := 0.0
	for object: Dictionary in objects:
		if has_actor_half_extents(object["type"]):
			height = maxf(height, object_size(object).y)
	return height if height > 0 else actor_half_extents(TYPE_PLAYER_SPAWN).y * 2.0


static func point_clearance(object: Dictionary) -> Vector2:
	var half_size := object_size(object) * 0.5
	if object["type"] in PICKUP_TYPES:
		return (half_size * 1.05 + Vector2(2, 2)).ceil()
	return half_size


static func supported_types() -> Array[String]:
	return _copy_types(_SUPPORTED_TYPES)


static func is_supported_type(type_id: String) -> bool:
	return _SUPPORTED_TYPES.has(type_id)


static func link_target_ids(source: Dictionary) -> Array[String]:
	var ids: Array[String] = []
	if source.has("target_ids"):
		ids.assign(source["target_ids"])
	elif not str(source.get("target_id", "")).is_empty():
		ids.append(source["target_id"])
	return ids


static func link_fields(ids: Array[String]) -> Dictionary:
	if ids.size() > 1:
		return {"target_ids": ids}
	return {"target_id": "" if ids.is_empty() else ids[0]}


static func category_types(category: Category) -> Array[String]:
	match category:
		Category.RECT:
			return _copy_types(_RECT_TYPES)
		Category.POINT:
			return _copy_types(_POINT_TYPES)
		Category.ACTOR:
			return _actor_types()
		Category.ENEMY:
			return _copy_types(_ENEMY_TYPES)
		Category.SUPPORT, Category.PROJECTILE_BLOCKER:
			return _copy_types(_SUPPORT_TYPES)
		Category.HINGE_TARGET:
			return _copy_types(_HINGE_TARGET_TYPES)
		Category.PRESSURE_TARGET:
			return _copy_types(_PRESSURE_TARGET_TYPES)
	return [] as Array[String]


static func is_in_category(type_id: String, category: Category) -> bool:
	match category:
		Category.RECT:
			return _RECT_TYPES.has(type_id)
		Category.POINT:
			return _POINT_TYPES.has(type_id)
		Category.ACTOR:
			return _ACTOR_HALF_EXTENTS.has(type_id)
		Category.ENEMY:
			return _ENEMY_TYPES.has(type_id)
		Category.SUPPORT, Category.PROJECTILE_BLOCKER:
			return _SUPPORT_TYPES.has(type_id)
		Category.HINGE_TARGET:
			return _HINGE_TARGET_TYPES.has(type_id)
		Category.PRESSURE_TARGET:
			return _PRESSURE_TARGET_TYPES.has(type_id)
	return false


static func has_actor_half_extents(type_id: String) -> bool:
	return _ACTOR_HALF_EXTENTS.has(type_id)


static func actor_half_extents(type_id: String) -> Vector2i:
	return _ACTOR_HALF_EXTENTS.get(type_id, Vector2i.ZERO)


static func spikes_on_surface(spikes: Rect2, deck: Rect2) -> bool:
	return (
		(spikes.end.y == floorf(deck.position.y) or spikes.position.y == ceilf(deck.end.y))
		and spikes.position.x >= deck.position.x
		and spikes.end.x <= deck.end.x
	)


static func spike_support(rect: Rect2, objects: Array) -> Dictionary:
	for object: Variant in objects:
		if not object is Dictionary or object.get("type") not in _SUPPORT_TYPES:
			continue
		if spikes_on_surface(rect, object_rect(object)):
			return object
	return {}


static func spikes_below(rect: Rect2, support: Dictionary) -> bool:
	if support.is_empty():
		return rect.position.y == LevelDataValidator.PLAYFIELD_TOP
	return rect.position.y == ceilf(object_rect(support).end.y)


static func moved_spikes(spike: Dictionary, source: Rect2, target: Rect2) -> Array:
	var rect := object_rect(spike)
	var left := ceili(target.position.x)
	var right := floori(target.end.x)
	if not spikes_on_surface(rect, source) or left >= right:
		return []
	var width := mini(spike["rect"][2], right - left)
	var height: int = spike["rect"][3]
	var x := int(rect.position.x) + roundi(target.get_center().x) - roundi(source.get_center().x)
	var below := rect.position.y == ceilf(source.end.y)
	var y := ceili(target.end.y) if below else floori(target.position.y) - height
	return [clampi(x, left, right - width), y, width, height]


static func _actor_types() -> Array[String]:
	var result: Array[String] = []
	for type_id: String in _ACTOR_HALF_EXTENTS:
		result.append(type_id)
	return result


static func _copy_types(source: Array[String]) -> Array[String]:
	var result: Array[String] = []
	result.assign(source)
	return result
