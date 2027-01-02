class_name RotatingPlatform
extends StaticBody2D

const MECHANISM_WARNING_PULSE := preload(
	"res://scripts/effects/mechanism_warning_pulse.gd"
)

signal toggled(is_ready: bool)
signal launched(body_count: int)

const BODY_COLOR := Color(0.278, 0.345, 0.459, 1.0)
const EDGE_COLOR := Color(0.392, 0.455, 0.584, 1.0)
const OUTLINE_COLOR := Color(0.439, 0.827, 0.816, 0.85)
const WARNING_COLOR := Color(0.925, 0.58, 0.267, 0.9)

const CATAPULT_PREVIEW_GRAVITY := 1500.0
const CATAPULT_PREVIEW_ENEMY_DRAG := 420.0
const CATAPULT_PREVIEW_DURATION := 0.18
const CATAPULT_PREVIEW_SEGMENTS := 12
const LAUNCH_OVERLAP := 4.0
const SAFE_GAP := 32.0

@export var warning_time := 0.3
@export var swing_out_time := 0.18
@export var swing_hold_time := 0.08
@export var return_time := 0.28
@export var clearance_time := 0.1
@export var clearance_attempts := 2
@export var swing_angle_degrees := 55.0
@export_range(-1.0, 1.0, 2.0) var launch_direction := 1.0
@export var launch_impulse := Vector2(700.0, -280.0)
@export var clearance_impulse := Vector2(420.0, -360.0)

var _launch_bodies: Array[Node2D] = []

@onready var visual_pivot: Node2D = $VisualPivot
@onready var body_visual: Polygon2D = $VisualPivot/Body
@onready var edge_visual: Polygon2D = $VisualPivot/TopEdge
@onready var outline: Line2D = $VisualPivot/Outline
@onready var target_preview: Node2D = $TargetPreview
@onready var launch_guide: Line2D = $LaunchGuide
@onready var arrow_head: Polygon2D = $ArrowHead
@onready var rest_collision: CollisionShape2D = $RestCollision
@onready var launch_area: Area2D = $LaunchArea
@onready var rest_target_area: Area2D = $RestTargetArea
@onready var safe_above: Marker2D = $SafeAbove

var is_transitioning := false
var active_tween: Tween
var is_cancelling := false
var warning_pulse := MECHANISM_WARNING_PULSE.new()


func configure_size(dimensions: Vector2) -> void:
	if is_inside_tree():
		push_error("RotatingPlatform must be configured before entering the tree.")
		return
	var rest := Rect2(Vector2(0.0, -dimensions.y * 0.5), dimensions)
	ObjectGeometry.set_visual($VisualPivot, rest)
	ObjectGeometry.set_visual($TargetPreview, rest)
	ObjectGeometry.set_collision($RestCollision, rest)
	ObjectGeometry.set_collision($RestTargetArea/CollisionShape2D, rest)
	ObjectGeometry.set_collision($LaunchArea/CollisionShape2D, launch_rect(dimensions))
	$SafeAbove.position = Vector2(dimensions.x * 0.5, rest.position.y - SAFE_GAP)
	$PivotOuter.scale = Vector2.ONE * (pivot_radius(dimensions) / 14.0)
	$PivotInner.scale = $PivotOuter.scale


static func launch_rect(body_size: Vector2) -> Rect2:
	var height := LevelObjectCatalog.CATAPULT_CLEARANCE
	var bottom := -body_size.y * 0.5 + minf(LAUNCH_OVERLAP, body_size.y)
	return Rect2(0.0, bottom - height, body_size.x, height)


static func pivot_radius(body_size: Vector2) -> float:
	return minf(14.0, minf(body_size.x, body_size.y * 0.7))


static func trajectory_points(
	origin: Vector2, impulse: Vector2, horizontal_drag: float
) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in CATAPULT_PREVIEW_SEGMENTS + 1:
		var time := CATAPULT_PREVIEW_DURATION * float(index) / CATAPULT_PREVIEW_SEGMENTS
		var glide_time := time
		if horizontal_drag > 0.0:
			glide_time = minf(time, absf(impulse.x) / horizontal_drag)
		var x := absf(impulse.x) * glide_time - 0.5 * horizontal_drag * glide_time * glide_time
		var y := impulse.y * time + 0.5 * CATAPULT_PREVIEW_GRAVITY * time * time
		points.append(origin + Vector2(signf(impulse.x) * x, y))
	return points


static func guide_points(origin: Vector2, impulse: Vector2) -> PackedVector2Array:
	var trajectory := trajectory_points(origin, impulse, CATAPULT_PREVIEW_ENEMY_DRAG)
	var midpoint := floori(float(trajectory.size() - 1) * 0.5)
	return PackedVector2Array([trajectory[0], trajectory[midpoint], trajectory[-1]])


static func guide_arrow(points: PackedVector2Array) -> PackedVector2Array:
	if points.size() < 2:
		return PackedVector2Array()
	var tip := points[-1]
	var direction := (tip - points[-2]).normalized()
	if direction.is_zero_approx():
		direction = Vector2.RIGHT
	var perpendicular := Vector2(-direction.y, direction.x)
	return PackedVector2Array(
		[
			tip,
			tip - direction * 14.0 + perpendicular * 6.0,
			tip - direction * 14.0 - perpendicular * 6.0,
		]
	)


