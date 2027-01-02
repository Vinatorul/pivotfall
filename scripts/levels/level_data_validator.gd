class_name LevelDataValidator
extends RefCounted

## Validates untrusted level data and returns a canonical dictionary for LevelBuilder.
##
## Public results always have the shape:
##     {
##         "ok": bool,
##         "data": Dictionary,
##         "errors": Array[String],
##         "warnings": Array[String],
##     }
## Invalid input never exposes partially normalized data through `data`.

const OBJECT_CATALOG := preload(
	"res://scripts/levels/level_object_catalog.gd"
)

const SCHEMA_VERSION := 1

const DEFAULT_OBJECTIVE := ""
const DEFAULT_CLEAR_MESSAGE := "АРЕНА ПРОЙДЕНА  /  ПЕРЕЗАПУСК..."
const DEFAULT_PATROL_DIRECTION := -1
const DEFAULT_PATROL_SPEED := 85.0

const MAX_LEVEL_ID_LENGTH := 64
const MAX_OBJECT_ID_LENGTH := 64
const MAX_TITLE_LENGTH := 80
const MAX_UI_TEXT_LENGTH := 160
const CANVAS_WIDTH := 960
const CANVAS_HEIGHT := 540
const PLAYFIELD_LEFT := 32
const PLAYFIELD_TOP := 32
const PLAYFIELD_RIGHT := 928
const PLAYFIELD_BOTTOM := 540
const MAX_GRID_SIZE := 512
const MAX_OBJECTS := 512
const MAX_PATROL_SPEED := 1000.0
const MAX_SAFE_FLOAT_INTEGER := 9_007_199_254_740_991.0
const MAX_SUPPORT_WARNING_GAP := 64.0
const MIN_SHOVE_RUNWAY := 48.0
const PLAYFIELD := Rect2(
	PLAYFIELD_LEFT, PLAYFIELD_TOP, PLAYFIELD_RIGHT - PLAYFIELD_LEFT, PLAYFIELD_BOTTOM - PLAYFIELD_TOP
)

const ROOT_KEYS := [
	"schema_version",
	"level_id",
	"title",
	"objective",
	"clear_message",
	"canvas",
	"objects",
]
const CANVAS_KEYS := ["width", "height", "grid_size"]
const SOLID_RECT_KEYS := ["id", "type", "rect", "one_way", "shoot_through", "ice"]
const SIMPLE_RECT_KEYS := ["id", "type", "rect"]
const POINT_KEYS := ["id", "type", "position", "size"]
const TOGGLE_KEYS := ["id", "type", "rect", "starts_active"]
const SUPPORT_KEYS := ["bouncy"]
const PRESSURE_PLATE_KEYS := [
	"id",
	"type",
	"rect",
	"target_id",
	"target_ids",
	"active_while_pressed",
]


## Parses JSON text, then applies the same validation as dictionary input.
static func validate_json(source: String) -> Dictionary:
	var parser := JSON.new()
	var parse_error := parser.parse(source)
	if parse_error != OK:
		return _failure([
			"Invalid JSON at line %d: %s."
			% [parser.get_error_line(), parser.get_error_message()]
		])

	return validate_and_normalize(parser.data)


## Validates a dictionary-like Variant and returns canonical, builder-safe data.
static func validate_and_normalize(raw: Variant) -> Dictionary:
	var errors: Array[String] = []
	if typeof(raw) != TYPE_DICTIONARY:
		errors.append("Level data must be a dictionary.")
		return _failure(errors)

	var root: Dictionary = raw
	_reject_unknown_keys(root, ROOT_KEYS, "root", errors)

	var normalized := {
		"schema_version": SCHEMA_VERSION,
		"level_id": "",
		"title": "",
		"objective": DEFAULT_OBJECTIVE,
		"clear_message": DEFAULT_CLEAR_MESSAGE,
		"canvas": {},
		"objects": [],
	}

	if _require_key(root, "schema_version", "root", errors):
		var schema_version: Variant = _read_integer(
			root["schema_version"],
			"root.schema_version",
			errors
		)
		if schema_version != null:
			if schema_version != SCHEMA_VERSION:
				errors.append(
					"root.schema_version must be %d; got %d."
					% [SCHEMA_VERSION, schema_version]
				)
			else:
				normalized["schema_version"] = schema_version

	if _require_key(root, "level_id", "root", errors):
		var level_id := _read_stable_id(
			root["level_id"],
			"root.level_id",
			MAX_LEVEL_ID_LENGTH,
			errors
		)
		if not level_id.is_empty():
			if _is_windows_reserved_file_name(level_id):
				errors.append(
					(
						"root.level_id must not be a reserved Windows "
						+ "file name."
					)
				)
			else:
				normalized["level_id"] = level_id

	if _require_key(root, "title", "root", errors):
		var title: Variant = _read_text(
			root["title"],
			"root.title",
			1,
			MAX_TITLE_LENGTH,
			errors
		)
		if title != null:
			normalized["title"] = title

	if root.has("objective"):
		var objective: Variant = _read_text(
			root["objective"],
			"root.objective",
			0,
			MAX_UI_TEXT_LENGTH,
			errors
		)
		if objective != null:
			normalized["objective"] = objective

	if root.has("clear_message"):
		var clear_message: Variant = _read_text(
			root["clear_message"],
			"root.clear_message",
			1,
			MAX_UI_TEXT_LENGTH,
			errors
		)
		if clear_message != null:
			normalized["clear_message"] = clear_message

	var canvas_size := Vector2i.ZERO
	if _require_key(root, "canvas", "root", errors):
		var canvas_result := _validate_canvas(root["canvas"], errors)
		if canvas_result["ok"]:
			normalized["canvas"] = canvas_result["data"]
			canvas_size = Vector2i(
				canvas_result["data"]["width"],
				canvas_result["data"]["height"]
			)

	var normalized_objects: Array[Dictionary] = []
	var player_count := 0
	var enemy_count := 0
	var declared_object_ids := {}
	if _require_key(root, "objects", "root", errors):
		if typeof(root["objects"]) != TYPE_ARRAY:
			errors.append("root.objects must be an array.")
		else:
			var objects: Array = root["objects"]
			if objects.size() > MAX_OBJECTS:
				errors.append(
					"root.objects may contain at most %d objects."
					% MAX_OBJECTS
				)

			var object_count_to_validate := mini(
				objects.size(),
				MAX_OBJECTS
			)
			for index in object_count_to_validate:
				var object_result := _validate_object(
					objects[index],
					index,
					canvas_size,
					declared_object_ids,
					errors
				)
				if not object_result["ok"]:
					continue

				var normalized_object: Dictionary = object_result["data"]
				normalized_objects.append(normalized_object)
				if normalized_object["type"] == OBJECT_CATALOG.TYPE_PLAYER_SPAWN:
					player_count += 1
				if OBJECT_CATALOG.is_in_category(normalized_object["type"], OBJECT_CATALOG.Category.ENEMY):
					enemy_count += 1

	if player_count != 1:
		errors.append(
			"root.objects must contain exactly one player_spawn; found %d."
			% player_count
		)
	if enemy_count < 1:
		errors.append(
			"root.objects must contain at least one enemy."
		)

	_validate_links(
		normalized_objects,
		declared_object_ids,
		errors
	)
	_validate_spike_trap_placements(normalized_objects, errors)
	_validate_actor_placements(normalized_objects, errors)
	normalized["objects"] = normalized_objects
	if not errors.is_empty():
		return _failure(errors)

	return {
		"ok": true,
		"data": normalized,
		"errors": errors,
		"warnings": _collect_warnings(normalized_objects),
	}


