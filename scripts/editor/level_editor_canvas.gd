class_name LevelEditorCanvas
extends Control

signal selection_requested(object_id: String)
signal placement_requested(object_type: String, payload: Variant)
signal move_requested(object_id: String, payload: Variant)
signal edit_requested(object_id: String, changes: Dictionary)
signal nudge_requested(direction: Vector2i, fine: bool)
signal link_target_requested(target_id: String)
signal link_cancel_requested

const LEVEL_OBJECT_CATALOG := preload(
	"res://scripts/levels/level_object_catalog.gd"
)

const HANDLES := preload("res://scripts/editor/platform_handles.gd")
const TRAJECTORY := preload("res://scripts/editor/catapult_trajectory.gd")
const HANDLE_RADIUS := 6.0
const LOGICAL_SIZE := Vector2(960.0, 540.0)
const DEFAULT_GRID_SIZE := 20
const DEFAULT_SOLID_SIZE := Vector2i(120, 20)
const DEFAULT_SPIKE_TRAP_SIZE := Vector2i(120, 20)
const DEFAULT_TOGGLE_SIZE := Vector2i(160, 20)
const DEFAULT_TOGGLE_WALL_SIZE := Vector2i(20, 160)
const DEFAULT_PRESSURE_PLATE_SIZE := Vector2i(80, 20)
const SPIKE_TRAP_TOOTH_WIDTH := 20.0
const SPIKE_TRAP_BASE_HEIGHT := 4.0
const PIT_TOP := 496.0
const FIXED_BORDER_SIZE := 32.0
const DRAG_THRESHOLD := 4.0
const TOP_EDGE_HEIGHT := 6.0
const SHOOTER_PROJECTILE_RADIUS := 5.0
const CATAPULT_PREVIEW_GRAVITY := RotatingPlatform.CATAPULT_PREVIEW_GRAVITY
const CATAPULT_PREVIEW_ENEMY_DRAG := RotatingPlatform.CATAPULT_PREVIEW_ENEMY_DRAG
const CATAPULT_PREVIEW_PLAYER_DRAG := Player.KNOCKBACK_DRAG
const CATAPULT_PREVIEW_DURATION := RotatingPlatform.CATAPULT_PREVIEW_DURATION
const VERTICAL_PLATFORM_TRACK_WIDTH := 4.0
const VERTICAL_PLATFORM_PASSENGER_MAX_GAP := 64.0
const VERTICAL_PLATFORM_PASSENGER_ALPHA := 0.42

const TOOL_SELECT := "select"
const TOOL_SOLID_RECT := LEVEL_OBJECT_CATALOG.TYPE_SOLID_RECT
const TOOL_WATER := LEVEL_OBJECT_CATALOG.TYPE_WATER
const TOOL_LAVA := LEVEL_OBJECT_CATALOG.TYPE_LAVA
const TOOL_SPIKE_TRAP := LEVEL_OBJECT_CATALOG.TYPE_SPIKE_TRAP
const TOOL_PLAYER_SPAWN := LEVEL_OBJECT_CATALOG.TYPE_PLAYER_SPAWN
const TOOL_DOUBLE_JUMP_PICKUP := (
	LEVEL_OBJECT_CATALOG.TYPE_DOUBLE_JUMP_PICKUP
)
const TOOL_PATROL_ENEMY := LEVEL_OBJECT_CATALOG.TYPE_PATROL_ENEMY
const TOOL_SHOVE_ENEMY := LEVEL_OBJECT_CATALOG.TYPE_SHOVE_ENEMY
const TOOL_SHOOTER_ENEMY := LEVEL_OBJECT_CATALOG.TYPE_SHOOTER_ENEMY
const TOOL_CATAPULT_PLATFORM := (
	LEVEL_OBJECT_CATALOG.TYPE_CATAPULT_PLATFORM
)
const TOOL_VERTICAL_PLATFORM := (
	LEVEL_OBJECT_CATALOG.TYPE_VERTICAL_PLATFORM
)
const TOOL_PISTON := LEVEL_OBJECT_CATALOG.TYPE_PISTON
const TOOL_TOGGLE_PLATFORM := LEVEL_OBJECT_CATALOG.TYPE_TOGGLE_PLATFORM
const TOOL_TOGGLE_WALL := LEVEL_OBJECT_CATALOG.TYPE_TOGGLE_WALL
const TOOL_HINGE := LEVEL_OBJECT_CATALOG.TYPE_HINGE
const TOOL_PRESSURE_PLATE := LEVEL_OBJECT_CATALOG.TYPE_PRESSURE_PLATE
const DRAW_ORDER := [
	TOOL_WATER,
	TOOL_LAVA,
	TOOL_SOLID_RECT,
	TOOL_TOGGLE_PLATFORM,
	TOOL_TOGGLE_WALL,
	TOOL_PRESSURE_PLATE,
	TOOL_VERTICAL_PLATFORM,
	TOOL_PISTON,
	TOOL_CATAPULT_PLATFORM,
	TOOL_SPIKE_TRAP,
	TOOL_DOUBLE_JUMP_PICKUP,
	TOOL_PLAYER_SPAWN,
	TOOL_PATROL_ENEMY,
	TOOL_SHOVE_ENEMY,
	TOOL_SHOOTER_ENEMY,
	TOOL_HINGE,
]
const HIT_ORDER := [
	TOOL_HINGE,
	TOOL_PRESSURE_PLATE,
	TOOL_DOUBLE_JUMP_PICKUP,
	TOOL_SHOOTER_ENEMY,
	TOOL_SHOVE_ENEMY,
	TOOL_PATROL_ENEMY,
	TOOL_PLAYER_SPAWN,
	TOOL_CATAPULT_PLATFORM,
	TOOL_SPIKE_TRAP,
	TOOL_TOGGLE_PLATFORM,
	TOOL_TOGGLE_WALL,
	TOOL_VERTICAL_PLATFORM,
	TOOL_PISTON,
	TOOL_SOLID_RECT,
	TOOL_LAVA,
	TOOL_WATER,
]
const COLOR_OUTSIDE := Color(0.035, 0.047, 0.082, 1.0)
const COLOR_BACKGROUND := Color(0.055, 0.071, 0.125, 1.0)
const COLOR_BACKDROP := Color(0.075, 0.098, 0.165, 1.0)
const COLOR_PIT := Color(0.02, 0.024, 0.043, 1.0)
const COLOR_GRID := Color(0.392, 0.455, 0.584, 0.13)
const COLOR_GRID_MAJOR := Color(0.392, 0.455, 0.584, 0.25)
const COLOR_FIXED_GEOMETRY := Color(0.157, 0.2, 0.286, 1.0)
const COLOR_SOLID := Color(0.235, 0.302, 0.416, 1.0)
const COLOR_SOLID_EDGE := Color(0.392, 0.455, 0.584, 1.0)
const COLOR_ONE_WAY_SOLID := Color(0.267, 0.365, 0.498, 1.0)
const COLOR_ONE_WAY_EDGE := Color(0.439, 0.827, 0.816, 0.9)
const COLOR_SPIKE_TRAP := Color(0.961, 0.306, 0.267, 1.0)
const COLOR_SPIKE_TRAP_BASE := Color(0.635, 0.18, 0.239, 1.0)
const COLOR_SPIKE_TRAP_ZONE := Color(0.961, 0.306, 0.267, 0.16)
const COLOR_PLAYER := Color(0.251, 0.878, 0.816, 1.0)
const COLOR_PLAYER_FACE := Color(0.071, 0.204, 0.251, 1.0)
const COLOR_PATROL := Color(0.973, 0.58, 0.267, 1.0)
const COLOR_PATROL_FACE := Color(0.302, 0.125, 0.098, 1.0)
const COLOR_SHOVE := Color(0.929, 0.31, 0.337, 1.0)
const COLOR_SHOVE_FACE := Color(0.286, 0.071, 0.118, 1.0)
const COLOR_SHOVE_RANGE := Color(0.929, 0.31, 0.337, 0.1)
const COLOR_SHOVE_RANGE_EDGE := Color(0.929, 0.31, 0.337, 0.52)
const COLOR_SHOOTER := Color(0.718, 0.376, 0.925, 1.0)
const COLOR_SHOOTER_FACE := Color(0.204, 0.075, 0.333, 1.0)
const COLOR_SHOOTER_GUN := Color(1.0, 0.58, 0.267, 1.0)
const COLOR_SHOOTER_LINE := Color(1.0, 0.255, 0.31, 0.72)
const COLOR_SHOOTER_CORRIDOR := Color(1.0, 0.255, 0.31, 0.08)
const COLOR_SHOOTER_OUT_OF_RANGE := Color(0.439, 0.502, 0.616, 0.55)
const COLOR_CATAPULT := Color(0.278, 0.345, 0.459, 1.0)
const COLOR_CATAPULT_EDGE := Color(0.392, 0.455, 0.584, 1.0)
const COLOR_CATAPULT_ACCENT := Color(0.439, 0.827, 0.816, 0.85)
const COLOR_CATAPULT_WARNING := Color(0.925, 0.58, 0.267, 0.65)
const COLOR_CATAPULT_ZONE := Color(0.925, 0.58, 0.267, 0.1)
const COLOR_CATAPULT_TARGET := Color(1.0, 0.82, 0.36, 0.85)
const COLOR_VERTICAL_PLATFORM := Color(0.278, 0.345, 0.459, 1.0)
const COLOR_VERTICAL_EDGE := Color(0.392, 0.455, 0.584, 1.0)
const COLOR_VERTICAL_ACCENT := Color(0.439, 0.827, 0.816, 0.85)
const COLOR_VERTICAL_TRACK := Color(0.235, 0.302, 0.416, 0.85)
const COLOR_VERTICAL_ZONE := Color(0.439, 0.827, 0.816, 0.08)
const COLOR_VERTICAL_TARGET_FILL := Color(0.925, 0.58, 0.267, 0.14)
const COLOR_VERTICAL_TARGET := Color(0.925, 0.58, 0.267, 0.65)
const COLOR_TOGGLE_ACTIVE := Color(0.278, 0.345, 0.459, 1.0)
const COLOR_TOGGLE_INACTIVE := Color(0.278, 0.345, 0.459, 0.2)
const COLOR_TOGGLE_EDGE := Color(0.439, 0.827, 0.816, 0.9)
const COLOR_HINGE_OUTER := Color(0.925, 0.58, 0.267, 1.0)
const COLOR_HINGE_INNER := Color(0.302, 0.125, 0.098, 1.0)
const COLOR_PRESSURE_PLATE := Color(0.498, 0.408, 0.188, 1.0)
const COLOR_PRESSURE_PLATE_EDGE := Color(1.0, 0.82, 0.36, 1.0)
const COLOR_PRESSURE_PLATE_OFF := Color(0.718, 0.376, 0.925, 0.9)
const COLOR_DOUBLE_JUMP_OUTER := Color(0.439, 0.878, 0.816, 1.0)
const COLOR_DOUBLE_JUMP_INNER := Color(0.071, 0.204, 0.251, 1.0)
const COLOR_DOUBLE_JUMP_CHEVRON := Color(1.0, 0.82, 0.36, 1.0)
const COLOR_LINK := Color(0.439, 0.827, 0.816, 0.38)
const COLOR_LINK_SELECTED := Color(0.439, 0.878, 0.816, 0.95)
const COLOR_LINK_BROKEN := Color(0.925, 0.365, 0.231, 0.95)
const COLOR_PRESSURE_LINK := Color(1.0, 0.82, 0.36, 0.52)
const COLOR_PRESSURE_LINK_SELECTED := Color(1.0, 0.9, 0.52, 1.0)
const COLOR_SELECTION := Color(0.439, 0.827, 0.816, 1.0)
const COLOR_GHOST := Color(1.0, 0.82, 0.36, 0.44)
const COLOR_GHOST_OUTLINE := Color(1.0, 0.82, 0.36, 1.0)
const COLOR_CANVAS_BORDER := Color(0.439, 0.502, 0.616, 0.9)

