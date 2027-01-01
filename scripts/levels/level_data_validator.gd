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

const LEVEL_BEHAVIOR_PRESETS := preload(
	"res://scripts/levels/level_behavior_presets.gd"
)
const OBJECT_CATALOG := preload(
	"res://scripts/levels/level_object_catalog.gd"
)

const SCHEMA_VERSION := 1

const DEFAULT_OBJECTIVE := ""
const DEFAULT_CLEAR_MESSAGE := "АРЕНА ПРОЙДЕНА  /  ПЕРЕЗАПУСК..."
const DEFAULT_PATROL_DIRECTION := -1
const DEFAULT_PATROL_SPEED := 85.0
const DEFAULT_BEHAVIOR_PRESET := (
	LEVEL_BEHAVIOR_PRESETS.STANDARD_PRESET
)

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
const TOGGLE_PLATFORM_HEIGHT := 20
const MIN_TOGGLE_PLATFORM_WIDTH := 20
const SPIKE_TRAP_HEIGHT := 20
const MIN_SPIKE_TRAP_WIDTH := 20
const TOGGLE_WALL_WIDTH := 20
const MIN_TOGGLE_WALL_HEIGHT := 20
const PRESSURE_PLATE_HEIGHT := 20
const MIN_PRESSURE_PLATE_WIDTH := 40
const CATAPULT_SIZE := Vector2i(180, 20)
const CATAPULT_MINIMUM_Y := 94
const VERTICAL_PLATFORM_SIZE := OBJECT_CATALOG.VERTICAL_PLATFORM_SIZE
const VERTICAL_PLATFORM_TRAVEL := 136
const HINGE_RADIUS := 18
# ceil(12px glow * 105% pulse + 2px bob).
const DOUBLE_JUMP_PICKUP_ANIMATED_CLEARANCE := 15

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
const SOLID_RECT_KEYS := ["id", "type", "rect", "one_way", "shoot_through"]
const SPIKE_TRAP_KEYS := ["id", "type", "rect"]
const PLAYER_SPAWN_KEYS := ["id", "type", "position"]
const PATROL_ENEMY_KEYS := [
	"id",
	"type",
	"position",
	"direction",
	"speed",
]
const SHOVE_ENEMY_KEYS := [
	"id",
	"type",
	"position",
	"direction",
	"behavior_preset",
]
const SHOOTER_ENEMY_KEYS := [
	"id",
	"type",
	"position",
	"behavior_preset",
]
const CATAPULT_PLATFORM_KEYS := [
	"id",
	"type",
	"position",
	"behavior_preset",
]
const VERTICAL_PLATFORM_KEYS := ["id", "type", "position"]
const DOUBLE_JUMP_PICKUP_KEYS := ["id", "type", "position"]
const TOGGLE_PLATFORM_KEYS := [
	"id",
	"type",
	"rect",
	"starts_active",
]
const TOGGLE_WALL_KEYS := [
	"id",
	"type",
	"rect",
	"starts_active",
]
const PRESSURE_PLATE_KEYS := [
	"id",
	"type",
	"rect",
	"target_id",
	"target_ids",
	"active_while_pressed",
]
const HINGE_KEYS := ["id", "type", "position", "target_id", "target_ids"]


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
	_reject_unknown_keys(canvas, CANVAS_KEYS, "root.canvas", errors)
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

	if errors.size() != error_count_before:
		return {"ok": false, "data": {}}

	return {
		"ok": true,
		"data": {
			"width": width,
			"height": height,
			"grid_size": grid_size,
		},
	}