static func _validate_canvas(raw: Variant, errors: Array[String]) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		errors.append("root.canvas must be a dictionary.")
		return {"ok": false, "data": {}}

	var canvas: Dictionary = raw
	var borders := OBJECT_CATALOG.BOUNCY_BORDERS.keys()
	_reject_unknown_keys(canvas, CANVAS_KEYS + borders, "root.canvas", errors)
	var error_count_before := errors.size()
	var width: Variant = null
	var height: Variant = null
	var grid_size: Variant = null

	if _require_key(canvas, "width", "root.canvas", errors):
		width = _read_integer(
			canvas["width"],
			"root.canvas.width",
			errors,
			1,
			CANVAS_WIDTH
		)
	if _require_key(canvas, "height", "root.canvas", errors):
		height = _read_integer(
			canvas["height"],
			"root.canvas.height",
			errors,
			1,
			CANVAS_HEIGHT
		)
	if _require_key(canvas, "grid_size", "root.canvas", errors):
		grid_size = _read_integer(
			canvas["grid_size"],
			"root.canvas.grid_size",
			errors,
			1,
			MAX_GRID_SIZE
		)

	if width != null and width != CANVAS_WIDTH:
		errors.append(
			"root.canvas.width must be %d for schema version %d."
			% [CANVAS_WIDTH, SCHEMA_VERSION]
		)
	if height != null and height != CANVAS_HEIGHT:
		errors.append(
			"root.canvas.height must be %d for schema version %d."
			% [CANVAS_HEIGHT, SCHEMA_VERSION]
		)
	if (
		width != null
		and height != null
		and grid_size != null
		and grid_size > mini(width, height)
	):
		errors.append(
			"root.canvas.grid_size must not exceed the canvas dimensions."
		)

	var data := {"width": width, "height": height, "grid_size": grid_size}
	for key: String in borders:
		if _read_boolean(canvas.get(key, false), "root.canvas." + key, errors):
			data[key] = true
	if errors.size() != error_count_before:
		return {"ok": false, "data": {}}
	return {"ok": true, "data": data}


static func _validate_object(
	raw: Variant, index: int, canvas_size: Vector2i, known_ids: Dictionary, errors: Array[String]
) -> Dictionary:
	var path := "root.objects[%d]" % index
	if typeof(raw) != TYPE_DICTIONARY:
		errors.append("%s must be a dictionary." % path)
		return {"ok": false, "data": {}}

	var object: Dictionary = raw
	var before := errors.size()
	var object_id := _read_object_id(object, path, index, known_ids, errors)
	if not _require_key(object, "type", path, errors):
		return {"ok": false, "data": {}}
	if typeof(object["type"]) != TYPE_STRING:
		errors.append("%s.type must be a string." % path)
		return {"ok": false, "data": {}}
	var object_type: String = object["type"]
	var data := {"id": object_id, "type": object_type}
	if object.has("bouncy") and _read_boolean(object["bouncy"], path + ".bouncy", errors):
		data["bouncy"] = true
	if OBJECT_CATALOG.is_in_category(object_type, OBJECT_CATALOG.Category.POINT):
		_read_point(object, data, path, canvas_size, errors)
	elif object_type == OBJECT_CATALOG.TYPE_PRESSURE_PLATE:
		return _validate_pressure_plate(object, path, object_id, canvas_size, errors)
	elif OBJECT_CATALOG.is_in_category(object_type, OBJECT_CATALOG.Category.RECT):
		_read_rect(object, data, path, canvas_size, errors)
	else:
		errors.append("%s.type '%s' is not supported." % [path, object_type])
	return {"ok": errors.size() == before, "data": data}