func _ready() -> void:
	warning_pulse.bind(outline)
	visual_pivot.rotation = 0.0
	var origin: Vector2 = $LaunchArea/CollisionShape2D.position
	launch_guide.points = guide_points(origin, _directed(launch_impulse))
	arrow_head.polygon = guide_arrow(launch_guide.points)
	rest_collision.disabled = false
	target_preview.visible = false
	_apply_idle_visual()


func _process(delta: float) -> void:
	warning_pulse.advance(delta)


func _exit_tree() -> void:
	is_cancelling = true
	_cancel_active_tween()


func request_toggle() -> bool:
	if is_transitioning:
		return false

	is_transitioning = true
	_apply_warning_visual()
	warning_pulse.begin(warning_time)
	_run_launch_cycle()
	return true


func is_launching(body: Node2D) -> bool:
	return body in _launch_bodies and body.global_position.y < global_position.y


func _run_launch_cycle() -> void:
	await get_tree().create_timer(warning_time, false).timeout
	if not is_inside_tree():
		return
	warning_pulse.finish()

	_launch_bodies = _get_bodies_in(launch_area)
	_apply_impulse(_launch_bodies, _directed(launch_impulse))
	launched.emit(_launch_bodies.size())
	rest_collision.set_deferred("disabled", true)
	await get_tree().physics_frame
	if not is_inside_tree():
		return

	var swing_tween := create_tween()
	active_tween = swing_tween
	swing_tween.set_trans(Tween.TRANS_BACK)
	swing_tween.set_ease(Tween.EASE_OUT)
	swing_tween.tween_property(
		visual_pivot,
		"rotation",
		deg_to_rad(-swing_angle_degrees * launch_direction),
		swing_out_time
	)
	await swing_tween.finished
	_launch_bodies.clear()
	if active_tween == swing_tween:
		active_tween = null
	if is_cancelling or not is_inside_tree():
		return

	await get_tree().create_timer(swing_hold_time, false).timeout
	if not is_inside_tree():
		return

	var return_tween := create_tween()
	active_tween = return_tween
	return_tween.set_trans(Tween.TRANS_SINE)
	return_tween.set_ease(Tween.EASE_IN_OUT)
	return_tween.tween_property(
		visual_pivot,
		"rotation",
		0.0,
		return_time
	)
	await return_tween.finished
	if active_tween == return_tween:
		active_tween = null
	if is_cancelling or not is_inside_tree():
		return

	for _attempt in clearance_attempts:
		var blocking_bodies := _get_bodies_in(rest_target_area)
		if blocking_bodies.is_empty():
			break

		_apply_impulse(blocking_bodies, _directed(clearance_impulse))
		await get_tree().create_timer(clearance_time, false).timeout
		if not is_inside_tree():
			return

	var trapped_bodies := _get_bodies_in(rest_target_area)
	if not trapped_bodies.is_empty():
		for body: Node2D in trapped_bodies:
			body.global_position = _safe_position(body)
			if body is CharacterBody2D:
				body.velocity = Vector2.ZERO

		await get_tree().physics_frame
		if not is_inside_tree():
			return

	rest_collision.set_deferred("disabled", false)
	await get_tree().physics_frame
	if not is_inside_tree():
		return

	is_transitioning = false
	target_preview.visible = false
	_apply_idle_visual()
	toggled.emit(true)


func _safe_position(body: Node2D) -> Vector2:
	var collision := body.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if not is_instance_valid(collision) or not is_instance_valid(collision.shape):
		return safe_above.global_position
	var bottom := collision.position.y + collision.shape.get_rect().end.y
	return safe_above.global_position + Vector2.UP * maxf(0.0, bottom + 2.0 - SAFE_GAP)


func _cancel_active_tween() -> void:
	if not is_instance_valid(active_tween):
		return
	var tween := active_tween
	active_tween = null
	# kill() does not resume an await on finished; unwind it before cleanup.
	tween.finished.emit()
	tween.kill()


func _get_bodies_in(area: Area2D) -> Array[Node2D]:
	var bodies: Array[Node2D] = []

	for body: Node2D in area.get_overlapping_bodies():
		if body.has_method("receive_impulse"):
			bodies.append(body)

	return bodies


func _apply_impulse(bodies: Array[Node2D], impulse: Vector2) -> void:
	for body: Node2D in bodies:
		body.call("receive_impulse", impulse)


func _directed(impulse: Vector2) -> Vector2:
	return Vector2(absf(impulse.x) * launch_direction, impulse.y)


func _apply_idle_visual() -> void:
	body_visual.color = BODY_COLOR
	edge_visual.color = EDGE_COLOR
	outline.default_color = OUTLINE_COLOR


func _apply_warning_visual() -> void:
	body_visual.color = WARNING_COLOR
	edge_visual.color = WARNING_COLOR
	outline.default_color = WARNING_COLOR
	target_preview.rotation = deg_to_rad(
		-swing_angle_degrees * launch_direction
	)
	target_preview.visible = true