static func _validate_object(
	raw: Variant,
	index: int,
	canvas_size: Vector2i,
	known_ids: Dictionary,
	errors: Array[String]
) -> Dictionary:
	var path := "root.objects[%d]" % index
	if typeof(raw) != TYPE_DICTIONARY:
		errors.append("%s must be a dictionary." % path)
		return {"ok": false, "data": {}}

	var object: Dictionary = raw
	var error_count_before := errors.size()
	var object_id := ""
	if _require_key(object, "id", path, errors):
		object_id = _read_stable_id(
			object["id"],
			"%s.id" % path,
			MAX_OBJECT_ID_LENGTH,
			errors
		)
		if not object_id.is_empty():
			if known_ids.has(object_id):
				errors.append(
					"%s.id duplicates '%s' from root.objects[%d]."
					% [path, object_id, known_ids[object_id]]
				)
			else:
				known_ids[object_id] = index

	var object_type := ""
	if _require_key(object, "type", path, errors):
		if typeof(object["type"]) != TYPE_STRING:
			errors.append("%s.type must be a string." % path)
		else:
			object_type = String(object["type"])
			if not OBJECT_CATALOG.is_supported_type(object_type):
				errors.append(
					"%s.type '%s' is not supported."
					% [path, object_type]
				)

	match object_type:
		OBJECT_CATALOG.TYPE_SOLID_RECT:
			_reject_unknown_keys(object, SOLID_RECT_KEYS, path, errors)
			var rect: Variant = null
			if _require_key(object, "rect", path, errors):
				rect = _read_int_array(
					object["rect"],
					"%s.rect" % path,
					4,
					errors
				)
				if rect != null:
					_validate_rect_bounds(rect, canvas_size, path, errors)

			var one_way: Variant = _read_boolean(
				object.get("one_way", false), "%s.one_way" % path, errors
			)
			var shoot_through: Variant = _read_boolean(
				object.get("shoot_through", false), "%s.shoot_through" % path, errors
			)
			if one_way and shoot_through:
				errors.append("%s cannot be both one_way and shoot_through." % path)

			if errors.size() != error_count_before:
				return {"ok": false, "data": {}}
			var solid := {"id": object_id, "type": object_type, "rect": rect, "one_way": one_way}
			if shoot_through:
				solid["shoot_through"] = true
			return {"ok": true, "data": solid}

		OBJECT_CATALOG.TYPE_SPIKE_TRAP:
			_reject_unknown_keys(
				object,
				SPIKE_TRAP_KEYS,
				path,
				errors
			)
			var rect: Variant = null
			if _require_key(object, "rect", path, errors):
				rect = _read_int_array(
					object["rect"],
					"%s.rect" % path,
					4,
					errors
				)
				if rect != null:
					_validate_rect_bounds(rect, canvas_size, path, errors)
					_validate_spike_trap_playfield_bounds(
						rect,
						object_id,
						errors
					)
					if rect[2] < MIN_SPIKE_TRAP_WIDTH:
						errors.append(
							"%s.rect width must be at least %d."
							% [path, MIN_SPIKE_TRAP_WIDTH]
						)
					if rect[3] != SPIKE_TRAP_HEIGHT:
						errors.append(
							"%s.rect height must be exactly %d."
							% [path, SPIKE_TRAP_HEIGHT]
						)

			if errors.size() != error_count_before:
				return {"ok": false, "data": {}}
			return {
				"ok": true,
				"data": {
					"id": object_id,
					"type": object_type,
					"rect": rect,
				},
			}

		OBJECT_CATALOG.TYPE_PLAYER_SPAWN:
			_reject_unknown_keys(object, PLAYER_SPAWN_KEYS, path, errors)
			var position: Variant = null
			if _require_key(object, "position", path, errors):
				position = _read_int_array(
					object["position"],
					"%s.position" % path,
					2,
					errors
				)
				if position != null:
					_validate_point_bounds(
						position,
						canvas_size,
						"%s.position" % path,
						errors
					)

			if errors.size() != error_count_before:
				return {"ok": false, "data": {}}
			return {
				"ok": true,
				"data": {
					"id": object_id,
					"type": object_type,
					"position": position,
				},
			}

		OBJECT_CATALOG.TYPE_PATROL_ENEMY:
			_reject_unknown_keys(object, PATROL_ENEMY_KEYS, path, errors)
			var position: Variant = null
			var direction: Variant = DEFAULT_PATROL_DIRECTION
			var speed: Variant = DEFAULT_PATROL_SPEED
			if _require_key(object, "position", path, errors):
				position = _read_int_array(
					object["position"],
					"%s.position" % path,
					2,
					errors
				)
				if position != null:
					_validate_point_bounds(
						position,
						canvas_size,
						"%s.position" % path,
						errors
					)

			if object.has("direction"):
				direction = _read_integer(
					object["direction"],
					"%s.direction" % path,
					errors
				)
				if direction != null and direction != -1 and direction != 1:
					errors.append(
						"%s.direction must be -1 or 1." % path
					)

			if object.has("speed"):
				speed = _read_finite_number(
					object["speed"],
					"%s.speed" % path,
					errors,
					0.0,
					MAX_PATROL_SPEED
				)

			if errors.size() != error_count_before:
				return {"ok": false, "data": {}}
			return {
				"ok": true,
				"data": {
					"id": object_id,
					"type": object_type,
					"position": position,
					"direction": direction,
					"speed": speed,
				},
			}

		OBJECT_CATALOG.TYPE_SHOVE_ENEMY:
			_reject_unknown_keys(object, SHOVE_ENEMY_KEYS, path, errors)
			var position: Variant = null
			var direction: Variant = DEFAULT_PATROL_DIRECTION
			var behavior_preset := _read_behavior_preset(
				object,
				path,
				errors
			)
			if _require_key(object, "position", path, errors):
				position = _read_int_array(
					object["position"],
					"%s.position" % path,
					2,
					errors
				)
				if position != null:
					_validate_point_bounds(
						position,
						canvas_size,
						"%s.position" % path,
						errors
					)

			if object.has("direction"):
				direction = _read_integer(
					object["direction"],
					"%s.direction" % path,
					errors
				)
				if direction != null and direction != -1 and direction != 1:
					errors.append(
						"%s.direction must be -1 or 1." % path
					)

			if errors.size() != error_count_before:
				return {"ok": false, "data": {}}
			return {
				"ok": true,
				"data": {
					"id": object_id,
					"type": object_type,
					"position": position,
					"direction": direction,
					"behavior_preset": behavior_preset,
				},
			}

		OBJECT_CATALOG.TYPE_SHOOTER_ENEMY:
			_reject_unknown_keys(object, SHOOTER_ENEMY_KEYS, path, errors)
			var position: Variant = null
			var behavior_preset := _read_behavior_preset(
				object,
				path,
				errors
			)
			if _require_key(object, "position", path, errors):
				position = _read_int_array(
					object["position"],
					"%s.position" % path,
					2,
					errors
				)
				if position != null:
					_validate_point_bounds(
						position,
						canvas_size,
						"%s.position" % path,
						errors
					)

			if errors.size() != error_count_before:
				return {"ok": false, "data": {}}
			return {
				"ok": true,
				"data": {
					"id": object_id,
					"type": object_type,
					"position": position,
					"behavior_preset": behavior_preset,
				},
			}

		OBJECT_CATALOG.TYPE_CATAPULT_PLATFORM:
			_reject_unknown_keys(
				object,
				CATAPULT_PLATFORM_KEYS,
				path,
				errors
			)
			var position: Variant = null
			var behavior_preset := _read_behavior_preset(
				object,
				path,
				errors
			)
			if _require_key(object, "position", path, errors):
				position = _read_int_array(
					object["position"],
					"%s.position" % path,
					2,
					errors
				)
				if position != null:
					_validate_point_bounds(
						position,
						canvas_size,
						"%s.position" % path,
						errors
					)
					_validate_catapult_playfield_bounds(
						position,
						object_id,
						errors
					)

			if errors.size() != error_count_before:
				return {"ok": false, "data": {}}
			return {
				"ok": true,
				"data": {
					"id": object_id,
					"type": object_type,
					"position": position,
					"behavior_preset": behavior_preset,
				},
			}

		OBJECT_CATALOG.TYPE_VERTICAL_PLATFORM:
			_reject_unknown_keys(
				object,
				VERTICAL_PLATFORM_KEYS,
				path,
				errors
			)
			var position: Variant = null
			if _require_key(object, "position", path, errors):
				position = _read_int_array(
					object["position"],
					"%s.position" % path,
					2,
					errors
				)
				if position != null:
					_validate_point_bounds(
						position,
						canvas_size,
						"%s.position" % path,
						errors
					)
					_validate_vertical_platform_playfield_bounds(
						position,
						object_id,
						errors
					)

			if errors.size() != error_count_before:
				return {"ok": false, "data": {}}
			return {
				"ok": true,
				"data": {
					"id": object_id,
					"type": object_type,
					"position": position,
				},
			}

		OBJECT_CATALOG.TYPE_DOUBLE_JUMP_PICKUP:
			_reject_unknown_keys(
				object,
				DOUBLE_JUMP_PICKUP_KEYS,
				path,
				errors
			)
			var position: Variant = null
			if _require_key(object, "position", path, errors):
				position = _read_int_array(
					object["position"],
					"%s.position" % path,
					2,
					errors
				)
				if position != null:
					_validate_point_bounds(
						position,
						canvas_size,
						"%s.position" % path,
						errors
					)
					_validate_radial_playfield_bounds(
						position,
						DOUBLE_JUMP_PICKUP_ANIMATED_CLEARANCE,
						object_id,
						errors
					)

			if errors.size() != error_count_before:
				return {"ok": false, "data": {}}
			return {
				"ok": true,
				"data": {
					"id": object_id,
					"type": object_type,
					"position": position,
				},
			}

		OBJECT_CATALOG.TYPE_TOGGLE_PLATFORM:
			_reject_unknown_keys(
				object,
				TOGGLE_PLATFORM_KEYS,
				path,
				errors
			)
			var rect: Variant = null
			var starts_active := true
			if _require_key(object, "rect", path, errors):
				rect = _read_int_array(
					object["rect"],
					"%s.rect" % path,
					4,
					errors
				)
				if rect != null:
					_validate_rect_bounds(rect, canvas_size, path, errors)
					_validate_toggle_platform_playfield_bounds(
						rect,
						object_id,
						errors
					)
					if rect[2] < MIN_TOGGLE_PLATFORM_WIDTH:
						errors.append(
							"%s.rect width must be at least %d."
							% [path, MIN_TOGGLE_PLATFORM_WIDTH]
						)
					if rect[3] != TOGGLE_PLATFORM_HEIGHT:
						errors.append(
							"%s.rect height must be exactly %d."
							% [path, TOGGLE_PLATFORM_HEIGHT]
						)

			if object.has("starts_active"):
				var active_result: Variant = _read_boolean(
					object["starts_active"],
					"%s.starts_active" % path,
					errors
				)
				if active_result != null:
					starts_active = active_result

			if errors.size() != error_count_before:
				return {"ok": false, "data": {}}
			return {
				"ok": true,
				"data": {
					"id": object_id,
					"type": object_type,
					"rect": rect,
					"starts_active": starts_active,
				},
			}

		OBJECT_CATALOG.TYPE_TOGGLE_WALL:
			_reject_unknown_keys(
				object,
				TOGGLE_WALL_KEYS,
				path,
				errors
			)
			var rect: Variant = null
			var starts_active := true
			if _require_key(object, "rect", path, errors):
				rect = _read_int_array(
					object["rect"],
					"%s.rect" % path,
					4,
					errors
				)
				if rect != null:
					_validate_rect_bounds(rect, canvas_size, path, errors)
					_validate_toggle_platform_playfield_bounds(
						rect,
						object_id,
						errors
					)
					if rect[2] != TOGGLE_WALL_WIDTH:
						errors.append(
							"%s.rect width must be exactly %d."
							% [path, TOGGLE_WALL_WIDTH]
						)
					if rect[3] < MIN_TOGGLE_WALL_HEIGHT:
						errors.append(
							"%s.rect height must be at least %d."
							% [path, MIN_TOGGLE_WALL_HEIGHT]
						)

			if object.has("starts_active"):
				var active_result: Variant = _read_boolean(
					object["starts_active"],
					"%s.starts_active" % path,
					errors
				)
				if active_result != null:
					starts_active = active_result

			if errors.size() != error_count_before:
				return {"ok": false, "data": {}}
			return {
				"ok": true,
				"data": {
					"id": object_id,
					"type": object_type,
					"rect": rect,
					"starts_active": starts_active,
				},
			}

		OBJECT_CATALOG.TYPE_PRESSURE_PLATE:
			return _validate_pressure_plate(
				object,
				path,
				object_id,
				canvas_size,
				errors
			)

		OBJECT_CATALOG.TYPE_HINGE:
			_reject_unknown_keys(object, HINGE_KEYS, path, errors)
			var position: Variant = null
			if _require_key(object, "position", path, errors):
				position = _read_int_array(
					object["position"],
					"%s.position" % path,
					2,
					errors
				)
				if position != null:
					_validate_point_bounds(
						position,
						canvas_size,
						"%s.position" % path,
						errors
					)
					_validate_radial_playfield_bounds(
						position,
						HINGE_RADIUS,
						object_id,
						errors
					)

			var links := _read_link_fields(object, path, errors)
			if errors.size() != error_count_before:
				return {"ok": false, "data": {}}
			var hinge := {"id": object_id, "type": object_type, "position": position}
			return {"ok": true, "data": hinge.merged(links)}

	return {"ok": false, "data": {}}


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
	object: Dictionary,
	path: String,
	canvas_size: Vector2i,
	errors: Array[String]
) -> Variant:
	if not _require_key(object, "rect", path, errors):
		return null
	var rect: Variant = _read_int_array(
		object["rect"], "%s.rect" % path, 4, errors
	)
	if rect == null:
		return null
	_validate_rect_bounds(rect, canvas_size, path, errors)
	_validate_toggle_platform_playfield_bounds(rect, str(object.get("id", "")), errors)
	if rect[2] < MIN_PRESSURE_PLATE_WIDTH:
		errors.append(
			"%s.rect width must be at least %d."
			% [path, MIN_PRESSURE_PLATE_WIDTH]
		)
	if rect[3] != PRESSURE_PLATE_HEIGHT:
		errors.append(
			"%s.rect height must be exactly %d."
			% [path, PRESSURE_PLATE_HEIGHT]
		)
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
	point: Array,
	radius: int,
	object_id: String,
	errors: Array[String]
) -> void:
	var x: int = point[0]
	var y: int = point[1]
	if (
		x - radius < PLAYFIELD_LEFT
		or y - radius < PLAYFIELD_TOP
		or x + radius > PLAYFIELD_RIGHT
		or y + radius > PLAYFIELD_BOTTOM
	):
		errors.append(
			(
				"Object '%s' collision bounds must fit inside "
				+ "the runtime playfield."
			)
			% object_id
		)