static func _read_object_id(
	object: Dictionary, path: String, index: int, known_ids: Dictionary, errors: Array[String]
) -> String:
	if not _require_key(object, "id", path, errors):
		return ""
	var id := _read_stable_id(object["id"], "%s.id" % path, MAX_OBJECT_ID_LENGTH, errors)
	if not id.is_empty():
		if known_ids.has(id):
			errors.append(
				"%s.id duplicates '%s' from root.objects[%d]." % [path, id, known_ids[id]]
			)
		else:
			known_ids[id] = index
	return id


static func _read_rect(
	object: Dictionary, data: Dictionary, path: String, canvas_size: Vector2i, errors: Array[String]
) -> void:
	match data["type"]:
		OBJECT_CATALOG.TYPE_SOLID_RECT:
			_reject_unknown_keys(object, SOLID_RECT_KEYS + SUPPORT_KEYS, path, errors)
			_read_solid_flags(object, data, path, errors)
		OBJECT_CATALOG.TYPE_SPIKE_TRAP, OBJECT_CATALOG.TYPE_WATER, OBJECT_CATALOG.TYPE_LAVA:
			_reject_unknown_keys(object, SIMPLE_RECT_KEYS, path, errors)
		_:
			_reject_unknown_keys(object, TOGGLE_KEYS + SUPPORT_KEYS, path, errors)
			data["starts_active"] = _read_boolean(
				object.get("starts_active", true), path + ".starts_active", errors
			)
	if not _require_key(object, "rect", path, errors):
		return
	var rect: Variant = _read_int_array(object["rect"], path + ".rect", 4, errors)
	if rect == null:
		return
	data["rect"] = rect
	_validate_rect_bounds(rect, canvas_size, path, errors)
	if data["type"] == OBJECT_CATALOG.TYPE_SPIKE_TRAP:
		_validate_spike_trap_playfield_bounds(rect, data["id"], errors)
	elif data["type"] != OBJECT_CATALOG.TYPE_SOLID_RECT:
		_validate_rect_playfield_bounds(rect, data["id"], errors)


static func _read_solid_flags(
	object: Dictionary, data: Dictionary, path: String, errors: Array[String]
) -> void:
	data["one_way"] = _read_boolean(object.get("one_way", false), path + ".one_way", errors)
	var shoot_through: Variant = _read_boolean(
		object.get("shoot_through", false), path + ".shoot_through", errors
	)
	if data["one_way"] and shoot_through:
		errors.append("%s cannot be both one_way and shoot_through." % path)
	if shoot_through:
		data["shoot_through"] = true
	if _read_boolean(object.get("ice", false), path + ".ice", errors):
		if data["one_way"] or shoot_through:
			errors.append("%s cannot combine ice with one_way or shoot_through." % path)
		data["ice"] = true


static func _read_point(
	object: Dictionary, data: Dictionary, path: String, canvas_size: Vector2i, errors: Array[String]
) -> void:
	var keys := POINT_KEYS.duplicate()
	if OBJECT_CATALOG.is_in_category(data["type"], OBJECT_CATALOG.Category.SUPPORT):
		keys.append_array(SUPPORT_KEYS)
	match data["type"]:
		OBJECT_CATALOG.TYPE_PATROL_ENEMY, OBJECT_CATALOG.TYPE_SHOVE_ENEMY:
			_read_patrol_settings(object, data, keys, path, errors)
		OBJECT_CATALOG.TYPE_VERTICAL_PLATFORM, OBJECT_CATALOG.TYPE_PISTON:
			keys.append_array(["travel_direction", "travel_distance"])
			_read_lift_travel(object, data, path, errors)
		OBJECT_CATALOG.TYPE_CATAPULT_PLATFORM:
			keys.append("landing_y")
			if object.has("landing_y"):
				data["landing_y"] = _read_integer(
					object["landing_y"], path + ".landing_y", errors, 0, CANVAS_HEIGHT
				)
		OBJECT_CATALOG.TYPE_HINGE:
			keys.append_array(["target_id", "target_ids"])
			data.merge(_read_link_fields(object, path, errors))
		_ when data["type"] in OBJECT_CATALOG.PICKUP_TYPES:
			keys.append("duration_seconds")
			_read_pickup_duration(object, data, path, errors)
	var fields := OBJECT_CATALOG.behavior(data).keys()
	if not fields.is_empty():
		keys.append_array(fields)
		keys.append("behavior_preset")
		_read_behavior(object, data, fields, path, errors)
	_reject_unknown_keys(object, keys, path, errors)
	_read_point_geometry(object, data, path, canvas_size, errors)


static func _read_pickup_duration(
	object: Dictionary, data: Dictionary, path: String, errors: Array[String]
) -> void:
	if object.has("duration_seconds"):
		data["duration_seconds"] = _read_finite_number(
			object["duration_seconds"], path + ".duration_seconds", errors, 0.001, 3600.0
		)


static func _read_patrol_settings(
	object: Dictionary, data: Dictionary, keys: Array, path: String, errors: Array[String]
) -> void:
	keys.append("direction")
	data["direction"] = _read_direction(
		object.get("direction", DEFAULT_PATROL_DIRECTION), path + ".direction", errors
	)
	if data["type"] == OBJECT_CATALOG.TYPE_PATROL_ENEMY:
		keys.append_array(["speed", "variant"])
		var kind: Variant = object.get("variant", "normal")
		if kind is String and kind == "crush_only":
			kind = "normal"
		if not kind is String or kind not in OBJECT_CATALOG.PATROL_VARIANTS:
			errors.append("%s.variant must be a supported patrol variant." % path)
		elif kind != "normal":
			data["variant"] = kind
		var speed: Variant = object.get("speed", DEFAULT_PATROL_SPEED)
		data["speed"] = _read_finite_number(speed, path + ".speed", errors, 0.0, MAX_PATROL_SPEED)


