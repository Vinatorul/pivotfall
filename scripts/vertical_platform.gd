class_name VerticalPlatform
extends Node2D

const MECHANISM_WARNING_PULSE := preload(
	"res://scripts/effects/mechanism_warning_pulse.gd"
)

signal toggled(is_lowered: bool)

const BODY_COLOR := Color(0.278, 0.345, 0.459, 1.0)
const EDGE_COLOR := Color(0.392, 0.455, 0.584, 1.0)
const OUTLINE_COLOR := Color(0.439, 0.827, 0.816, 0.85)
const WARNING_COLOR := Color(0.925, 0.58, 0.267, 0.9)
const PISTON_COLOR := Color(0.408, 0.267, 0.259)
const PISTON_EDGE := Color(0.784, 0.447, 0.247)
const PISTON_ACCENT := Color(1.0, 0.827, 0.467)
const PISTON_SPEED := 540.0
const PISTON_MIN_TIME := 0.3

@export var travel_offset := Vector2(0.0, LevelObjectCatalog.LIFT_TRAVEL)
@export var warning_time := 0.25
@export var travel_time := 1.0
@export var starts_lowered := false

var is_piston := false
var _reverse_after_travel := false

@onready var track: Line2D = $Track
@onready var lower_stop: Node2D = $LowerStop
@onready var target_preview: Node2D = $TargetPreview
@onready var platform: AnimatableBody2D = $Platform
@onready var body_visual: Polygon2D = $Platform/Body
@onready var edge_visual: Polygon2D = $Platform/TopEdge
@onready var outline: Line2D = $Platform/Outline

var is_lowered := false
var is_transitioning := false
var is_moving := false
var pending_lowered := false
var movement_elapsed := 0.0
var movement_start := Vector2.ZERO
var movement_target := Vector2.ZERO
var warning_pulse := MECHANISM_WARNING_PULSE.new()


func configure_size(dimensions: Vector2) -> void:
	if is_inside_tree():
		push_error("VerticalPlatform must be configured before entering the tree.")
		return
	var rect := Rect2(-dimensions * 0.5, dimensions)
	ObjectGeometry.set_visual($Platform, rect)
	ObjectGeometry.set_visual($TargetPreview, rect)
	ObjectGeometry.set_collision($Platform/CollisionShape2D, rect)
	$Platform/CablePort.scale = Vector2.ONE * (port_radius(dimensions) / 6.0)
	$UpperStop.scale = Vector2.ONE * (stop_radius(dimensions) / 8.0)
	$LowerStop.scale = $UpperStop.scale
	$Track.width = minf(4.0, dimensions.x)


static func stop_radius(body_size: Vector2) -> float:
	return minf(8.0, minf(body_size.x, body_size.y) * 0.5)


static func port_radius(body_size: Vector2) -> float:
	return minf(6.0, stop_radius(body_size))


func _ready() -> void:
	warning_pulse.bind(outline)
	is_lowered = starts_lowered
	pending_lowered = is_lowered
	platform.position = travel_offset if is_lowered else Vector2.ZERO
	track.points = PackedVector2Array([Vector2.ZERO, travel_offset])
	lower_stop.position = travel_offset
	target_preview.visible = false
	if is_piston:
		travel_time = maxf(PISTON_MIN_TIME, travel_offset.length() / PISTON_SPEED)
		$Platform/CablePort.color = PISTON_ACCENT
	_apply_idle_visual()


func _draw() -> void:
	if is_piston and not platform.position.is_zero_approx():
		draw_piston(self, $Platform/CollisionShape2D.shape.get_rect(), platform.position, 1.0, 1.0)


static func draw_piston(
	canvas: CanvasItem, rect: Rect2, offset: Vector2, zoom: float, alpha: float
) -> void:
	var base := rect.get_center()
	var head := base + offset * zoom
	var direction := offset.normalized()
	var side := direction.orthogonal()
	var width := minf(26.0 * zoom, rect.size.dot(side.abs()))
	var sleeve := base + direction * minf(22.0 * zoom, base.distance_to(head) * 0.5)
	canvas.draw_line(base, head, Color(EDGE_COLOR, alpha), width * 0.54)
	canvas.draw_line(base, head, Color(0.76, 0.82, 0.92, alpha), width * 0.2)
	canvas.draw_line(base, sleeve, Color(PISTON_COLOR, alpha), width * 0.82)
	var half_span := side * width * 0.5
	for center: Vector2 in [base, sleeve]:
		canvas.draw_line(
			center - half_span, center + half_span, Color(PISTON_EDGE, alpha), 4.0 * zoom
		)


func _process(delta: float) -> void:
	warning_pulse.advance(delta)


func _physics_process(delta: float) -> void:
	if not is_moving:
		return

	var effective_travel_time := maxf(travel_time, 0.001)
	movement_elapsed = minf(
		movement_elapsed + delta,
		effective_travel_time
	)
	var linear_progress := movement_elapsed / effective_travel_time
	var eased_progress := smoothstep(0.0, 1.0, linear_progress)
	platform.position = movement_start.lerp(
		movement_target,
		eased_progress
	)

	if is_piston:
		queue_redraw()
	if linear_progress >= 1.0:
		_finish_travel()


func request_active(lowered: bool) -> bool:
	if is_transitioning:
		_reverse_after_travel = lowered != pending_lowered
		return true
	if lowered == is_lowered:
		return true
	return request_toggle()


func request_toggle() -> bool:
	if is_transitioning:
		return false

	is_transitioning = true
	pending_lowered = not is_lowered
	_reverse_after_travel = false
	movement_target = (
		travel_offset
		if pending_lowered
		else Vector2.ZERO
	)
	target_preview.position = movement_target
	target_preview.visible = true
	_apply_warning_visual()
	warning_pulse.begin(warning_time)
	get_tree().create_timer(warning_time, false).timeout.connect(
		_begin_travel
	)
	return true


func _begin_travel() -> void:
	if not is_inside_tree():
		return

	warning_pulse.finish()
	movement_start = platform.position
	movement_elapsed = 0.0
	is_moving = true


func _finish_travel() -> void:
	platform.position = movement_target
	is_moving = false
	is_lowered = pending_lowered
	is_transitioning = false
	target_preview.visible = false
	_apply_idle_visual()
	toggled.emit(is_lowered)
	if _reverse_after_travel:
		request_toggle()


func _apply_idle_visual() -> void:
	body_visual.color = PISTON_COLOR if is_piston else BODY_COLOR
	edge_visual.color = PISTON_EDGE if is_piston else EDGE_COLOR
	outline.default_color = PISTON_ACCENT if is_piston else OUTLINE_COLOR


func _apply_warning_visual() -> void:
	body_visual.color = WARNING_COLOR
	edge_visual.color = WARNING_COLOR
	outline.default_color = WARNING_COLOR