var _document: Dictionary = {}
var _selected_id := ""
var _tool := TOOL_SELECT
var _tool_properties := {}
var _link_source_id := ""
var _link_cursor_logical := Vector2.ZERO
var _link_hover_id := ""

var _drag_handle := {}
var _drag_active := false
var _drag_moved := false
var _drag_kind := ""
var _drag_object_id := ""
var _drag_object_type := ""
var _drag_press_local := Vector2.ZERO
var _drag_start_logical := Vector2.ZERO
var _drag_current_logical := Vector2.ZERO
var _drag_original_payload: Variant = null
var _drag_preview_payload: Variant = null


func is_drag_active() -> bool:
	return _drag_active


func cancel_drag() -> void:
	_cancel_drag()
	queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	mouse_exited.connect(_on_mouse_exited)
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func set_document(data: Dictionary) -> void:
	_document = data.duplicate(true)
	_cancel_drag()
	queue_redraw()


func set_selected_id(object_id: String) -> void:
	_selected_id = object_id
	_cancel_drag()
	queue_redraw()


func set_tool(tool: String, properties: Dictionary = {}) -> void:
	if tool != TOOL_SELECT and not LEVEL_OBJECT_CATALOG.is_supported_type(tool):
		push_warning("Unsupported level editor canvas tool: %s." % tool)
		return

	_tool = tool
	_tool_properties = properties
	_cancel_drag()
	mouse_default_cursor_shape = (
		Control.CURSOR_ARROW if _tool == TOOL_SELECT else Control.CURSOR_CROSS
	)
	queue_redraw()


func set_link_source(object_id: String) -> void:
	_link_source_id = object_id
	_link_hover_id = ""
	var source := _find_object(object_id)
	if not source.is_empty():
		_link_cursor_logical = _object_anchor(source)
	_cancel_drag()
	mouse_default_cursor_shape = (
		Control.CURSOR_POINTING_HAND
		if not _link_source_id.is_empty()
		else (
			Control.CURSOR_ARROW
			if _tool == TOOL_SELECT
			else Control.CURSOR_CROSS
		)
	)
	queue_redraw()


func get_link_source_id() -> String:
	return _link_source_id