static func _read_lift_travel(
	object: Dictionary, data: Dictionary, path: String, errors: Array[String]
) -> void:
	var direction: Variant = object.get("travel_direction", "down")
	var piston: bool = data["type"] == OBJECT_CATALOG.TYPE_PISTON
	if direction not in OBJECT_CATALOG.LIFT_DIRECTIONS or (direction == "up" and not piston):
		var choices := "up, down, left or right" if piston else "down, left or right"
		errors.append("%s.travel_direction must be %s." % [path, choices])
	elif direction != "down":
		data["travel_direction"] = direction
	if object.has("travel_distance"):
		var distance: Variant = _read_integer(
			object["travel_distance"], path + ".travel_distance", errors, 1, CANVAS_WIDTH
		)
		if distance != null and distance != OBJECT_CATALOG.LIFT_TRAVEL:
			data["travel_distance"] = distance


static func _read_point_geometry(
	object: Dictionary, data: Dictionary, path: String, canvas_size: Vector2i, errors: Array[String]
) -> void:
	if object.has("size"):
		var dimensions: Variant = _read_int_array(object["size"], path + ".size", 2, errors)
		if dimensions == null:
			return
		if dimensions[0] <= 0 or dimensions[1] <= 0:
			errors.append("%s.size width and height must be greater than zero." % path)
			return
		data["size"] = dimensions
	if not _require_key(object, "position", path, errors):
		return
	var point: Variant = _read_int_array(object["position"], path + ".position", 2, errors)
	if point == null:
		return
	data["position"] = point
	_validate_point_bounds(point, canvas_size, path + ".position", errors)
	_validate_point_playfield(data, errors)


static func _validate_point_playfield(data: Dictionary, errors: Array[String]) -> void:
	match data["type"]:
		OBJECT_CATALOG.TYPE_CATAPULT_PLATFORM:
			var bounds := OBJECT_CATALOG.object_rect(data).grow_side(
				SIDE_TOP, OBJECT_CATALOG.CATAPULT_CLEARANCE
			)
			if not PLAYFIELD.encloses(bounds):
				errors.append(
					"Object '%s' bounds must fit inside the runtime playfield." % data["id"]
				)
		OBJECT_CATALOG.TYPE_VERTICAL_PLATFORM, OBJECT_CATALOG.TYPE_PISTON:
			if not PLAYFIELD.encloses(_lift_clearance(data, 0.0)):
				errors.append(
					"Object '%s' travel must fit inside the runtime playfield." % data["id"]
				)
		var kind when kind == OBJECT_CATALOG.TYPE_HINGE or kind in OBJECT_CATALOG.PICKUP_TYPES:
			_validate_radial_playfield_bounds(
				data["position"], OBJECT_CATALOG.point_clearance(data), data["id"], errors
			)


static func _read_direction(raw: Variant, path: String, errors: Array[String]) -> Variant:
	var direction: Variant = _read_integer(raw, path, errors)
	if direction != null and direction != -1 and direction != 1:
		errors.append("%s must be -1 or 1." % path)
	return direction


static func _read_behavior(
	object: Dictionary, data: Dictionary, fields: Array, path: String, errors: Array[String]
) -> void:
	if object.has("behavior_preset"):
		match object["behavior_preset"]:
			"exam":
				_restore_legacy_values(data)
			"standard":
				pass
			_:
				errors.append("%s.behavior_preset is invalid." % path)
	for key: String in fields:
		if object.has(key):
			data[key] = _read_setting(key, object[key], path + "." + key, errors)


static func _restore_legacy_values(data: Dictionary) -> void:
	match data["type"]:
		OBJECT_CATALOG.TYPE_SHOVE_ENEMY:
			data.merge({"patrol_speed": 0.0, "detection_range": 90.0, "telegraph_time": 1.4})
		OBJECT_CATALOG.TYPE_SHOOTER_ENEMY:
			data.merge({"aim_time": 1.0, "aim_lock_time": 0.26, "cooldown_time": 1.5})
		OBJECT_CATALOG.TYPE_CATAPULT_PLATFORM:
			data["launch_impulse"] = [180.0, -80.0]


static func _read_setting(
	key: String, raw: Variant, path: String, errors: Array[String]
) -> Variant:
	match key:
		"launch_direction":
			return _read_direction(raw, path, errors)
		"clearance_attempts":
			return _read_integer(raw, path, errors, 0, 100)
		"launch_impulse", "clearance_impulse":
			if typeof(raw) != TYPE_ARRAY or raw.size() != 2:
				errors.append("%s must contain two numbers." % path)
				return null
			return [
				_read_finite_number(raw[0], path + "[0]", errors, 0.0, 10000.0),
				_read_finite_number(raw[1], path + "[1]", errors, -10000.0, 10000.0),
			]
	var minimum := -10000.0 if key == "shove_vertical_impulse" else 0.0
	var maximum := 10000.0
	if key == "swing_angle_degrees":
		maximum = 180.0
	elif key == "patrol_speed":
		maximum = MAX_PATROL_SPEED
	elif key.ends_with("_time"):
		minimum = 0.001
		maximum = 60.0
	return _read_finite_number(raw, path, errors, minimum, maximum)


static func _validate_pressure_plate(
	object: Dictionary,
	path: String,
	object_id: String,
	canvas_size: Vector2i,
	errors: Array[String]
) -> Dictionary:
	var error_count_before: int = errors.size()
	_reject_unknown_keys(object, PRESSURE_PLATE_KEYS, path, errors)
	var rect: Variant = _read_pressure_plate_rect(object, path, canvas_size, errors)
	var links := _read_link_fields(object, path, errors)
	var active: Variant = _read_active_while_pressed(object, path, errors)
	if errors.size() != error_count_before:
		return {"ok": false, "data": {}}
	var plate := {
		"id": object_id,
		"type": OBJECT_CATALOG.TYPE_PRESSURE_PLATE,
		"rect": rect,
		"active_while_pressed": active,
	}
	return {"ok": true, "data": plate.merged(links)}