static func _validate_toggle_platform_playfield_bounds(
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


static func _validate_catapult_playfield_bounds(
	point: Array,
	object_id: String,
	errors: Array[String]
) -> void:
	var x: int = point[0]
	var y: int = point[1]
	var half_height := CATAPULT_SIZE.y / 2
	if (
		x < PLAYFIELD_LEFT
		or y < CATAPULT_MINIMUM_Y
		or x + CATAPULT_SIZE.x > PLAYFIELD_RIGHT
		or y + half_height > PLAYFIELD_BOTTOM
	):
		errors.append(
			(
				"Object '%s' bounds must fit inside "
				+ "the runtime playfield."
			)
			% object_id
		)


static func _validate_vertical_platform_playfield_bounds(
	point: Array,
	object_id: String,
	errors: Array[String]
) -> void:
	var corridor := _vertical_platform_corridor_rect(point)
	if (
		corridor.position.x < PLAYFIELD_LEFT
		or corridor.position.y < PLAYFIELD_TOP
		or corridor.end.x > PLAYFIELD_RIGHT
		or corridor.end.y > PLAYFIELD_BOTTOM
	):
		errors.append("Object '%s' travel must fit inside the runtime playfield." % object_id)


static func _clearance_warning_rect(object: Dictionary) -> Rect2:
	var rect := _mechanism_collision_rect(object)
	if object["type"] == OBJECT_CATALOG.TYPE_VERTICAL_PLATFORM:
		return rect.grow_side(SIDE_TOP, 1.0)
	return rect


static func _collect_vertical_platform_warnings(
	objects: Array[Dictionary], warnings: Array[String]
) -> void:
	for lift_index in objects.size():
		var lift: Dictionary = objects[lift_index]
		if lift["type"] != OBJECT_CATALOG.TYPE_VERTICAL_PLATFORM:
			continue
		var clearance := _clearance_warning_rect(lift)
		if clearance.position.y < PLAYFIELD_TOP:
			warnings.append(
				(
					"Vertical platform '%s' has insufficient passenger clearance below the ceiling."
					% lift["id"]
				)
			)
		for other_index in objects.size():
			var other: Dictionary = objects[other_index]
			if other["type"] == OBJECT_CATALOG.TYPE_VERTICAL_PLATFORM and other_index <= lift_index:
				continue
			var other_rect := _clearance_warning_rect(other)
			if other_rect.has_area() and _rects_overlap_strictly(clearance, other_rect):
				var message := "Vertical platform '%s' clearance corridor overlaps %s '%s'."
				message += " Passengers may get stuck."
				warnings.append(message % [lift["id"], other["type"], other["id"]])


static func _validate_spike_trap_placements(
	objects: Array[Dictionary],
	errors: Array[String]
) -> void:
	for spike_index in objects.size():
		var spike: Dictionary = objects[spike_index]
		if spike["type"] != OBJECT_CATALOG.TYPE_SPIKE_TRAP:
			continue
		var values: Array = spike["rect"]
		var spike_rect := Rect2(
			float(values[0]),
			float(values[1]),
			float(values[2]),
			float(values[3])
		)
		for other_index in objects.size():
			if other_index == spike_index:
				continue
			var other: Dictionary = objects[other_index]
			if other["type"] == OBJECT_CATALOG.TYPE_VERTICAL_PLATFORM:
				var point: Array = other["position"]
				if OBJECT_CATALOG.spikes_on_lift(spike_rect, Vector2(point[0], point[1])):
					continue
			var other_rect := Rect2()
			if other["type"] == OBJECT_CATALOG.TYPE_SPIKE_TRAP:
				if other_index < spike_index:
					continue
				var other_values: Array = other["rect"]
				other_rect = Rect2(
					float(other_values[0]),
					float(other_values[1]),
					float(other_values[2]),
					float(other_values[3])
				)
			else:
				other_rect = _mechanism_collision_rect(other)
			if (
				other_rect.size == Vector2.ZERO
				or not _rects_overlap_strictly(spike_rect, other_rect)
			):
				continue
			errors.append(
				(
					"Spike trap '%s' overlaps %s '%s'."
				)
				% [spike["id"], other["type"], other["id"]]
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
	if target["type"] == OBJECT_CATALOG.TYPE_VERTICAL_PLATFORM:
		if not plate["active_while_pressed"]:
			errors.append(
				"Pressure plate '%s' active_while_pressed must be true for a lift." % plate["id"]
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


static func _validate_actor_placements(
	objects: Array[Dictionary],
	errors: Array[String]
) -> void:
	var solids: Array[Dictionary] = []
	var lift_sweeps: Array[Dictionary] = []
	var spike_traps: Array[Dictionary] = []
	for object: Dictionary in objects:
		var support := _support_definition(object)
		if not support.is_empty():
			solids.append(support)
		if object["type"] == OBJECT_CATALOG.TYPE_VERTICAL_PLATFORM:
			lift_sweeps.append(
				{
					"id": object["id"],
					"rect": _vertical_platform_future_sweep_rect(
						object["position"]
					),
				}
			)
		elif object["type"] == OBJECT_CATALOG.TYPE_SPIKE_TRAP:
			spike_traps.append(object)

	for object: Dictionary in objects:
		var object_type: String = object["type"]
		if not OBJECT_CATALOG.has_actor_half_extents(object_type):
			continue

		var position_values: Array = object["position"]
		var origin := Vector2(
			float(position_values[0]),
			float(position_values[1])
		)
		var half_extents := Vector2(
			OBJECT_CATALOG.actor_half_extents(object_type)
		)
		var actor_rect := Rect2(
			origin - half_extents,
			half_extents * 2.0
		)
		if (
			actor_rect.position.x < PLAYFIELD_LEFT
			or actor_rect.position.y < PLAYFIELD_TOP
			or actor_rect.end.x > PLAYFIELD_RIGHT
			or actor_rect.end.y > PLAYFIELD_BOTTOM
		):
			errors.append(
				(
					"Object '%s' collision bounds must fit inside "
					+ "the runtime playfield."
				)
				% object["id"]
			)

		for solid: Dictionary in solids:
			var rect_values: Array = solid["rect"]
			var rect := Rect2(
				float(rect_values[0]),
				float(rect_values[1]),
				float(rect_values[2]),
				float(rect_values[3])
			)
			if _rects_overlap_strictly(actor_rect, rect):
				errors.append(
					(
						"Object '%s' collision bounds overlap "
						+ "%s '%s'."
					)
					% [object["id"], solid["type"], solid["id"]]
				)

		for sweep: Dictionary in lift_sweeps:
			var sweep_rect: Rect2 = sweep["rect"]
			if _rects_overlap_strictly(actor_rect, sweep_rect):
				errors.append(
					(
						"Object '%s' collision bounds overlap "
						+ "vertical platform '%s' future sweep."
					)
					% [object["id"], sweep["id"]]
				)

		for spike: Dictionary in spike_traps:
			var spike_values: Array = spike["rect"]
			var spike_rect := Rect2(
				float(spike_values[0]),
				float(spike_values[1]),
				float(spike_values[2]),
				float(spike_values[3])
			)
			if _rects_overlap_strictly(actor_rect, spike_rect):
				errors.append(
					(
						"Object '%s' collision bounds overlap "
						+ "spike trap '%s'."
					)
					% [object["id"], spike["id"]]
				)


static func _rects_overlap_strictly(first: Rect2, second: Rect2) -> bool:
	return (
		first.position.x < second.end.x
		and first.end.x > second.position.x
		and first.position.y < second.end.y
		and first.end.y > second.position.y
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
		var support := _support_definition(object)
		if support.is_empty():
			continue
		var values: Array = support["rect"]
		solids.append(
			Rect2(
				float(values[0]),
				float(values[1]),
				float(values[2]),
				float(values[3])
			)
		)

	for object: Dictionary in objects:
		var object_type: String = object["type"]
		if not OBJECT_CATALOG.has_actor_half_extents(object_type):
			continue

		var values: Array = object["position"]
		var origin := Vector2(float(values[0]), float(values[1]))
		var half_extents := Vector2(OBJECT_CATALOG.actor_half_extents(object_type))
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
			var label := "Vertical platform"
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


static func _vertical_platform_corridor_rect(point: Array) -> Rect2:
	return Rect2(
		Vector2(
			float(point[0]) - VERTICAL_PLATFORM_SIZE.x * 0.5,
			float(point[1]) - VERTICAL_PLATFORM_SIZE.y * 0.5
		),
		Vector2(
			VERTICAL_PLATFORM_SIZE.x,
			VERTICAL_PLATFORM_SIZE.y + VERTICAL_PLATFORM_TRAVEL
		)
	)


static func _vertical_platform_future_sweep_rect(point: Array) -> Rect2:
	return Rect2(
		Vector2(
			float(point[0]) - VERTICAL_PLATFORM_SIZE.x * 0.5,
			float(point[1]) + VERTICAL_PLATFORM_SIZE.y * 0.5
		),
		Vector2(
			VERTICAL_PLATFORM_SIZE.x,
			VERTICAL_PLATFORM_TRAVEL
		)
	)


static func _vertical_platform_passenger_clearance_rect(
	point: Array
) -> Rect2:
	var player_height := (
		int(OBJECT_CATALOG.actor_half_extents(OBJECT_CATALOG.TYPE_PLAYER_SPAWN).y) * 2
	)
	return Rect2(
		Vector2(
			float(point[0]) - VERTICAL_PLATFORM_SIZE.x * 0.5,
			(
				float(point[1])
				- VERTICAL_PLATFORM_SIZE.y * 0.5
				- player_height
			)
		),
		Vector2(
			VERTICAL_PLATFORM_SIZE.x,
			(
				VERTICAL_PLATFORM_SIZE.y
				+ VERTICAL_PLATFORM_TRAVEL
				+ player_height
			)
		)
	)


static func _mechanism_collision_rect(object: Dictionary) -> Rect2:
	var object_type: String = object["type"]
	if (
		object_type == OBJECT_CATALOG.TYPE_SOLID_RECT
		or object_type == OBJECT_CATALOG.TYPE_TOGGLE_PLATFORM
		or object_type == OBJECT_CATALOG.TYPE_TOGGLE_WALL
		or object_type == OBJECT_CATALOG.TYPE_PRESSURE_PLATE
	):
		var values: Array = object["rect"]
		return Rect2(
			float(values[0]),
			float(values[1]),
			float(values[2]),
			float(values[3])
		)
	if object_type == OBJECT_CATALOG.TYPE_CATAPULT_PLATFORM:
		var support := _support_definition(object)
		var values: Array = support["rect"]
		return Rect2(
			float(values[0]),
			float(values[1]),
			float(values[2]),
			float(values[3])
		)
	if object_type == OBJECT_CATALOG.TYPE_VERTICAL_PLATFORM:
		return _vertical_platform_passenger_clearance_rect(
			object["position"]
		)
	return Rect2()


static func _support_definition(object: Dictionary) -> Dictionary:
	var object_type: String = object["type"]
	if object_type == OBJECT_CATALOG.TYPE_SOLID_RECT:
		return object
	if (
		(
			object_type == OBJECT_CATALOG.TYPE_TOGGLE_PLATFORM
			or object_type == OBJECT_CATALOG.TYPE_TOGGLE_WALL
		)
		and bool(object["starts_active"])
	):
		return object
	if object_type == OBJECT_CATALOG.TYPE_CATAPULT_PLATFORM:
		var position: Array = object["position"]
		return {
			"id": object["id"],
			"type": object_type,
			"rect": [
				position[0],
				position[1] - CATAPULT_SIZE.y / 2,
				CATAPULT_SIZE.x,
				CATAPULT_SIZE.y,
			],
		}
	if object_type == OBJECT_CATALOG.TYPE_VERTICAL_PLATFORM:
		var position: Array = object["position"]
		return {
			"id": object["id"],
			"type": object_type,
			"rect": [
				position[0] - VERTICAL_PLATFORM_SIZE.x / 2,
				position[1] - VERTICAL_PLATFORM_SIZE.y / 2,
				VERTICAL_PLATFORM_SIZE.x,
				VERTICAL_PLATFORM_SIZE.y,
			],
		}
	return {}


static func _read_behavior_preset(
	object: Dictionary,
	path: String,
	errors: Array[String]
) -> String:
	if not object.has("behavior_preset"):
		return DEFAULT_BEHAVIOR_PRESET

	var raw: Variant = object["behavior_preset"]
	if typeof(raw) != TYPE_STRING:
		errors.append(
			"%s.behavior_preset must be a string." % path
		)
		return DEFAULT_BEHAVIOR_PRESET

	var preset := String(raw)
	if not LEVEL_BEHAVIOR_PRESETS.is_valid_preset(preset):
		errors.append(
			(
				"%s.behavior_preset must be one of %s; got '%s'."
				% [
					path,
					LEVEL_BEHAVIOR_PRESETS.preset_names(),
					preset,
				]
			)
		)
		return DEFAULT_BEHAVIOR_PRESET

	return preset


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