func _on_mouse_exited() -> void:
	if _link_hover_id.is_empty():
		return
	_link_hover_id = ""
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), COLOR_OUTSIDE)

	var view_rect := _canvas_view_rect()
	if view_rect.size.x <= 0.0 or view_rect.size.y <= 0.0:
		return

	draw_rect(view_rect, COLOR_BACKGROUND)
	_draw_backdrop(view_rect)
	_draw_grid(view_rect)
	_draw_fixed_geometry(view_rect)
	_draw_links(view_rect)

	for object_type: String in DRAW_ORDER:
		for object: Variant in _objects():
			if (
				typeof(object) == TYPE_DICTIONARY
				and object.get("type", "") == object_type
			):
				_draw_object(object, view_rect, 1.0)

	_draw_selection(view_rect)
	_draw_link_target_hover(view_rect)
	_draw_drag_preview(view_rect)
	draw_rect(view_rect, COLOR_CANVAS_BORDER, false, 2.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if not key_event.pressed or key_event.echo:
			return
		if (
			_event_key(key_event) == KEY_ESCAPE
			and not _link_source_id.is_empty()
		):
			link_cancel_requested.emit()
			accept_event()
			return
		var direction := Vector2i.ZERO
		match _event_key(key_event):
			KEY_LEFT:
				direction = Vector2i.LEFT
			KEY_RIGHT:
				direction = Vector2i.RIGHT
			KEY_UP:
				direction = Vector2i.UP
			KEY_DOWN:
				direction = Vector2i.DOWN
		if direction != Vector2i.ZERO:
			nudge_requested.emit(direction, key_event.shift_pressed)
			accept_event()
		return

	if event is InputEventMouseButton:
		var button_event := event as InputEventMouseButton
		if button_event.button_index != MOUSE_BUTTON_LEFT:
			return

		if button_event.pressed:
			if not _canvas_view_rect().has_point(button_event.position):
				return
			if is_inside_tree():
				grab_focus()
			if not _link_source_id.is_empty():
				var logical_position := _local_to_logical(
					button_event.position,
					true
				)
				var target := _hit_test_link_target(
					logical_position
				)
				link_target_requested.emit(
					str(target.get("id", ""))
				)
				accept_event()
				return
			_begin_primary_action(button_event.position)
			accept_event()
			return

		if _drag_active:
			_finish_primary_action(button_event.position)
			accept_event()
		return

	if event is InputEventMouseMotion and not _link_source_id.is_empty():
		var link_motion := event as InputEventMouseMotion
		_link_cursor_logical = _local_to_logical(
			link_motion.position,
			true
		)
		var target := _hit_test_link_target(
			_link_cursor_logical
		)
		_link_hover_id = str(target.get("id", ""))
		queue_redraw()
		accept_event()
		return

	if event is InputEventMouseMotion and _drag_active:
		_update_drag(event.position)
		accept_event()
	elif event is InputEventMouseMotion and _tool == TOOL_SELECT:
		var handle := _handle_at(event.position)
		mouse_default_cursor_shape = _handle_cursor(handle)


func _begin_primary_action(local_position: Vector2) -> void:
	var logical_position := _local_to_logical(local_position, true)
	if _is_rect_type(_tool):
		_begin_rect_placement(local_position, logical_position)
		return
	if _is_point_type(_tool):
		_place_point_tool(logical_position)
		return
	if _tool != TOOL_SELECT:
		return
	_drag_handle = _handle_at(local_position)
	if not _drag_handle.is_empty():
		_begin_move_drag(_find_object(_selected_id), local_position, logical_position)
		mouse_default_cursor_shape = _handle_cursor(_drag_handle)
		return
	var hit_object := _hit_test(logical_position)
	if hit_object.is_empty():
		selection_requested.emit("")
		return
	var object_id := str(hit_object.get("id", ""))
	selection_requested.emit(object_id)
	_begin_move_drag(hit_object, local_position, logical_position)


func _begin_rect_placement(
	local_position: Vector2,
	logical_position: Vector2
) -> void:
	_drag_active = true
	_drag_kind = _tool
	_drag_press_local = local_position
	_drag_start_logical = _snap_logical_point(logical_position, false)
	_drag_current_logical = _drag_start_logical
	_drag_preview_payload = _default_rect(_drag_start_logical, _tool)
	if _tool == TOOL_SPIKE_TRAP:
		_drag_preview_payload = _snap_spikes(_drag_preview_payload, logical_position)
	queue_redraw()


func _place_point_tool(logical_position: Vector2) -> void:
	var snapped_position := _snap_logical_point(logical_position, false)
	snapped_position = clamp_point_position(snapped_position, {"type": _tool})
	placement_requested.emit(_tool, _point_payload(snapped_position))


func _begin_move_drag(
	object: Dictionary,
	local_position: Vector2,
	logical_position: Vector2
) -> void:
	var object_type := str(object.get("type", ""))
	var payload: Variant = _payload_for_object(object)
	if payload == null:
		return

	_drag_active = true
	_drag_kind = TOOL_SELECT
	_drag_object_id = str(object.get("id", ""))
	_drag_object_type = object_type
	_drag_press_local = local_position
	_drag_start_logical = logical_position
	_drag_current_logical = logical_position
	_drag_original_payload = payload
	_drag_preview_payload = _duplicate_payload(payload)
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	queue_redraw()


func _update_drag(local_position: Vector2) -> void:
	var view_rect := _canvas_view_rect()
	var clamped_local := local_position.clamp(view_rect.position, view_rect.end)
	_drag_current_logical = _local_to_logical(clamped_local, true)
	_drag_moved = (_drag_moved or local_position.distance_to(_drag_press_local) >= DRAG_THRESHOLD)

	if _is_rect_type(_drag_kind) and _drag_moved:
		var current := _snap_logical_point(_drag_current_logical, true)
		_drag_preview_payload = _rect_from_drag(_drag_start_logical, current)
		if _drag_kind == TOOL_SPIKE_TRAP:
			var start := _local_to_logical(_drag_press_local, true)
			_drag_preview_payload = _snap_spikes(_drag_preview_payload, start)
	elif not _drag_handle.is_empty() and _drag_moved:
		_drag_preview_payload = _handle_changes()
	elif _drag_kind == TOOL_SELECT and _drag_moved:
		_drag_preview_payload = _moved_payload()
		if _drag_object_type == TOOL_SPIKE_TRAP:
			_drag_preview_payload = _snap_spikes(_drag_preview_payload, _drag_current_logical)

	queue_redraw()


func _finish_primary_action(local_position: Vector2) -> void:
	_update_drag(local_position)

	if _is_rect_type(_drag_kind):
		placement_requested.emit(_drag_kind, _drag_preview_payload)
	elif _drag_kind == TOOL_SELECT and _drag_moved and not _drag_object_id.is_empty():
		if _drag_handle.is_empty():
			move_requested.emit(_drag_object_id, _duplicate_payload(_drag_preview_payload))
		elif not _drag_preview_payload.is_empty():
			edit_requested.emit(_drag_object_id, _drag_preview_payload)

	_cancel_drag()
	queue_redraw()


func _cancel_drag() -> void:
	_drag_handle = {}
	_drag_active = false
	_drag_moved = false
	_drag_kind = ""
	_drag_object_id = ""
	_drag_object_type = ""
	_drag_press_local = Vector2.ZERO
	_drag_start_logical = Vector2.ZERO
	_drag_current_logical = Vector2.ZERO
	_drag_original_payload = null
	_drag_preview_payload = null
	mouse_default_cursor_shape = (
		Control.CURSOR_POINTING_HAND
		if not _link_source_id.is_empty()
		else (Control.CURSOR_ARROW if _tool == TOOL_SELECT else Control.CURSOR_CROSS)
	)


func _moved_payload() -> Variant:
	var delta := _snap_delta(_drag_current_logical - _drag_start_logical)
	if _is_rect_type(_drag_object_type) and _is_number_array(_drag_original_payload, 4):
		var rect := _rect_from_payload(_drag_original_payload)
		var origin := (rect.position + delta).clamp(Vector2.ZERO, LOGICAL_SIZE - rect.size)
		return [roundi(origin.x), roundi(origin.y), roundi(rect.size.x), roundi(rect.size.y)]
	if _is_point_type(_drag_object_type) and _is_number_array(_drag_original_payload, 2):
		var object := _find_object(_drag_object_id)
		var origin := _point_from_payload(_drag_original_payload) + delta
		return _point_payload(clamp_point_position(origin, object))
	return null


static func clamp_point_position(position: Vector2, object: Dictionary) -> Vector2:
	match object["type"]:
		TOOL_CATAPULT_PLATFORM:
			return clamp_catapult_position(position, object)
		TOOL_VERTICAL_PLATFORM, TOOL_PISTON:
			return clamp_vertical_platform_position(position, object)
	var radius := LEVEL_OBJECT_CATALOG.point_clearance(object)
	return _clamp_playfield(position, radius, radius)


static func _clamp_playfield(position: Vector2, before: Vector2, after: Vector2) -> Vector2:
	var minimum := (Vector2.ONE * FIXED_BORDER_SIZE + before).ceil()
	var maximum := (LOGICAL_SIZE - Vector2(FIXED_BORDER_SIZE, 0.0) - after).floor()
	return position.clamp(minimum, maximum)


func _draw_backdrop(view_rect: Rect2) -> void:
	draw_rect(
		_logical_rect_to_local(
			Rect2(
				FIXED_BORDER_SIZE,
				FIXED_BORDER_SIZE,
				LOGICAL_SIZE.x - FIXED_BORDER_SIZE * 2.0,
				PIT_TOP - FIXED_BORDER_SIZE
			),
			view_rect
		),
		COLOR_BACKDROP
	)
	draw_rect(
		_logical_rect_to_local(
			Rect2(
				FIXED_BORDER_SIZE,
				PIT_TOP,
				LOGICAL_SIZE.x - FIXED_BORDER_SIZE * 2.0,
				LOGICAL_SIZE.y - PIT_TOP
			),
			view_rect
		),
		COLOR_PIT
	)


func _draw_grid(view_rect: Rect2) -> void:
	var grid_size := _grid_size()
	var canvas_scale := _canvas_scale()
	if grid_size <= 0 or canvas_scale <= 0.0:
		return

	var major_step := grid_size * 5
	var x := 0
	while x <= int(LOGICAL_SIZE.x):
		var color := (
			COLOR_GRID_MAJOR
			if x % major_step == 0
			else COLOR_GRID
		)
		var local_x := view_rect.position.x + float(x) * canvas_scale
		draw_line(
			Vector2(local_x, view_rect.position.y),
			Vector2(local_x, view_rect.end.y),
			color,
			1.0
		)
		x += grid_size

	var y := 0
	while y <= int(LOGICAL_SIZE.y):
		var color := (
			COLOR_GRID_MAJOR
			if y % major_step == 0
			else COLOR_GRID
		)
		var local_y := view_rect.position.y + float(y) * canvas_scale
		draw_line(
			Vector2(view_rect.position.x, local_y),
			Vector2(view_rect.end.x, local_y),
			color,
			1.0
		)
		y += grid_size


func _draw_fixed_geometry(view_rect: Rect2) -> void:
	var right := LOGICAL_SIZE.x - FIXED_BORDER_SIZE
	var fixed_rects := {
		"bouncy_ceiling": Rect2(0.0, 0.0, LOGICAL_SIZE.x, FIXED_BORDER_SIZE),
		"bouncy_left_wall": Rect2(0.0, 0.0, FIXED_BORDER_SIZE, LOGICAL_SIZE.y),
		"bouncy_right_wall": Rect2(right, 0.0, FIXED_BORDER_SIZE, LOGICAL_SIZE.y),
	}
	for key: String in fixed_rects:
		var rect := _logical_rect_to_local(fixed_rects[key], view_rect)
		draw_rect(rect, COLOR_FIXED_GEOMETRY)
		if _document.get("canvas", {}).get(key, false):
			BouncySurface.draw_springs(self, rect, _canvas_scale(), 1.0)


func _draw_links(view_rect: Rect2) -> void:
	for object: Variant in _objects():
		if typeof(object) != TYPE_DICTIONARY:
			continue
		var source := object as Dictionary
		if not _is_link_source_type(str(source.get("type", ""))):
			continue
		var ids := LEVEL_OBJECT_CATALOG.link_target_ids(source)
		if ids.is_empty():
			_draw_broken_link(_object_anchor(source), view_rect)
		for target_id in ids:
			_draw_stored_link(source, target_id, view_rect)
	_draw_pending_link(view_rect)


func _draw_stored_link(source: Dictionary, target_id: String, view_rect: Rect2) -> void:
	var source_type := str(source.get("type", ""))
	var source_position := _object_anchor(source)
	var target := _find_object(target_id)
	var selected := str(source.get("id", "")) == _selected_id
	if not target.is_empty() and _is_link_target_type(source_type, str(target.get("type", ""))):
		_draw_logical_link(
			source_position,
			_object_anchor(target),
			_link_color(source_type, selected),
			3.0 if selected else 2.0,
			view_rect
		)
		return
	_draw_broken_link(source_position, view_rect)


func _draw_broken_link(source_position: Vector2, view_rect: Rect2) -> void:
	var stub_direction := (
		Vector2.LEFT
		if source_position.x > LOGICAL_SIZE.x - 64.0
		else Vector2.RIGHT
	)
	var stub_end := source_position + stub_direction * 36.0
	_draw_logical_link(
		source_position,
		stub_end,
		COLOR_LINK_BROKEN,
		2.0,
		view_rect
	)
	_draw_broken_link_cross(
		_logical_point_to_local(stub_end, view_rect)
	)


func _draw_broken_link_cross(local_end: Vector2) -> void:
	var cross_size := 5.0
	draw_line(
		local_end - Vector2(cross_size, cross_size),
		local_end + Vector2(cross_size, cross_size),
		COLOR_LINK_BROKEN,
		2.0
	)
	draw_line(
		local_end + Vector2(-cross_size, cross_size),
		local_end + Vector2(cross_size, -cross_size),
		COLOR_LINK_BROKEN,
		2.0
	)


func _draw_pending_link(view_rect: Rect2) -> void:
	if _link_source_id.is_empty():
		return
	var link_source := _find_object(_link_source_id)
	if link_source.is_empty():
		return
	var link_source_type := str(link_source.get("type", ""))
	_draw_logical_link(
		_object_anchor(link_source),
		_link_cursor_logical,
		_link_color(link_source_type, true),
		3.0,
		view_rect
	)


func _draw_logical_link(
	from: Vector2,
	to: Vector2,
	color: Color,
	width: float,
	view_rect: Rect2
) -> void:
	var local_from := _logical_point_to_local(from, view_rect)
	var local_to := _logical_point_to_local(to, view_rect)
	draw_line(local_from, local_to, color, width, true)
	draw_circle(local_to, 4.0, color)


func _draw_link_target_hover(view_rect: Rect2) -> void:
	if _link_hover_id.is_empty():
		return
	var target := _find_object(_link_hover_id)
	if target.is_empty():
		return
	var bounds := _bounds_for_object(target)
	if bounds.size == Vector2.ZERO:
		return
	draw_rect(
		_logical_rect_to_local(bounds, view_rect).grow(3.0),
		_link_color(_link_source_type(), true),
		false,
		3.0
	)


func _draw_object(object: Dictionary, view_rect: Rect2, alpha: float, ghost: bool = false) -> void:
	if _payload_for_object(object) == null:
		return
	var object_type := str(object["type"])
	if _is_rect_type(object_type):
		_draw_rect_object(object, view_rect, alpha)
	else:
		_draw_point_object(object, view_rect, alpha, ghost)
	if object.get("bouncy", false):
		var rect := _logical_rect_to_local(LEVEL_OBJECT_CATALOG.object_rect(object), view_rect)
		if not object.get("starts_active", true):
			alpha *= 0.35
		BouncySurface.draw_springs(self, rect, _canvas_scale(), alpha)


func _draw_point_object(object: Dictionary, view_rect: Rect2, alpha: float, ghost: bool) -> void:
	var object_type := str(object["type"])
	var object_id := str(object.get("id", ""))
	var moving := _drag_kind == TOOL_SELECT and _drag_moved and _drag_object_id == object_id
	var preview := ghost or (not object_id.is_empty() and object_id == _selected_id and not moving)
	match object_type:
		TOOL_VERTICAL_PLATFORM, TOOL_PISTON:
			_draw_vertical_platform(object, view_rect, alpha, preview)
		TOOL_CATAPULT_PLATFORM:
			_draw_catapult(object, view_rect, alpha, preview)
		TOOL_DOUBLE_JUMP_PICKUP, TOOL_HINGE:
			_draw_diamond_object(object, view_rect, alpha)
		_:
			if preview and object_type == TOOL_SHOVE_ENEMY:
				_draw_shove_detection(object, view_rect, alpha)
			var aim := _shooter_preview(object) if object_type == TOOL_SHOOTER_ENEMY else {}
			_draw_actor(object, view_rect, alpha, aim, preview)


func _draw_rect_object(object: Dictionary, view_rect: Rect2, alpha: float) -> void:
	var rect: Array = object["rect"]
	match object["type"]:
		TOOL_WATER, TOOL_LAVA:
			var bounds := _logical_rect_to_local(_rect_from_payload(rect), view_rect)
			LiquidZone.draw_liquid(
				self, bounds, _canvas_scale(), alpha, object["type"] == TOOL_LAVA
			)
		TOOL_SOLID_RECT:
			_draw_solid(rect, view_rect, alpha, object)
		TOOL_SPIKE_TRAP:
			var bounds := _rect_from_payload(rect)
			var support := LEVEL_OBJECT_CATALOG.spike_support(bounds, _objects())
			var below := LEVEL_OBJECT_CATALOG.spikes_below(bounds, support)
			if not support.get("starts_active", true):
				alpha *= 0.35
			_draw_spike_trap(rect, view_rect, alpha, below)
		TOOL_PRESSURE_PLATE:
			_draw_pressure_plate(
				rect, bool(object.get("active_while_pressed", true)), view_rect, alpha
			)
		TOOL_TOGGLE_PLATFORM, TOOL_TOGGLE_WALL:
			_draw_toggle_mechanism(
				rect,
				bool(object.get("starts_active", true)),
				view_rect,
				alpha,
				object["type"] == TOOL_TOGGLE_WALL
			)


func _draw_solid(
	rect_values: Array, view_rect: Rect2, alpha: float, object: Dictionary = {}
) -> void:
	var logical_rect := _rect_from_payload(rect_values)
	var local_rect := _logical_rect_to_local(logical_rect, view_rect)
	if object.get("ice", false):
		LevelSolidRect.draw_ice(self, local_rect, _canvas_scale(), alpha)
		return
	if object.get("shoot_through", false):
		LevelSolidRect.draw_grate(self, local_rect, _canvas_scale(), alpha)
		return
	var one_way := bool(object.get("one_way", false))
	var body_color := COLOR_ONE_WAY_SOLID if one_way else COLOR_SOLID
	var edge_color := COLOR_ONE_WAY_EDGE if one_way else COLOR_SOLID_EDGE
	draw_rect(local_rect, _with_alpha(body_color, alpha))

	var edge_height := minf(TOP_EDGE_HEIGHT, logical_rect.size.y)
	var logical_edge := Rect2(logical_rect.position, Vector2(logical_rect.size.x, edge_height))
	draw_rect(_logical_rect_to_local(logical_edge, view_rect), _with_alpha(edge_color, alpha))


func _draw_spike_trap(rect_values: Array, view_rect: Rect2, alpha: float, below: bool) -> void:
	var rect := _rect_from_payload(rect_values)
	var base_y := rect.position.y if below else rect.end.y
	var tip_y := rect.end.y if below else rect.position.y
	draw_rect(_logical_rect_to_local(rect, view_rect), _with_alpha(COLOR_SPIKE_TRAP_ZONE, alpha))
	var tooth_count := maxi(roundi(rect.size.x / SPIKE_TRAP_TOOTH_WIDTH), 1)
	var tooth_width := rect.size.x / float(tooth_count)
	var points := PackedVector2Array([Vector2(rect.position.x, base_y)])
	for index in tooth_count:
		var left := rect.position.x + float(index) * tooth_width
		points.append(Vector2(left + tooth_width * 0.5, tip_y))
		points.append(Vector2(left + tooth_width, base_y))
	draw_colored_polygon(
		_logical_points_to_local(points, view_rect), _with_alpha(COLOR_SPIKE_TRAP, alpha)
	)
	var height := minf(SPIKE_TRAP_BASE_HEIGHT, rect.size.y)
	var base := Rect2(rect.position.x, base_y if below else base_y - height, rect.size.x, height)
	draw_rect(_logical_rect_to_local(base, view_rect), _with_alpha(COLOR_SPIKE_TRAP_BASE, alpha))


func _draw_pressure_plate(
	rect_values: Array, active_while_pressed: bool, view_rect: Rect2, alpha: float
) -> void:
	var logical_rect := _rect_from_payload(rect_values)
	var local_rect := _logical_rect_to_local(logical_rect, view_rect)
	var body_color := COLOR_PRESSURE_PLATE if active_while_pressed else COLOR_PRESSURE_PLATE_OFF
	draw_rect(local_rect, _with_alpha(body_color, alpha))
	draw_rect(local_rect, _with_alpha(COLOR_PRESSURE_PLATE_EDGE, alpha), false, 2.0)
	draw_rect(
		_logical_rect_to_local(PressurePlate.pad_rect(logical_rect), view_rect),
		_with_alpha(COLOR_PRESSURE_PLATE_EDGE, alpha)
	)


func _draw_toggle_mechanism(
	rect_values: Array, starts_active: bool, view_rect: Rect2, alpha: float, vertical: bool
) -> void:
	var rect := _logical_rect_to_local(_rect_from_payload(rect_values), view_rect)
	var body := COLOR_TOGGLE_ACTIVE if starts_active else COLOR_TOGGLE_INACTIVE
	var edge := _with_alpha(COLOR_TOGGLE_EDGE, alpha)
	draw_rect(rect, _with_alpha(body, alpha))
	draw_rect(rect, edge, false, 2.0)
	var center := rect.get_center()
	var notch := minf(7.0, minf(rect.size.x, rect.size.y) * 0.3)
	var axis := (Vector2.DOWN if vertical else Vector2.RIGHT) * notch
	draw_line(center - axis, center + axis, edge, 2.0)
	if not starts_active:
		draw_line(center - axis.orthogonal(), center + axis.orthogonal(), edge, 2.0)


func _draw_vertical_platform(
	object: Dictionary, view_rect: Rect2, alpha: float, show_preview: bool
) -> void:
	var position := _object_anchor(object)
	var upper := vertical_platform_upper_rect(position, object)
	var lower := vertical_platform_lower_rect(position, object)
	if show_preview:
		_draw_lift_corridor(upper.merge(lower), view_rect, alpha)
	var piston: bool = object["type"] == TOOL_PISTON
	_draw_track(upper, lower, view_rect, alpha, piston)
	_draw_vertical_stop(upper, view_rect, alpha)
	_draw_vertical_stop(lower, view_rect, alpha)
	if show_preview:
		var target := COLOR_VERTICAL_TARGET
		_draw_platform_body(lower, view_rect, alpha, COLOR_VERTICAL_TARGET_FILL, target, target)
		_draw_attached_spikes(object, upper, view_rect, alpha)
	_draw_vertical_platform_body(upper, view_rect, alpha, piston)
	if show_preview:
		_draw_lift_direction_arrow(position, lower.get_center(), view_rect, alpha)
		_draw_vertical_passenger_preview(object, view_rect, alpha)


func _draw_track(upper: Rect2, lower: Rect2, view_rect: Rect2, alpha: float, piston: bool) -> void:
	var start := _logical_rect_to_local(upper, view_rect)
	if piston:
		var offset := lower.get_center() - upper.get_center()
		VerticalPlatform.draw_piston(self, start, offset, _canvas_scale(), alpha)
		return
	draw_line(
		start.get_center(),
		_logical_point_to_local(lower.get_center(), view_rect),
		_with_alpha(COLOR_VERTICAL_TRACK, alpha),
		minf(VERTICAL_PLATFORM_TRACK_WIDTH, upper.size.x) * _canvas_scale(),
		true
	)


func _draw_attached_spikes(
	support: Dictionary, bounds: Rect2, view_rect: Rect2, alpha: float
) -> void:
	var previous := _find_object(support["id"])
	var source := LEVEL_OBJECT_CATALOG.object_rect(previous)
	for object: Variant in _objects():
		if not object is Dictionary or object.get("type") != TOOL_SPIKE_TRAP:
			continue
		if _payload_for_object(object) == null:
			continue
		var values := LEVEL_OBJECT_CATALOG.moved_spikes(object, source, bounds)
		if values.is_empty():
			continue
		var rect := LEVEL_OBJECT_CATALOG.object_rect(object)
		if LEVEL_OBJECT_CATALOG.spike_support(rect, _objects()) != previous:
			continue
		var below := LEVEL_OBJECT_CATALOG.spikes_below(rect, previous)
		if source != bounds:
			_draw_spike_trap(values, view_rect, alpha, below)
		if LEVEL_OBJECT_CATALOG.is_lift(support["type"]):
			var offset := LEVEL_OBJECT_CATALOG.lift_offset(support)
			values[0] += int(offset.x)
			values[1] += int(offset.y)
			_draw_spike_trap(values, view_rect, alpha * VERTICAL_PLATFORM_PASSENGER_ALPHA, below)


func _draw_lift_corridor(corridor: Rect2, view_rect: Rect2, alpha: float) -> void:
	var local_rect := _logical_rect_to_local(corridor, view_rect)
	draw_rect(local_rect, _with_alpha(COLOR_VERTICAL_ZONE, alpha))
	draw_rect(local_rect, _with_alpha(COLOR_VERTICAL_TARGET, alpha), false, 1.5)


func _draw_platform_body(
	rect: Rect2, view_rect: Rect2, alpha: float, body: Color, edge: Color, outline: Color
) -> void:
	var local_rect := _logical_rect_to_local(rect, view_rect)
	var strip := rect
	strip.size.y = minf(rect.size.y, ObjectGeometry.EDGE_THICKNESS)
	draw_rect(local_rect, _with_alpha(body, alpha))
	draw_rect(_logical_rect_to_local(strip, view_rect), _with_alpha(edge, alpha))
	draw_rect(local_rect, _with_alpha(outline, alpha), false, 2.0)


func _draw_vertical_platform_body(
	rect: Rect2, view_rect: Rect2, alpha: float, piston: bool
) -> void:
	var body := VerticalPlatform.PISTON_COLOR if piston else COLOR_VERTICAL_PLATFORM
	var edge := VerticalPlatform.PISTON_EDGE if piston else COLOR_VERTICAL_EDGE
	var accent := VerticalPlatform.PISTON_ACCENT if piston else COLOR_VERTICAL_ACCENT
	_draw_platform_body(rect, view_rect, alpha, body, edge, accent)
	var radius := VerticalPlatform.port_radius(rect.size) * _canvas_scale()
	_draw_diamond(
		_logical_point_to_local(rect.get_center(), view_rect),
		Vector2.ONE * radius,
		_with_alpha(accent, alpha)
	)


func _draw_vertical_stop(rect: Rect2, view_rect: Rect2, alpha: float) -> void:
	var center := _logical_point_to_local(rect.get_center(), view_rect)
	var radius := Vector2.ONE * VerticalPlatform.stop_radius(rect.size) * _canvas_scale()
	_draw_diamond(center, radius, _with_alpha(COLOR_VERTICAL_ACCENT, alpha))
	_draw_diamond(center, radius * 0.375, _with_alpha(COLOR_BACKDROP, alpha))


func _draw_lift_direction_arrow(
	start: Vector2, destination: Vector2, view_rect: Rect2, alpha: float
) -> void:
	var direction := start.direction_to(destination)
	var center := start.lerp(destination, 0.5)
	var tip := center + direction * 13.0
	var base := center + direction * 5.0
	var side := direction.orthogonal() * 6.0
	draw_colored_polygon(
		_logical_points_to_local(PackedVector2Array([tip, base - side, base + side]), view_rect),
		_with_alpha(COLOR_VERTICAL_TARGET, alpha)
	)


func _draw_vertical_passenger_preview(object: Dictionary, view_rect: Rect2, alpha: float) -> void:
	var position := _object_anchor(object)
	var passengers := _vertical_platform_passengers(position, object["id"], object)
	if passengers.is_empty():
		return

	var blockers := _vertical_platform_destination_blockers(position, object["id"], object)
	var shift := LEVEL_OBJECT_CATALOG.lift_offset(object)
	shift.y = minf(shift.y, 0.0)
	var player := _player_spawn()
	var player_position: Variant = _player_spawn_position()
	if player in passengers:
		player_position += shift
	var target: Variant = _resting_actor_position(
		TOOL_PLAYER_SPAWN, player_position, blockers, player
	)
	for passenger: Dictionary in passengers:
		draw_rect(
			_logical_rect_to_local(_bounds_for_object(passenger), view_rect).grow(2.0),
			_with_alpha(COLOR_VERTICAL_TARGET, alpha),
			false,
			2.0
		)
		var destination := _vertical_platform_passenger_destination(passenger, blockers, shift)
		var ghost := passenger.duplicate()
		ghost["position"] = [destination.x, destination.y]
		var aim := {}
		if ghost["type"] == TOOL_SHOOTER_ENEMY:
			aim = shooter_aim_preview(destination, target, blockers, ghost)
		_draw_actor(ghost, view_rect, alpha * VERTICAL_PLATFORM_PASSENGER_ALPHA, aim, true)


func _vertical_platform_passengers(
	position: Vector2, platform_id: String, lift: Dictionary = {}
) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var upper := vertical_platform_upper_rect(
		position, _find_object(platform_id) if lift.is_empty() else lift
	)
	var supports := _support_collision_rects()
	for object: Variant in _objects():
		if typeof(object) != TYPE_DICTIONARY or not _is_actor_type(str(object.get("type", ""))):
			continue
		var bounds := _bounds_for_object(object)
		if not _rects_overlap_horizontally(bounds, upper):
			continue
		var gap := upper.position.y - bounds.end.y
		if gap < 0.0 or gap > VERTICAL_PLATFORM_PASSENGER_MAX_GAP:
			continue
		if _nearest_support_y(bounds, supports, platform_id) >= upper.position.y:
			result.append(object)
	return result


func _vertical_platform_passenger_destination(
	actor: Dictionary, blockers: Array[Dictionary], shift := Vector2.ZERO
) -> Vector2:
	var position := _object_anchor(actor) + shift
	return _resting_actor_position(actor["type"], position, blockers, actor)


func _vertical_platform_destination_blockers(
	position: Vector2, platform_id: String, lift: Dictionary = {}
) -> Array[Dictionary]:
	var blockers := _support_collision_rects()
	var lower := vertical_platform_lower_rect(
		position, _find_object(platform_id) if lift.is_empty() else lift
	)
	for blocker: Dictionary in blockers:
		if blocker["id"] == platform_id:
			blocker["rect"] = lower
			return blockers
	blockers.append({"id": platform_id, "rect": lower})
	return blockers


static func _resting_actor_position(
	object_type: String,
	source_position: Variant,
	blockers: Array[Dictionary],
	object: Dictionary = {}
) -> Variant:
	if typeof(source_position) != TYPE_VECTOR2 or not _is_actor_type(object_type):
		return source_position
	var actor := {"type": object_type} if object.is_empty() else object
	var dimensions := LEVEL_OBJECT_CATALOG.object_size(actor)
	var position: Vector2 = source_position
	var bounds := Rect2(position - dimensions * 0.5, dimensions)
	var nearest := _nearest_support_y(bounds, blockers)
	return position if is_inf(nearest) else Vector2(position.x, nearest - dimensions.y * 0.5)


static func _nearest_support_y(
	bounds: Rect2, supports: Array[Dictionary], ignored_id: String = ""
) -> float:
	var nearest := INF
	for blocker: Dictionary in supports:
		if not ignored_id.is_empty() and blocker.get("id") == ignored_id:
			continue
		var support: Rect2 = blocker.get("rect", Rect2())
		if support.position.y >= bounds.end.y and _rects_overlap_horizontally(bounds, support):
			nearest = minf(nearest, support.position.y)
	return nearest


static func _rects_overlap_horizontally(
	first: Rect2,
	second: Rect2
) -> bool:
	return (
		first.position.x < second.end.x
		and first.end.x > second.position.x
	)


static func vertical_platform_upper_rect(
	position: Vector2, object: Dictionary = {"type": TOOL_VERTICAL_PLATFORM}
) -> Rect2:
	var dimensions := LEVEL_OBJECT_CATALOG.object_size(object)
	return Rect2(position - dimensions * 0.5, dimensions)


static func vertical_platform_lower_rect(
	position: Vector2, object: Dictionary = {"type": TOOL_VERTICAL_PLATFORM}
) -> Rect2:
	return vertical_platform_upper_rect(position + LEVEL_OBJECT_CATALOG.lift_offset(object), object)


static func vertical_platform_corridor_rect(
	position: Vector2, object: Dictionary = {"type": TOOL_VERTICAL_PLATFORM}
) -> Rect2:
	var deck := vertical_platform_upper_rect(position, object)
	return LEVEL_OBJECT_CATALOG.lift_corridor(deck, object)


static func vertical_platform_passenger_clearance_rect(
	position: Vector2,
	object: Dictionary = {"type": TOOL_VERTICAL_PLATFORM},
	passenger_height: float = 40.0
) -> Rect2:
	return vertical_platform_corridor_rect(position, object).grow_side(SIDE_TOP, passenger_height)


static func clamp_vertical_platform_position(
	position: Vector2, object: Dictionary = {"type": TOOL_VERTICAL_PLATFORM}
) -> Vector2:
	var half_size := LEVEL_OBJECT_CATALOG.object_size(object) * 0.5
	var offset := LEVEL_OBJECT_CATALOG.lift_offset(object)
	return _clamp_playfield(
		position, half_size - offset.min(Vector2.ZERO), half_size + offset.max(Vector2.ZERO)
	)


func _draw_catapult(object: Dictionary, view_rect: Rect2, alpha: float, show_preview: bool) -> void:
	var position := _object_anchor(object)
	var rest := catapult_rest_rect(position, object)
	_draw_platform_body(
		rest, view_rect, alpha, COLOR_CATAPULT, COLOR_CATAPULT_EDGE, COLOR_CATAPULT_ACCENT
	)
	var pivot := _logical_point_to_local(position, view_rect)
	var radius := Vector2.ONE * RotatingPlatform.pivot_radius(rest.size) * _canvas_scale()
	_draw_diamond(pivot, radius, _with_alpha(COLOR_CATAPULT_ACCENT, alpha))
	_draw_diamond(pivot, radius * 0.5, _with_alpha(COLOR_BACKDROP, alpha))

	var guide := catapult_guide_points(position, object)
	draw_polyline(
		_logical_points_to_local(guide, view_rect),
		_with_alpha(COLOR_CATAPULT_ACCENT, alpha),
		2.0,
		true
	)
	draw_colored_polygon(
		_logical_points_to_local(catapult_guide_arrow_polygon(guide), view_rect),
		_with_alpha(COLOR_CATAPULT_ACCENT, alpha)
	)
	if show_preview:
		_draw_catapult_preview(object, view_rect, alpha)


func _draw_catapult_preview(object: Dictionary, view_rect: Rect2, alpha: float) -> void:
	var position := _object_anchor(object)
	var launch_area := catapult_launch_area_rect(position, object)
	var local_area := _logical_rect_to_local(launch_area, view_rect)
	draw_rect(local_area, _with_alpha(COLOR_CATAPULT_ZONE, alpha))
	draw_rect(local_area, _with_alpha(COLOR_CATAPULT_WARNING, alpha), false, 1.5)

	var swing := catapult_swing_polygon(position, object)
	swing.append(swing[0])
	draw_polyline(
		_logical_points_to_local(swing, view_rect),
		_with_alpha(COLOR_CATAPULT_WARNING, alpha),
		2.0,
		true
	)
	for target in TRAJECTORY.targets(object, _objects()):
		var bounds: Rect2 = target["bounds"]
		if bounds.has_area():
			draw_rect(
				_logical_rect_to_local(bounds, view_rect).grow(2.0),
				_with_alpha(COLOR_CATAPULT_TARGET, alpha),
				false,
				2.0
			)
		_draw_catapult_trajectory(target["points"], view_rect, alpha)


func _draw_catapult_trajectory(
	points: PackedVector2Array,
	view_rect: Rect2,
	alpha: float
) -> void:
	var local_points := _logical_points_to_local(points, view_rect)
	for index in local_points.size() - 1:
		if index % 2 != 0:
			continue
		draw_line(
			local_points[index],
			local_points[index + 1],
			_with_alpha(COLOR_CATAPULT_TARGET, alpha),
			2.0,
			true
		)
	if not local_points.is_empty():
		draw_circle(
			local_points[local_points.size() - 1],
			4.0,
			_with_alpha(COLOR_CATAPULT_TARGET, alpha)
		)


static func catapult_rest_rect(
	position: Vector2, object: Dictionary = {"type": TOOL_CATAPULT_PLATFORM}
) -> Rect2:
	var dimensions := LEVEL_OBJECT_CATALOG.object_size(object)
	return Rect2(position - Vector2(0.0, dimensions.y * 0.5), dimensions)


static func catapult_launch_area_rect(
	position: Vector2, object: Dictionary = {"type": TOOL_CATAPULT_PLATFORM}
) -> Rect2:
	var area := RotatingPlatform.launch_rect(LEVEL_OBJECT_CATALOG.object_size(object))
	area.position += position
	return area


static func catapult_swing_polygon(
	position: Vector2, object: Dictionary = {"type": TOOL_CATAPULT_PLATFORM}
) -> PackedVector2Array:
	var behavior := LEVEL_OBJECT_CATALOG.behavior(object)
	var rotation := deg_to_rad(-behavior["swing_angle_degrees"] * behavior["launch_direction"])
	var rest := catapult_rest_rect(Vector2.ZERO, object)
	var points := PackedVector2Array()
	for point: Vector2 in ObjectGeometry.rect_points(rest):
		points.append(position + point.rotated(rotation))
	return points


static func catapult_guide_points(
	position: Vector2, object: Dictionary = {"type": TOOL_CATAPULT_PLATFORM}
) -> PackedVector2Array:
	var origin := catapult_launch_area_rect(position, object).get_center()
	return RotatingPlatform.guide_points(origin, TRAJECTORY.impulse(object))


static func catapult_guide_arrow_polygon(guide_points: PackedVector2Array) -> PackedVector2Array:
	return RotatingPlatform.guide_arrow(guide_points)


static func catapult_trajectory_points(
	origin: Vector2,
	horizontal_drag: float = CATAPULT_PREVIEW_ENEMY_DRAG,
	object: Dictionary = {"type": TOOL_CATAPULT_PLATFORM}
) -> PackedVector2Array:
	return RotatingPlatform.trajectory_points(origin, TRAJECTORY.impulse(object), horizontal_drag)


static func clamp_catapult_position(
	position: Vector2, object: Dictionary = {"type": TOOL_CATAPULT_PLATFORM}
) -> Vector2:
	var dimensions := LEVEL_OBJECT_CATALOG.object_size(object)
	var before := Vector2(0.0, dimensions.y * 0.5 + LEVEL_OBJECT_CATALOG.CATAPULT_CLEARANCE)
	return _clamp_playfield(position, before, Vector2(dimensions.x, dimensions.y * 0.5))


func _draw_diamond_object(object: Dictionary, view_rect: Rect2, alpha: float) -> void:
	var rect := _logical_rect_to_local(LEVEL_OBJECT_CATALOG.object_rect(object), view_rect)
	var center := rect.get_center()
	var radius := rect.size * 0.5
	if object["type"] == TOOL_HINGE:
		_draw_diamond(center, radius, _with_alpha(COLOR_HINGE_OUTER, alpha))
		_draw_diamond(center, radius * 0.5, _with_alpha(COLOR_HINGE_INNER, alpha))
		return
	_draw_diamond(center, radius, _with_alpha(COLOR_DOUBLE_JUMP_OUTER, alpha))
	_draw_diamond(center, radius * 0.62, _with_alpha(COLOR_DOUBLE_JUMP_INNER, alpha))
	for offset: float in [-0.24, 0.28]:
		var base := center + Vector2(0.0, offset * radius.y)
		draw_colored_polygon(
			PackedVector2Array(
				[
					base - Vector2(0.0, radius.y * 0.26),
					base + Vector2(radius.x * 0.28, 0.0),
					base - Vector2(radius.x * 0.28, 0.0),
				]
			),
			_with_alpha(COLOR_DOUBLE_JUMP_CHEVRON, alpha)
		)


func _draw_diamond(center: Vector2, radius: Vector2, color: Color) -> void:
	draw_colored_polygon(
		PackedVector2Array(
			[
				center + Vector2.UP * radius.y,
				center + Vector2.RIGHT * radius.x,
				center + Vector2.DOWN * radius.y,
				center + Vector2.LEFT * radius.x,
			]
		),
		color
	)


func _draw_actor(
	object: Dictionary, view_rect: Rect2, alpha: float, aim: Dictionary, preview: bool
) -> void:
	var object_type := str(object["type"])
	var direction := int(object.get("direction", -1 if object_type == TOOL_SHOVE_ENEMY else 1))
	if object_type == TOOL_SHOOTER_ENEMY:
		if preview:
			_draw_shooter_aim(aim, view_rect, alpha)
		direction = -1 if aim["direction"].x < 0.0 else 1
	var bounds := LEVEL_OBJECT_CATALOG.object_rect(object)
	var local_rect := _logical_rect_to_local(bounds, view_rect)
	_draw_actor_body(object, local_rect, direction, alpha)
	if object.has("variant"):
		PatrolEnemy.draw_badge(self, object["variant"], local_rect, direction, alpha)
	if object_type == TOOL_SHOOTER_ENEMY:
		_draw_shooter_barrel(aim, view_rect, alpha)
	elif object_type != TOOL_PLAYER_SPAWN:
		var color := COLOR_PATROL if object_type == TOOL_PATROL_ENEMY else COLOR_SHOVE
		var distance := direction * (bounds.size.x * 0.5 + 9.0)
		var tip := bounds.get_center() + Vector2.RIGHT * distance
		_draw_direction(
			_logical_point_to_local(tip, view_rect), direction, _with_alpha(color, alpha)
		)


func _draw_actor_body(object: Dictionary, local_rect: Rect2, direction: int, alpha: float) -> void:
	var object_type: String = object["type"]
	var body_color: Color = PatrolEnemy.VARIANT_COLORS.get(object.get("variant"), COLOR_PATROL)
	var face_color := COLOR_PATROL_FACE
	match object_type:
		TOOL_PLAYER_SPAWN:
			body_color = COLOR_PLAYER
			face_color = COLOR_PLAYER_FACE
		TOOL_SHOVE_ENEMY:
			body_color = COLOR_SHOVE
			face_color = COLOR_SHOVE_FACE
		TOOL_SHOOTER_ENEMY:
			body_color = COLOR_SHOOTER
			face_color = COLOR_SHOOTER_FACE
	draw_rect(local_rect, _with_alpha(body_color, alpha))
	var offset := 0.0 if object_type != TOOL_PLAYER_SPAWN and direction < 0 else 0.58
	var face_rect := Rect2(
		local_rect.position + local_rect.size * Vector2(offset, 0.25),
		local_rect.size * Vector2(0.42, 0.45)
	)
	draw_rect(face_rect, _with_alpha(face_color, alpha))


func _draw_direction(tip: Vector2, direction: int, color: Color) -> void:
	draw_colored_polygon(
		PackedVector2Array(
			[
				tip + Vector2(direction * 4.0, 0.0),
				tip + Vector2(-direction * 4.0, -4.0),
				tip + Vector2(-direction * 4.0, 4.0),
			]
		),
		color
	)


func _draw_shove_detection(object: Dictionary, view_rect: Rect2, alpha: float) -> void:
	var rect := shove_detection_rect(_object_anchor(object), object)
	var local_rect := _logical_rect_to_local(rect, view_rect)
	draw_rect(local_rect, _with_alpha(COLOR_SHOVE_RANGE, alpha))
	draw_rect(local_rect, _with_alpha(COLOR_SHOVE_RANGE_EDGE, alpha), false, 1.5)


static func shove_detection_rect(
	position: Vector2, object: Dictionary = {"type": TOOL_SHOVE_ENEMY}
) -> Rect2:
	var behavior := LEVEL_OBJECT_CATALOG.behavior(object)
	var half_size := Vector2(behavior["detection_range"], behavior["vertical_detection_tolerance"])
	return Rect2(position - half_size, half_size * 2.0)


func _draw_shooter_barrel(aim: Dictionary, view_rect: Rect2, alpha: float) -> void:
	var pivot: Vector2 = aim["pivot"]
	var muzzle: Vector2 = aim["muzzle"]
	draw_line(
		_logical_point_to_local(pivot.lerp(muzzle, 0.25), view_rect),
		_logical_point_to_local(muzzle, view_rect),
		_with_alpha(COLOR_SHOOTER_GUN, alpha),
		5.0,
		true
	)


func _draw_shooter_aim(
	preview: Dictionary,
	view_rect: Rect2,
	alpha: float
) -> void:
	if not bool(preview.get("has_target", false)):
		return

	var muzzle: Vector2 = preview["muzzle"]
	var line_end: Vector2 = preview["line_end"]
	var in_range := bool(preview["in_range"])
	var center_color := (
		COLOR_SHOOTER_LINE
		if in_range
		else COLOR_SHOOTER_OUT_OF_RANGE
	)
	var local_muzzle := _logical_point_to_local(muzzle, view_rect)
	var local_end := _logical_point_to_local(line_end, view_rect)
	if in_range:
		draw_line(
			local_muzzle,
			local_end,
			_with_alpha(COLOR_SHOOTER_CORRIDOR, alpha),
			SHOOTER_PROJECTILE_RADIUS * 2.0 * _canvas_scale(),
			true
		)
		draw_line(
			local_muzzle,
			local_end,
			_with_alpha(center_color, alpha),
			2.0,
			true
		)
	else:
		draw_dashed_line(
			local_muzzle,
			local_end,
			_with_alpha(center_color, alpha),
			1.5,
			6.0
		)

	var marker_size := 5.0
	draw_line(
		local_end - Vector2(marker_size, marker_size),
		local_end + Vector2(marker_size, marker_size),
		_with_alpha(center_color, alpha),
		2.0
	)
	draw_line(
		local_end + Vector2(-marker_size, marker_size),
		local_end + Vector2(marker_size, -marker_size),
		_with_alpha(center_color, alpha),
		2.0
	)


func _shooter_preview(object: Dictionary) -> Dictionary:
	return shooter_aim_preview(
		_object_anchor(object), _player_spawn_position(), _shooter_blockers(), object
	)


func _player_spawn() -> Dictionary:
	for object: Variant in _objects():
		if typeof(object) == TYPE_DICTIONARY and object.get("type") == TOOL_PLAYER_SPAWN:
			return object
	return {}


func _player_spawn_position() -> Variant:
	var values: Variant = _player_spawn().get("position")
	return _point_from_payload(values) if _is_number_array(values, 2) else null


func _shooter_blockers() -> Array[Dictionary]:
	return _initial_collision_rects(
		LEVEL_OBJECT_CATALOG.Category.PROJECTILE_BLOCKER
	)


func _support_collision_rects() -> Array[Dictionary]:
	return _initial_collision_rects(LEVEL_OBJECT_CATALOG.Category.SUPPORT)


func _initial_collision_rects(
	category: LevelObjectCatalog.Category
) -> Array[Dictionary]:
	var blockers: Array[Dictionary] = []
	for object: Variant in _objects():
		if typeof(object) != TYPE_DICTIONARY:
			continue
		var object_type := str(object.get("type", ""))
		if not LEVEL_OBJECT_CATALOG.is_in_category(object_type, category):
			continue
		var blocker_rect := _collision_rect_for_object(
			object,
			object_type
		)
		if blocker_rect.size == Vector2.ZERO:
			continue
		blockers.append(
			{
				"id": str(object.get("id", "")),
				"rect": blocker_rect,
				"shoot_through": object.get("shoot_through", false),
			}
		)
	return blockers


func _collision_rect_for_object(object: Dictionary, object_type: String) -> Rect2:
	if object_type in [TOOL_TOGGLE_PLATFORM, TOOL_TOGGLE_WALL]:
		if not bool(object.get("starts_active", true)):
			return Rect2()
	if _payload_for_object(object) == null:
		return Rect2()
	return LEVEL_OBJECT_CATALOG.object_rect(object)


static func shooter_aim_preview(
	shooter_position: Vector2,
	player_position: Variant,
	blockers: Array[Dictionary],
	object: Dictionary = {"type": TOOL_SHOOTER_ENEMY}
) -> Dictionary:
	var dimensions := LEVEL_OBJECT_CATALOG.object_size(object)
	var pivot := shooter_position + ShooterEnemy.gun_pivot_offset(dimensions)
	var target: Vector2 = player_position if player_position != null else pivot
	var direction := Vector2.LEFT
	if pivot.distance_squared_to(target) > 0.001:
		direction = pivot.direction_to(target)
	var muzzle := pivot + direction * ShooterEnemy.muzzle_length(dimensions)
	var line_length := float(LEVEL_OBJECT_CATALOG.behavior(object)["line_length"])
	var in_range := shooter_position.distance_to(target) <= line_length
	var end := muzzle + direction * minf(muzzle.distance_to(target), line_length)
	var preview := {
		"has_target": player_position != null,
		"in_range": in_range,
		"direction": direction,
		"pivot": pivot,
		"muzzle": muzzle,
		"unclipped_end": end,
		"line_end": end,
		"blocker_id": "",
	}
	if in_range and player_position != null:
		_clip_shooter_aim(preview, blockers)
	return preview


static func _clip_shooter_aim(preview: Dictionary, blockers: Array[Dictionary]) -> void:
	var direction: Vector2 = preview["direction"]
	var muzzle: Vector2 = preview["muzzle"]
	var end: Vector2 = preview["unclipped_end"]
	var lateral := direction.orthogonal() * SHOOTER_PROJECTILE_RADIUS
	var nearest_t := 1.0
	for blocker: Dictionary in blockers:
		if blocker.get("shoot_through", false):
			continue
		var rect: Rect2 = blocker.get("rect", Rect2())
		for offset: Vector2 in [-lateral, Vector2.ZERO, lateral]:
			var hit_t := _segment_rect_hit_t(muzzle + offset, end + offset, rect)
			if hit_t < 0.0 or hit_t >= nearest_t:
				continue
			nearest_t = hit_t
			preview["line_end"] = muzzle.lerp(end, hit_t)
			preview["blocker_id"] = str(blocker.get("id", ""))


static func _segment_rect_hit_t(
	segment_start: Vector2,
	segment_end: Vector2,
	rect: Rect2
) -> float:
	var delta := segment_end - segment_start
	var t_enter := 0.0
	var t_exit := 1.0
	for axis in 2:
		var origin := segment_start[axis]
		var direction := delta[axis]
		var minimum := rect.position[axis]
		var maximum := rect.end[axis]
		if is_zero_approx(direction):
			if origin < minimum or origin > maximum:
				return -1.0
			continue
		var first := (minimum - origin) / direction
		var second := (maximum - origin) / direction
		if first > second:
			var swap := first
			first = second
			second = swap
		t_enter = maxf(t_enter, first)
		t_exit = minf(t_exit, second)
		if t_enter > t_exit:
			return -1.0
	return t_enter


func _draw_selection(view_rect: Rect2) -> void:
	if _selected_id.is_empty() or (_drag_kind == TOOL_SELECT and _drag_moved):
		return
	var object := _find_object(_selected_id)
	if _payload_for_object(object) == null:
		return
	var local_rect := _logical_rect_to_local(LEVEL_OBJECT_CATALOG.object_rect(object), view_rect)
	draw_rect(local_rect.grow(2.0), COLOR_SELECTION, false, 2.0)
	_draw_handles(object, view_rect)


func _handles(object: Dictionary) -> Array[Dictionary]:
	var handles: Array[Dictionary] = []
	if _tool != TOOL_SELECT or not _link_source_id.is_empty():
		return handles
	if _payload_for_object(object) == null:
		return handles
	var bounds := LEVEL_OBJECT_CATALOG.object_rect(object)
	if object["type"] in [TOOL_SHOVE_ENEMY, TOOL_SHOOTER_ENEMY]:
		return _enemy_handles(object, bounds.get_center())
	var lift := LEVEL_OBJECT_CATALOG.is_lift(object["type"])
	if object.has("rect") or lift or object["type"] == TOOL_CATAPULT_PLATFORM:
		for side: Vector2 in HANDLES.SIDES:
			var point := bounds.get_center() + side * bounds.size * 0.5
			handles.append({"point": point, "side": side})
	if lift:
		var stop := bounds.get_center() + LEVEL_OBJECT_CATALOG.lift_offset(object)
		handles.append({"point": stop})
	elif object["type"] == TOOL_CATAPULT_PLATFORM:
		for target in TRAJECTORY.targets(object, _objects()):
			var point: Vector2 = target["point"]
			handles.append({"point": _visible_handle(point), "target": target})
	return handles


func _visible_handle(point: Vector2) -> Vector2:
	var margin := Vector2.ONE * HANDLE_RADIUS
	return point.clamp(margin, LOGICAL_SIZE - margin)


func _enemy_handles(object: Dictionary, center: Vector2) -> Array[Dictionary]:
	var handles: Array[Dictionary] = []
	if object["type"] == TOOL_SHOVE_ENEMY:
		var zone := shove_detection_rect(center, object)
		for side in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			var point: Vector2 = center + side * zone.size * 0.5
			var key := "detection_range" if side.x else "vertical_detection_tolerance"
			handles.append({"point": _visible_handle(point), "setting": key})
	else:
		var target: Variant = _player_spawn_position()
		var direction := center.direction_to(target) if target != null else Vector2.LEFT
		var distance: float = LEVEL_OBJECT_CATALOG.behavior(object)["line_length"]
		var point := _visible_handle(center + direction * distance)
		handles.append({"point": point, "setting": "line_length"})
	return handles


func _handle_at(local_position: Vector2) -> Dictionary:
	if _selected_id.is_empty():
		return {}
	var object := _find_object(_selected_id)
	var view := _canvas_view_rect()
	if _payload_for_object(object) == null:
		return {}
	var bounds := _logical_rect_to_local(LEVEL_OBJECT_CATALOG.object_rect(object), view)
	var inside := Rect2(bounds.position + bounds.size * 0.3, bounds.size * 0.4)
	var closest := {}
	var distance := HANDLE_RADIUS
	for handle in _handles(object):
		if handle.has("side") and inside.has_point(local_position):
			continue
		var point := _logical_point_to_local(handle["point"], view)
		var gap := local_position.distance_to(point)
		if gap <= distance:
			distance = gap
			closest = handle
	return closest


func _handle_cursor(handle: Dictionary) -> Control.CursorShape:
	if handle.is_empty():
		return Control.CURSOR_ARROW
	return HANDLES.cursor(handle.get("side", Vector2.ZERO))


func _draw_handles(object: Dictionary, view_rect: Rect2) -> void:
	for handle in _handles(object):
		var point := _logical_point_to_local(handle["point"], view_rect)
		if handle.get("setting") == "line_length":
			var origin := _logical_point_to_local(_object_anchor(object), view_rect)
			draw_dashed_line(origin, point, COLOR_CATAPULT_TARGET, 1.0, 4.0)
		if handle.has("side"):
			var box := Rect2(point - Vector2.ONE * 3.5, Vector2.ONE * 7.0)
			draw_rect(box.grow(1.0), COLOR_BACKGROUND)
			draw_rect(box, COLOR_SELECTION)
		else:
			draw_circle(point, 7.0, COLOR_BACKGROUND, true, -1.0, true)
			draw_circle(point, 5.5, COLOR_GHOST_OUTLINE, true, -1.0, true)
			draw_circle(point, 2.0, COLOR_BACKGROUND)


func _handle_changes() -> Dictionary:
	var object := _find_object(_drag_object_id)
	if _drag_handle.has("side"):
		var delta := _snap_delta(_drag_current_logical - _drag_start_logical)
		return HANDLES.resize(object, _drag_handle["side"], delta)
	if _drag_handle.has("setting"):
		var delta := (_drag_current_logical - _object_anchor(object)).abs()
		match _drag_handle["setting"]:
			"detection_range":
				return {"detection_range": roundf(delta.x)}
			"vertical_detection_tolerance":
				return {"vertical_detection_tolerance": roundf(delta.y)}
			"line_length":
				return {"line_length": roundf(delta.length())}
	if _drag_handle.has("target"):
		return TRAJECTORY.aim(_drag_handle["target"], _landing_point(_drag_current_logical))
	return HANDLES.travel(object, _snap_logical_point(_drag_current_logical, true))


func _landing_point(point: Vector2) -> Vector2:
	var best := point.round()
	var distance := 10.0
	for object: Dictionary in _objects():
		if not LEVEL_OBJECT_CATALOG.is_in_category(
			object["type"], LEVEL_OBJECT_CATALOG.Category.SUPPORT
		):
			continue
		var rect := LEVEL_OBJECT_CATALOG.object_rect(object)
		if point.x < rect.position.x or point.x > rect.end.x:
			continue
		var gap := absf(point.y - rect.position.y)
		if gap <= distance:
			best.y = roundf(rect.position.y)
			distance = gap
	return best


func _draw_drag_preview(view_rect: Rect2) -> void:
	if not _drag_active or _drag_preview_payload == null:
		return
	var object := {"type": _drag_kind}.merged(_tool_properties)
	if _drag_kind == TOOL_SELECT:
		if not _drag_moved:
			return
		object = _find_object(_drag_object_id).duplicate()
		if object.is_empty():
			return
	if _drag_handle.is_empty():
		object["rect" if _is_rect_type(object["type"]) else "position"] = _drag_preview_payload
	else:
		object.merge(_drag_preview_payload, true)
	_draw_object(object, view_rect, COLOR_GHOST.a, true)
	var bounds := LEVEL_OBJECT_CATALOG.object_rect(object)
	if _drag_kind == TOOL_SELECT and not LEVEL_OBJECT_CATALOG.is_lift(object["type"]):
		if LEVEL_OBJECT_CATALOG.is_in_category(
			object["type"], LEVEL_OBJECT_CATALOG.Category.SUPPORT
		):
			_draw_attached_spikes(object, bounds, view_rect, COLOR_GHOST.a)
	if bounds.has_area():
		draw_rect(
			_logical_rect_to_local(bounds, view_rect).grow(1.0), COLOR_GHOST_OUTLINE, false, 2.0
		)

	_draw_handles(object, view_rect)
	_draw_measurement(object, view_rect)


func _draw_measurement(object: Dictionary, view_rect: Rect2) -> void:
	var label := ""
	if _drag_handle.has("side") or _is_rect_type(_drag_kind):
		var dimensions := LEVEL_OBJECT_CATALOG.object_size(object)
		label = "%d × %d" % [dimensions.x, dimensions.y]
	elif _drag_handle.has("setting"):
		label = "%d px" % object[_drag_handle["setting"]]
	elif _drag_handle.has("target"):
		var point := _landing_point(_drag_current_logical)
		label = "X %d   Y %d" % [point.x, point.y]
	elif not _drag_handle.is_empty():
		label = "%d px" % object["travel_distance"]
	else:
		return
	var font := get_theme_default_font()
	var dimensions := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
	var box := Rect2(Vector2.ZERO, dimensions + Vector2(14, 6))
	var cursor := _logical_point_to_local(_drag_current_logical, view_rect)
	box.position = (cursor + Vector2(12, -32)).clamp(view_rect.position, view_rect.end - box.size)
	draw_rect(box, COLOR_BACKGROUND)
	draw_rect(box, COLOR_GHOST_OUTLINE, false)
	var baseline := box.position + Vector2(7, 3 + font.get_ascent(13))
	draw_string(font, baseline, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, COLOR_GHOST_OUTLINE)


func _hit_test(logical_position: Vector2) -> Dictionary:
	var objects := _objects()
	var corridor := {}
	for object_type: String in HIT_ORDER:
		for index in range(objects.size() - 1, -1, -1):
			var object: Variant = objects[index]
			if typeof(object) != TYPE_DICTIONARY or object.get("type", "") != object_type:
				continue

			var bounds := _bounds_for_object(object)
			if not bounds.has_area() or not bounds.grow(4.0).has_point(logical_position):
				continue
			if LEVEL_OBJECT_CATALOG.is_lift(object_type):
				var deck := LEVEL_OBJECT_CATALOG.object_rect(object)
				if not deck.grow(4.0).has_point(logical_position):
					if corridor.is_empty():
						corridor = object
					continue
			return object
	return corridor


func _hit_test_link_target(
	logical_position: Vector2
) -> Dictionary:
	var objects := _objects()
	var source_type := _link_source_type()
	for object_type: String in HIT_ORDER:
		if not _is_link_target_type(source_type, object_type):
			continue
		for index in range(objects.size() - 1, -1, -1):
			var object: Variant = objects[index]
			if (
				typeof(object) != TYPE_DICTIONARY
				or object.get("type", "") != object_type
			):
				continue
			var bounds := _bounds_for_object(object)
			if (
				bounds.size != Vector2.ZERO
				and bounds.grow(4.0).has_point(logical_position)
			):
				return object
	return {}


func _hit_test_hinge_target(logical_position: Vector2) -> Dictionary:
	return _hit_test_link_target(logical_position)


func _link_source_type() -> String:
	return str(_find_object(_link_source_id).get("type", ""))


static func _is_link_source_type(object_type: String) -> bool:
	return object_type in [TOOL_HINGE, TOOL_PRESSURE_PLATE]


func _is_link_target_type(
	source_type: String,
	target_type: String
) -> bool:
	if source_type == TOOL_HINGE:
		return _is_hinge_target_type(target_type)
	if source_type == TOOL_PRESSURE_PLATE:
		return _is_pressure_target_type(target_type)
	return false


static func _link_color(source_type: String, selected: bool) -> Color:
	if source_type == TOOL_PRESSURE_PLATE:
		return (
			COLOR_PRESSURE_LINK_SELECTED
			if selected
			else COLOR_PRESSURE_LINK
		)
	return COLOR_LINK_SELECTED if selected else COLOR_LINK


func _is_hinge_target_type(object_type: String) -> bool:
	return LEVEL_OBJECT_CATALOG.is_in_category(
		object_type,
		LEVEL_OBJECT_CATALOG.Category.HINGE_TARGET
	)


static func _is_pressure_target_type(object_type: String) -> bool:
	return LEVEL_OBJECT_CATALOG.is_in_category(
		object_type,
		LEVEL_OBJECT_CATALOG.Category.PRESSURE_TARGET
	)


static func _is_rect_type(object_type: String) -> bool:
	return LEVEL_OBJECT_CATALOG.is_in_category(
		object_type,
		LEVEL_OBJECT_CATALOG.Category.RECT
	)


static func _is_point_type(object_type: String) -> bool:
	return LEVEL_OBJECT_CATALOG.is_in_category(
		object_type,
		LEVEL_OBJECT_CATALOG.Category.POINT
	)


static func _is_actor_type(object_type: String) -> bool:
	return LEVEL_OBJECT_CATALOG.is_in_category(
		object_type,
		LEVEL_OBJECT_CATALOG.Category.ACTOR
	)


func _bounds_for_object(object: Dictionary) -> Rect2:
	if _payload_for_object(object) == null:
		return Rect2()
	var bounds := LEVEL_OBJECT_CATALOG.object_rect(object)
	match object.get("type"):
		TOOL_CATAPULT_PLATFORM:
			var radius := Vector2.ONE * RotatingPlatform.pivot_radius(bounds.size)
			var pivot := _point_from_payload(object["position"])
			return bounds.merge(Rect2(pivot - radius, radius * 2.0))
		TOOL_VERTICAL_PLATFORM, TOOL_PISTON:
			return LEVEL_OBJECT_CATALOG.lift_corridor(bounds, object)
	return bounds


func _find_object(object_id: String) -> Dictionary:
	for object: Variant in _objects():
		if (
			typeof(object) == TYPE_DICTIONARY
			and str(object.get("id", "")) == object_id
		):
			return object
	return {}


func _payload_for_object(object: Dictionary) -> Variant:
	var object_type := str(object.get("type", ""))
	if _is_rect_type(object_type):
		var rect_values: Variant = object.get("rect")
		if _is_number_array(rect_values, 4):
			return rect_values
	if _is_point_type(object_type):
		if object.has("size") and not _is_number_array(object["size"], 2):
			return null
		var position_values: Variant = object.get("position")
		if _is_number_array(position_values, 2):
			return position_values
	return null


func _rect_from_drag(start: Vector2, current: Vector2) -> Array:
	var grid := Vector2.ONE * _grid_size()
	var dimensions := (current - start).abs().max(grid).min(LOGICAL_SIZE)
	var origin := start.min(current).clamp(Vector2.ZERO, LOGICAL_SIZE - dimensions)
	return [roundi(origin.x), roundi(origin.y), roundi(dimensions.x), roundi(dimensions.y)]


func _spike_surface_at(point: Vector2) -> Rect2:
	var closest := Rect2()
	var distance := INF
	for object: Variant in _objects():
		if not object is Dictionary or _payload_for_object(object) == null:
			continue
		if not LEVEL_OBJECT_CATALOG.is_in_category(
			object["type"], LEVEL_OBJECT_CATALOG.Category.SUPPORT
		):
			continue
		var surface := LEVEL_OBJECT_CATALOG.object_rect(object)
		var reach := DEFAULT_SPIKE_TRAP_SIZE.y
		if not surface.grow_individual(0, reach, 0, reach).has_point(point):
			continue
		var gap := minf(absf(point.y - surface.position.y), absf(point.y - surface.end.y))
		if gap < distance:
			distance = gap
			closest = surface
	if closest.has_area():
		return closest
	var field := LevelDataValidator.PLAYFIELD
	if point.y <= field.position.y + DEFAULT_SPIKE_TRAP_SIZE.y:
		return Rect2(field.position.x, 0, field.size.x, field.position.y)
	if point.y >= field.end.y - DEFAULT_SPIKE_TRAP_SIZE.y:
		return Rect2(field.position.x, field.end.y, field.size.x, FIXED_BORDER_SIZE)
	return Rect2()


func _snap_spikes(rect: Array, point: Vector2) -> Array:
	var drawing := _drag_kind == TOOL_SPIKE_TRAP and _drag_moved
	if drawing:
		point.x = clampf(point.x, rect[0], rect[0] + rect[2] - 1)
	var surface := _spike_surface_at(point)
	if not surface.has_area():
		return rect
	var field := LevelDataValidator.PLAYFIELD
	var left := ceili(maxf(surface.position.x, field.position.x))
	var right := floori(minf(surface.end.x, field.end.x))
	if right <= left:
		return rect
	var width := mini(rect[2], right - left)
	var x := clampi(rect[0], left, right - width)
	if drawing:
		x = clampi(rect[0], left, right - 1)
		width = clampi(rect[0] + rect[2] - x, 1, right - x)
	var above := floori(surface.position.y) - int(rect[3])
	var below := ceili(surface.end.y)
	var down := point.y > surface.get_center().y + 0.001 or above < field.position.y
	var y := below if down and below + rect[3] <= field.end.y else above
	return [x, y, width, rect[3]]


func _default_rect(start: Vector2, object_type: String) -> Array:
	var grid_size := _grid_size()
	if object_type == TOOL_SPIKE_TRAP:
		var spike_width := mini(
			DEFAULT_SPIKE_TRAP_SIZE.x,
			int(LOGICAL_SIZE.x)
		)
		var spike_height := DEFAULT_SPIKE_TRAP_SIZE.y
		var spike_left := mini(
			_round_to_int(start.x),
			int(LOGICAL_SIZE.x) - spike_width
		)
		var spike_top := mini(
			_round_to_int(start.y),
			int(LOGICAL_SIZE.y) - spike_height
		)
		return [
			maxi(spike_left, 0),
			maxi(spike_top, 0),
			spike_width,
			spike_height,
		]
	if object_type == TOOL_TOGGLE_PLATFORM:
		var toggle_width := mini(
			DEFAULT_TOGGLE_SIZE.x,
			int(LOGICAL_SIZE.x)
		)
		var toggle_height := DEFAULT_TOGGLE_SIZE.y
		var toggle_left := mini(
			_round_to_int(start.x),
			int(LOGICAL_SIZE.x) - toggle_width
		)
		var toggle_top := mini(
			_round_to_int(start.y),
			int(LOGICAL_SIZE.y) - toggle_height
		)
		return [
			maxi(toggle_left, 0),
			maxi(toggle_top, 0),
			toggle_width,
			toggle_height,
		]
	if object_type == TOOL_TOGGLE_WALL:
		var wall_width := DEFAULT_TOGGLE_WALL_SIZE.x
		var wall_height := mini(
			DEFAULT_TOGGLE_WALL_SIZE.y,
			int(LOGICAL_SIZE.y)
		)
		var wall_left := mini(
			_round_to_int(start.x),
			int(LOGICAL_SIZE.x) - wall_width
		)
		var wall_top := mini(
			_round_to_int(start.y),
			int(LOGICAL_SIZE.y) - wall_height
		)
		return [
			maxi(wall_left, 0),
			maxi(wall_top, 0),
			wall_width,
			wall_height,
		]
	if object_type == TOOL_PRESSURE_PLATE:
		return _default_pressure_plate_rect(start)

	var width := mini(
		maxi(DEFAULT_SOLID_SIZE.x, grid_size),
		int(LOGICAL_SIZE.x)
	)
	var height := mini(
		maxi(DEFAULT_SOLID_SIZE.y, grid_size),
		int(LOGICAL_SIZE.y)
	)
	var left := mini(_round_to_int(start.x), int(LOGICAL_SIZE.x) - width)
	var top := mini(_round_to_int(start.y), int(LOGICAL_SIZE.y) - height)
	return [maxi(left, 0), maxi(top, 0), width, height]


func _default_pressure_plate_rect(start: Vector2) -> Array:
	var width := mini(
		DEFAULT_PRESSURE_PLATE_SIZE.x,
		int(LOGICAL_SIZE.x)
	)
	var height := DEFAULT_PRESSURE_PLATE_SIZE.y
	var left := mini(
		_round_to_int(start.x),
		int(LOGICAL_SIZE.x) - width
	)
	var top := mini(
		_round_to_int(start.y),
		int(LOGICAL_SIZE.y) - height
	)
	return [
		maxi(left, 0),
		maxi(top, 0),
		width,
		height,
	]


func _object_anchor(object: Dictionary) -> Vector2:
	var object_type := str(object.get("type", ""))
	if _is_rect_type(object_type):
		var rect_values: Variant = object.get("rect")
		if _is_number_array(rect_values, 4):
			return _rect_from_payload(rect_values).get_center()
		return Vector2.ZERO

	var position_values: Variant = object.get("position")
	if _is_number_array(position_values, 2):
		return Vector2(
			float(position_values[0]),
			float(position_values[1])
		)
	return Vector2.ZERO


func _snap_logical_point(
	point: Vector2,
	allow_canvas_end: bool
) -> Vector2:
	var grid_size := float(_grid_size())
	var snapped := Vector2(
		roundf(point.x / grid_size) * grid_size,
		roundf(point.y / grid_size) * grid_size
	)
	var maximum := LOGICAL_SIZE
	if not allow_canvas_end:
		maximum = Vector2(
			floorf((LOGICAL_SIZE.x - 1.0) / grid_size) * grid_size,
			floorf((LOGICAL_SIZE.y - 1.0) / grid_size) * grid_size
		)
	return snapped.clamp(Vector2.ZERO, maximum)


func _snap_delta(delta: Vector2) -> Vector2:
	var grid_size := float(_grid_size())
	return Vector2(
		roundf(delta.x / grid_size) * grid_size,
		roundf(delta.y / grid_size) * grid_size
	)


func _grid_size() -> int:
	var canvas: Variant = _document.get("canvas", {})
	if typeof(canvas) != TYPE_DICTIONARY:
		return DEFAULT_GRID_SIZE

	var value: Variant = canvas.get("grid_size", DEFAULT_GRID_SIZE)
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return DEFAULT_GRID_SIZE

	var numeric_value := float(value)
	if not is_finite(numeric_value) or numeric_value < 1.0:
		return DEFAULT_GRID_SIZE

	return clampi(
		int(roundf(numeric_value)),
		1,
		int(minf(LOGICAL_SIZE.x, LOGICAL_SIZE.y))
	)


func _objects() -> Array:
	var objects: Variant = _document.get("objects", [])
	return objects if typeof(objects) == TYPE_ARRAY else []


func _canvas_scale() -> float:
	if size.x <= 0.0 or size.y <= 0.0:
		return 0.0
	return minf(size.x / LOGICAL_SIZE.x, size.y / LOGICAL_SIZE.y)


func _canvas_view_rect() -> Rect2:
	var canvas_scale := _canvas_scale()
	var drawn_size := LOGICAL_SIZE * canvas_scale
	return Rect2((size - drawn_size) * 0.5, drawn_size)


func _local_to_logical(
	local_position: Vector2,
	clamp_to_canvas: bool
) -> Vector2:
	var view_rect := _canvas_view_rect()
	var canvas_scale := _canvas_scale()
	if canvas_scale <= 0.0:
		return Vector2.ZERO

	var logical_position := (
		(local_position - view_rect.position) / canvas_scale
	)
	if clamp_to_canvas:
		logical_position = logical_position.clamp(
			Vector2.ZERO,
			LOGICAL_SIZE
		)
	return logical_position


func _logical_rect_to_local(
	logical_rect: Rect2,
	view_rect: Rect2
) -> Rect2:
	var canvas_scale := _canvas_scale()
	return Rect2(
		view_rect.position + logical_rect.position * canvas_scale,
		logical_rect.size * canvas_scale
	)


func _logical_point_to_local(
	logical_point: Vector2,
	view_rect: Rect2
) -> Vector2:
	return (
		view_rect.position
		+ logical_point * _canvas_scale()
	)


func _logical_points_to_local(
	logical_points: PackedVector2Array,
	view_rect: Rect2
) -> PackedVector2Array:
	var local_points := PackedVector2Array()
	for point: Vector2 in logical_points:
		local_points.append(
			_logical_point_to_local(point, view_rect)
		)
	return local_points


func _rect_from_payload(payload: Array) -> Rect2:
	return Rect2(
		float(payload[0]),
		float(payload[1]),
		float(payload[2]),
		float(payload[3])
	)


func _point_from_payload(payload: Array) -> Vector2:
	return Vector2(float(payload[0]), float(payload[1]))


func _point_payload(point: Vector2) -> Array:
	return [_round_to_int(point.x), _round_to_int(point.y)]


func _duplicate_payload(payload: Variant) -> Variant:
	if payload is Array or payload is Dictionary:
		return payload.duplicate(true)
	return payload


func _is_number_array(value: Variant, expected_size: int) -> bool:
	if typeof(value) != TYPE_ARRAY:
		return false

	var values: Array = value
	if values.size() != expected_size:
		return false

	for item: Variant in values:
		if typeof(item) != TYPE_INT and typeof(item) != TYPE_FLOAT:
			return false
		if not is_finite(float(item)):
			return false
	return true


func _round_to_int(value: float) -> int:
	return int(roundf(value))


func _with_alpha(color: Color, alpha_multiplier: float) -> Color:
	return Color(
		color.r,
		color.g,
		color.b,
		color.a * alpha_multiplier
	)


func _event_key(event: InputEventKey) -> Key:
	return (
		event.physical_keycode
		if event.physical_keycode != 0
		else event.keycode
	)