static func _read_pressure_plate_rect(
	object: Dictionary, path: String, canvas_size: Vector2i, errors: Array[String]
) -> Variant:
	if not _require_key(object, "rect", path, errors):
		return null
	var rect: Variant = _read_int_array(object["rect"], "%s.rect" % path, 4, errors)
	if rect == null:
		return null
	_validate_rect_bounds(rect, canvas_size, path, errors)
	_validate_rect_playfield_bounds(rect, str(object.get("id", "")), errors)
	return rect


static func _read_link_fields(
	object: Dictionary, path: String, errors: Array[String]
) -> Dictionary:
	if object.has("target_id") == object.has("target_ids"):
		errors.append("%s must have exactly one of target_id or target_ids." % path)
		return {}
	if object.has("target_id"):
		var id := _read_stable_id(
			object["target_id"], "%s.target_id" % path, MAX_OBJECT_ID_LENGTH, errors
		)
		return {"target_id": id}
	var values: Variant = object["target_ids"]
	if not values is Array or values.is_empty() or values.size() > MAX_OBJECTS:
		errors.append("%s.target_ids must contain 1 to %d object IDs." % [path, MAX_OBJECTS])
		return {}
	var ids: Array[String] = []
	for index in values.size():
		var item_path := "%s.target_ids[%d]" % [path, index]
		var id := _read_stable_id(values[index], item_path, MAX_OBJECT_ID_LENGTH, errors)
		if id in ids:
			errors.append("%s repeats target '%s'." % [item_path, id])
		ids.append(id)
	return OBJECT_CATALOG.link_fields(ids)


static func _read_active_while_pressed(
	object: Dictionary,
	path: String,
	errors: Array[String]
) -> Variant:
	if not _require_key(object, "active_while_pressed", path, errors):
		return null
	return _read_boolean(
		object["active_while_pressed"],
		"%s.active_while_pressed" % path,
		errors
	)


static func _validate_rect_bounds(
	rect: Array,
	canvas_size: Vector2i,
	path: String,
	errors: Array[String]
) -> void:
	var x: int = rect[0]
	var y: int = rect[1]
	var width: int = rect[2]
	var height: int = rect[3]

	if width <= 0 or height <= 0:
		errors.append("%s.rect width and height must be greater than zero." % path)
		return

	if canvas_size == Vector2i.ZERO:
		return

	if (
		x < 0
		or y < 0
		or x > canvas_size.x
		or y > canvas_size.y
		or width > canvas_size.x
		or height > canvas_size.y
		or x + width > canvas_size.x
		or y + height > canvas_size.y
	):
		errors.append(
			"%s.rect must fit inside the %dx%d canvas."
			% [path, canvas_size.x, canvas_size.y]
		)


static func _validate_point_bounds(
	point: Array,
	canvas_size: Vector2i,
	path: String,
	errors: Array[String]
) -> void:
	if canvas_size == Vector2i.ZERO:
		return

	var x: int = point[0]
	var y: int = point[1]
	if x < 0 or y < 0 or x >= canvas_size.x or y >= canvas_size.y:
		errors.append(
			"%s must be inside the %dx%d canvas."
			% [path, canvas_size.x, canvas_size.y]
		)


static func _validate_radial_playfield_bounds(
	point: Array, radius: Vector2, object_id: String, errors: Array[String]
) -> void:
	var x: int = point[0]
	var y: int = point[1]
	if (
		x - radius.x < PLAYFIELD_LEFT
		or y - radius.y < PLAYFIELD_TOP
		or x + radius.x > PLAYFIELD_RIGHT
		or y + radius.y > PLAYFIELD_BOTTOM
	):
		errors.append(
			("Object '%s' collision bounds must fit inside " + "the runtime playfield.") % object_id
		)


static func _validate_rect_playfield_bounds(
	rect: Array,
	object_id: String,
	errors: Array[String]
) -> void:
	var x: int = rect[0]
	var y: int = rect[1]
	var width: int = rect[2]
	var height: int = rect[3]
	if (
		x < PLAYFIELD_LEFT
		or y < PLAYFIELD_TOP
		or x + width > PLAYFIELD_RIGHT
		or y + height > PLAYFIELD_BOTTOM
	):
		errors.append(
			(
				"Object '%s' bounds must fit inside "
				+ "the runtime playfield."
			)
			% object_id
		)


static func _validate_spike_trap_playfield_bounds(
	rect: Array,
	object_id: String,
	errors: Array[String]
) -> void:
	var x: int = rect[0]
	var y: int = rect[1]
	var width: int = rect[2]
	var height: int = rect[3]
	if (
		x < PLAYFIELD_LEFT
		or y < PLAYFIELD_TOP
		or x + width > PLAYFIELD_RIGHT
		or y + height > PLAYFIELD_BOTTOM
	):
		errors.append(
			(
				"Object '%s' collision bounds must fit inside "
				+ "the runtime playfield."
			)
			% object_id
		)


static func _collect_vertical_platform_warnings(
	objects: Array[Dictionary], warnings: Array[String]
) -> void:
	var headroom := OBJECT_CATALOG.passenger_height(objects) + 1.0
	for lift_index in objects.size():
		var lift: Dictionary = objects[lift_index]
		if not OBJECT_CATALOG.is_lift(lift["type"]):
			continue
		var label := "Piston" if lift["type"] == OBJECT_CATALOG.TYPE_PISTON else "Lift"
		var deck := OBJECT_CATALOG.object_rect(lift)
		var clearance := _lift_clearance(lift, headroom)
		if clearance.position.y < PLAYFIELD_TOP:
			var warning := "%s '%s' has insufficient passenger clearance below the ceiling."
			warnings.append(warning % [label, lift["id"]])
		for other_index in objects.size():
			var other: Dictionary = objects[other_index]
			if OBJECT_CATALOG.is_lift(other["type"]) and other_index <= lift_index:
				continue
			var other_rect := _mechanism_collision_rect(other)
			if OBJECT_CATALOG.is_lift(other["type"]):
				other_rect = _lift_clearance(other, headroom)
			if not other_rect.has_area() or not clearance.intersects(other_rect):
				continue
			var spikes: bool = other["type"] == OBJECT_CATALOG.TYPE_SPIKE_TRAP
			if spikes and OBJECT_CATALOG.spikes_on_surface(other_rect, deck):
				continue
			var message := label + " '%s' clearance corridor overlaps %s '%s'."
			message += " Passengers may hit the spikes." if spikes else " Passengers may get stuck."
			warnings.append(message % [lift["id"], other["type"], other["id"]])


static func _validate_spike_trap_placements(
	objects: Array[Dictionary], errors: Array[String]
) -> void:
	for spike_index in objects.size():
		var spike: Dictionary = objects[spike_index]
		if spike["type"] != OBJECT_CATALOG.TYPE_SPIKE_TRAP:
			continue
		var spike_rect := OBJECT_CATALOG.object_rect(spike)
		for other_index in objects.size():
			var other: Dictionary = objects[other_index]
			if other["type"] == OBJECT_CATALOG.TYPE_SPIKE_TRAP and other_index <= spike_index:
				continue
			var bounds := _mechanism_collision_rect(other)
			if OBJECT_CATALOG.is_lift(other["type"]):
				if OBJECT_CATALOG.spikes_on_surface(spike_rect, bounds):
					continue
				bounds = bounds.grow_side(SIDE_TOP, 1.0)
			if spike_rect.intersects(bounds):
				errors.append(
					"Spike trap '%s' overlaps %s '%s'." % [spike["id"], other["type"], other["id"]]
				)


static func _validate_links(
	objects: Array[Dictionary], declared_object_ids: Dictionary, errors: Array[String]
) -> void:
	var objects_by_id := {}
	for object: Dictionary in objects:
		objects_by_id[object["id"]] = object

	var claims := {}
	for object: Dictionary in objects:
		if not _is_link_controller(object):
			continue
		for target_id in OBJECT_CATALOG.link_target_ids(object):
			_validate_controller_target(
				object, target_id, objects_by_id, declared_object_ids, errors
			)
			if not claims.has(target_id):
				claims[target_id] = [] as Array[Dictionary]
			claims[target_id].append(object)
	for target_id: String in claims:
		_validate_target_claims(target_id, claims[target_id], errors)


static func _is_link_controller(object: Dictionary) -> bool:
	return object["type"] in [
		OBJECT_CATALOG.TYPE_HINGE,
		OBJECT_CATALOG.TYPE_PRESSURE_PLATE,
	]


static func _validate_controller_target(
	object: Dictionary,
	target_id: String,
	objects_by_id: Dictionary,
	declared_object_ids: Dictionary,
	errors: Array[String]
) -> void:
	var label := _controller_label(object)
	var object_id: String = object["id"]
	if _invalid_target_reference(
		label, object_id, target_id, objects_by_id, declared_object_ids, errors
	):
		return
	var target: Dictionary = objects_by_id[target_id]
	var category := OBJECT_CATALOG.Category.HINGE_TARGET
	if object["type"] == OBJECT_CATALOG.TYPE_PRESSURE_PLATE:
		category = OBJECT_CATALOG.Category.PRESSURE_TARGET
	if OBJECT_CATALOG.is_in_category(target["type"], category):
		if object["type"] == OBJECT_CATALOG.TYPE_PRESSURE_PLATE:
			_validate_pressure_target_state(object, target, errors)
		return
	var requirement := "a supported mechanism"
	if object["type"] == OBJECT_CATALOG.TYPE_PRESSURE_PLATE:
		requirement = "a toggle platform, wall or lift"
	errors.append(
		(
			"%s '%s' target '%s' must be %s; got '%s'."
			% [label, object_id, target_id, requirement, target["type"]]
		)
	)


static func _invalid_target_reference(
	label: String,
	object_id: String,
	target_id: String,
	objects_by_id: Dictionary,
	declared_object_ids: Dictionary,
	errors: Array[String]
) -> bool:
	if target_id == object_id:
		errors.append("%s '%s' must not target itself." % [label, object_id])
		return true
	if objects_by_id.has(target_id):
		return false
	if not declared_object_ids.has(target_id):
		errors.append(
			"%s '%s' targets missing object '%s'."
			% [label, object_id, target_id]
		)
	return true


static func _controller_label(object: Dictionary) -> String:
	if object["type"] == OBJECT_CATALOG.TYPE_PRESSURE_PLATE:
		return "Pressure plate"
	return "Hinge"


static func _validate_pressure_target_state(
	plate: Dictionary,
	target: Dictionary,
	errors: Array[String]
) -> void:
	if OBJECT_CATALOG.is_lift(target["type"]):
		if not plate["active_while_pressed"]:
			var label := "piston" if target["type"] == OBJECT_CATALOG.TYPE_PISTON else "lift"
			errors.append(
				(
					"Pressure plate '%s' active_while_pressed must be true for a %s."
					% [plate["id"], label]
				)
			)
		return
	var expected := not bool(plate["active_while_pressed"])
	if bool(target["starts_active"]) == expected:
		return
	errors.append(
		(
			"Pressure plate '%s' target '%s' starts_active must be %s "
			+ "for the unpressed state."
		)
		% [plate["id"], target["id"], expected]
	)


static func _validate_target_claims(
	target_id: String,
	claims: Array[Dictionary],
	errors: Array[String]
) -> void:
	var plates: Array[String] = []
	var hinges: Array[String] = []
	for claim: Dictionary in claims:
		if claim["type"] == OBJECT_CATALOG.TYPE_PRESSURE_PLATE:
			plates.append(claim["id"])
		else:
			hinges.append(claim["id"])
	if plates.size() > 1:
		errors.append(
			"Pressure plates '%s' and '%s' both target '%s'."
			% [plates[0], plates[1], target_id]
		)
	if not plates.is_empty() and not hinges.is_empty():
		errors.append(
			"Target '%s' has mixed hinge '%s' and pressure plate '%s' control."
			% [target_id, hinges[0], plates[0]]
		)


static func _initial_obstacles(objects: Array[Dictionary]) -> Array[Dictionary]:
	var obstacles: Array[Dictionary] = []
	for object: Dictionary in objects:
		var kind: String = object["type"]
		if kind == OBJECT_CATALOG.TYPE_SPIKE_TRAP:
			var support := OBJECT_CATALOG.spike_support(OBJECT_CATALOG.object_rect(object), objects)
			if not support.get("starts_active", true):
				continue
			kind = "spike trap"
		elif not _is_support(object):
			continue
		(
			obstacles
			. append(
				{
					"name": "%s '%s'" % [kind, object["id"]],
					"bounds": OBJECT_CATALOG.object_rect(object),
				}
			)
		)
	return obstacles


static func _validate_actor_placements(objects: Array[Dictionary], errors: Array[String]) -> void:
	var obstacles := _initial_obstacles(objects)
	for object: Dictionary in objects:
		if not OBJECT_CATALOG.has_actor_half_extents(object["type"]):
			continue
		var actor_rect := OBJECT_CATALOG.object_rect(object)
		if not PLAYFIELD.encloses(actor_rect):
			errors.append(
				"Object '%s' collision bounds must fit inside the runtime playfield." % object["id"]
			)
		for obstacle: Dictionary in obstacles:
			if actor_rect.intersects(obstacle["bounds"]):
				errors.append(
					"Object '%s' collision bounds overlap %s." % [object["id"], obstacle["name"]]
				)


static func _collect_warnings(
	objects: Array[Dictionary]
) -> Array[String]:
	var warnings: Array[String] = []
	_collect_vertical_platform_warnings(objects, warnings)
	var solids: Array[Rect2] = []
	var targeted_platforms := {}
	for object: Dictionary in objects:
		if _is_link_controller(object):
			for target_id in OBJECT_CATALOG.link_target_ids(object):
				targeted_platforms[target_id] = true
			continue
		if _is_support(object):
			solids.append(OBJECT_CATALOG.object_rect(object))

	for object: Dictionary in objects:
		var object_type: String = object["type"]
		if not OBJECT_CATALOG.has_actor_half_extents(object_type):
			continue

		var values: Array = object["position"]
		var origin := Vector2(float(values[0]), float(values[1]))
		var half_extents := OBJECT_CATALOG.object_size(object) * 0.5
		var actor_left := origin.x - half_extents.x
		var actor_right := origin.x + half_extents.x
		var actor_bottom := origin.y + half_extents.y
		var has_nearby_support := false
		var shove_runway := 0.0
		for solid: Rect2 in solids:
			if (
				solid.position.y >= actor_bottom
				and solid.position.y
				<= actor_bottom + MAX_SUPPORT_WARNING_GAP
				and solid.position.x < actor_right
				and solid.end.x > actor_left
			):
				has_nearby_support = true
				if object_type == OBJECT_CATALOG.TYPE_SHOVE_ENEMY:
					var direction := float(object["direction"])
					var available := (
						solid.end.x - actor_right
						if direction > 0.0
						else actor_left - solid.position.x
					)
					shove_runway = maxf(shove_runway, available)

		if not has_nearby_support:
			warnings.append(
				"Object '%s' has no solid support near its spawn."
				% object["id"]
			)
		elif (
			object_type == OBJECT_CATALOG.TYPE_SHOVE_ENEMY
			and shove_runway < MIN_SHOVE_RUNWAY
		):
			warnings.append(
				(
					"Shove enemy '%s' has less than %d px of floor "
					+ "in its initial direction."
				)
				% [object["id"], int(MIN_SHOVE_RUNWAY)]
			)

		if (
			object_type == OBJECT_CATALOG.TYPE_PATROL_ENEMY
			and is_zero_approx(float(object["speed"]))
		):
			warnings.append(
				"Patrol '%s' has zero speed." % object["id"]
			)

	for object: Dictionary in objects:
		if (
			OBJECT_CATALOG.is_in_category(object["type"], OBJECT_CATALOG.Category.HINGE_TARGET)
			and not targeted_platforms.has(object["id"])
		):
			var label := "Piston" if object["type"] == OBJECT_CATALOG.TYPE_PISTON else "Lift"
			if object["type"] == OBJECT_CATALOG.TYPE_TOGGLE_PLATFORM:
				label = "Toggle platform"
			elif object["type"] == OBJECT_CATALOG.TYPE_TOGGLE_WALL:
				label = "Toggle wall"
			elif object["type"] == OBJECT_CATALOG.TYPE_CATAPULT_PLATFORM:
				label = "Catapult platform"
			warnings.append(
				"%s '%s' has no controlling hinge."
				% [label, object["id"]]
			)

	return warnings


static func _lift_clearance(object: Dictionary, height: float) -> Rect2:
	var corridor := OBJECT_CATALOG.lift_corridor(OBJECT_CATALOG.object_rect(object), object)
	return corridor.grow_side(SIDE_TOP, height)


static func _mechanism_collision_rect(object: Dictionary) -> Rect2:
	if object["type"] in [OBJECT_CATALOG.TYPE_WATER, OBJECT_CATALOG.TYPE_LAVA]:
		return Rect2()
	if (
		object.has("rect")
		or OBJECT_CATALOG.is_in_category(object["type"], OBJECT_CATALOG.Category.SUPPORT)
	):
		return OBJECT_CATALOG.object_rect(object)
	return Rect2()


static func _is_support(object: Dictionary) -> bool:
	return (
		OBJECT_CATALOG.is_in_category(object["type"], OBJECT_CATALOG.Category.SUPPORT)
		and object.get("starts_active", true)
	)


static func _read_boolean(
	raw: Variant,
	path: String,
	errors: Array[String]
) -> Variant:
	if typeof(raw) != TYPE_BOOL:
		errors.append("%s must be a boolean." % path)
		return null
	return bool(raw)


static func _read_int_array(
	raw: Variant,
	path: String,
	expected_size: int,
	errors: Array[String]
) -> Variant:
	if typeof(raw) != TYPE_ARRAY:
		errors.append("%s must be an array of %d integers." % [path, expected_size])
		return null

	var values: Array = raw
	if values.size() != expected_size:
		errors.append(
			"%s must contain exactly %d integers." % [path, expected_size]
		)
		return null

	var normalized: Array[int] = []
	for index in expected_size:
		var value: Variant = _read_integer(
			values[index],
			"%s[%d]" % [path, index],
			errors
		)
		if value == null:
			return null
		normalized.append(value)

	return normalized


static func _read_integer(
	raw: Variant,
	path: String,
	errors: Array[String],
	minimum: Variant = null,
	maximum: Variant = null
) -> Variant:
	var raw_type := typeof(raw)
	if raw_type != TYPE_INT and raw_type != TYPE_FLOAT:
		errors.append("%s must be an integer." % path)
		return null

	var value: int
	if raw_type == TYPE_INT:
		value = int(raw)
	else:
		var number := float(raw)
		if (
			not is_finite(number)
			or number != floorf(number)
			or absf(number) > MAX_SAFE_FLOAT_INTEGER
		):
			errors.append("%s must be a finite, exactly representable integer." % path)
			return null
		value = int(number)
	if minimum != null and value < int(minimum):
		errors.append("%s must be at least %d." % [path, minimum])
		return null
	if maximum != null and value > int(maximum):
		errors.append("%s must be at most %d." % [path, maximum])
		return null

	return value


static func _read_finite_number(
	raw: Variant,
	path: String,
	errors: Array[String],
	minimum: float,
	maximum: float
) -> Variant:
	var raw_type := typeof(raw)
	if raw_type != TYPE_INT and raw_type != TYPE_FLOAT:
		errors.append("%s must be a number." % path)
		return null

	var value := float(raw)
	if not is_finite(value):
		errors.append("%s must be finite." % path)
		return null
	if value < minimum or value > maximum:
		errors.append(
			"%s must be between %s and %s."
			% [path, minimum, maximum]
		)
		return null

	return value


static func _read_stable_id(
	raw: Variant,
	path: String,
	maximum_length: int,
	errors: Array[String]
) -> String:
	if typeof(raw) != TYPE_STRING:
		errors.append("%s must be a string." % path)
		return ""

	var value := String(raw)
	if value.is_empty() or value.length() > maximum_length:
		errors.append(
			"%s must contain 1 to %d characters." % [path, maximum_length]
		)
		return ""
	if not _is_stable_id(value):
		errors.append(
			"%s must match [a-z][a-z0-9_]*." % path
		)
		return ""

	return value


static func _read_text(
	raw: Variant,
	path: String,
	minimum_length: int,
	maximum_length: int,
	errors: Array[String]
) -> Variant:
	if typeof(raw) != TYPE_STRING:
		errors.append("%s must be a string." % path)
		return null

	var value := String(raw).strip_edges()
	if value.length() < minimum_length or value.length() > maximum_length:
		errors.append(
			"%s must contain %d to %d characters after trimming."
			% [path, minimum_length, maximum_length]
		)
		return null

	return value


static func _is_stable_id(value: String) -> bool:
	var first := value.unicode_at(0)
	if not _is_ascii_lower(first):
		return false

	for index in range(1, value.length()):
		var character := value.unicode_at(index)
		if (
			not _is_ascii_lower(character)
			and not _is_ascii_digit(character)
			and character != 95
		):
			return false

	return true


static func _is_windows_reserved_file_name(value: String) -> bool:
	if value in ["con", "prn", "aux", "nul"]:
		return true
	if value.length() != 4:
		return false

	var prefix := value.left(3)
	var digit := value.unicode_at(3)
	return (
		(prefix == "com" or prefix == "lpt")
		and digit >= 49
		and digit <= 57
	)


static func _is_ascii_lower(character: int) -> bool:
	return character >= 97 and character <= 122


static func _is_ascii_digit(character: int) -> bool:
	return character >= 48 and character <= 57


static func _require_key(
	value: Dictionary,
	key: String,
	path: String,
	errors: Array[String]
) -> bool:
	if value.has(key):
		return true

	errors.append("%s is missing required key '%s'." % [path, key])
	return false


static func _reject_unknown_keys(
	value: Dictionary,
	allowed_keys: Array,
	path: String,
	errors: Array[String]
) -> void:
	var unknown_keys: Array[String] = []
	for key in value.keys():
		if typeof(key) != TYPE_STRING:
			unknown_keys.append(str(key))
		elif not allowed_keys.has(key):
			unknown_keys.append(String(key))

	unknown_keys.sort()
	for key in unknown_keys:
		errors.append("%s has unknown key '%s'." % [path, key])


static func _failure(errors: Array[String]) -> Dictionary:
	return {
		"ok": false,
		"data": {},
		"errors": errors,
		"warnings": [] as Array[String],
	}
