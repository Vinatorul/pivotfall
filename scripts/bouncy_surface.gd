class_name BouncySurface
extends Node2D

const GROUP := &"bouncy_surfaces"
const FLOOR_SPEED := 540.0
const SIDE_SPEED := 320.0
const RESTITUTION := 0.9
const SPRING_COLOR := Color(1.0, 0.55, 0.91)
const SHADOW_COLOR := Color(0.23, 0.1, 0.34)

var bounds: Rect2


static func attach(support: Node2D, rect: Rect2) -> void:
	var body := support.get_node("Platform") if support is VerticalPlatform else support
	body.add_to_group(GROUP)
	var spring := BouncySurface.new()
	spring.bounds = rect
	var pivot := support.get_node("VisualPivot") if support is RotatingPlatform else body
	pivot.add_child(spring)
	if support is TogglePlatform:
		spring.visible = support.starts_active
		support.toggled.connect(spring.set_visible)


static func bounce(actor: CharacterBody2D, incoming: Vector2, on_wall_bounce: Callable) -> bool:
	if not actor.get_tree().has_group(GROUP):
		return false
	var contacts := actor.get_slide_collision_count()
	if contacts == 0 and actor.is_on_floor():
		var floor_contact := KinematicCollision2D.new()
		if actor.test_move(actor.global_transform, Vector2.DOWN, floor_contact):
			_bounce_from_contact(actor, incoming, floor_contact)
	var bounced_off_wall := false
	for index in contacts:
		if _bounce_from_contact(actor, incoming, actor.get_slide_collision(index)):
			bounced_off_wall = true
	if bounced_off_wall:
		on_wall_bounce.call(actor.velocity)
	return bounced_off_wall


static func _bounce_from_contact(
	actor: CharacterBody2D, incoming: Vector2, contact: KinematicCollision2D
) -> bool:
	var body := contact.get_collider() as Node
	if not is_instance_valid(body) or not body.is_in_group(GROUP):
		return false
	var normal := contact.get_normal()
	var platform_speed := contact.get_collider_velocity().dot(normal)
	var impact := platform_speed - incoming.dot(normal)
	var floor_hit := normal.y < -0.5
	if impact < 0.0 or (is_zero_approx(impact) and not floor_hit):
		return false
	var speed := maxf(impact * RESTITUTION, FLOOR_SPEED if floor_hit else SIDE_SPEED)
	if not floor_hit:
		speed += platform_speed
	actor.velocity = actor.velocity.slide(normal) + normal * speed
	return absf(normal.x) > 0.5


func _draw() -> void:
	draw_springs(self, bounds, 1.0, 1.0)


static func draw_springs(canvas: CanvasItem, rect: Rect2, zoom: float, alpha: float) -> void:
	var axis := rect.size.max_axis_index()
	var length := rect.size[axis]
	var thickness := rect.size[1 - axis]
	var stroke := minf(2.5 * zoom, thickness * 0.22)
	var amplitude := minf(5.0 * zoom, thickness * 0.25)
	var steps := maxi(1, roundi(length / (20.0 * zoom))) * 2
	var points := PackedVector2Array()
	for index in range(steps + 1):
		var point := rect.get_center()
		point[axis] += (float(index) / steps - 0.5) * length * 0.96
		point[1 - axis] += amplitude * (-1.0 if index % 2 == 0 else 1.0)
		points.append(point)
	canvas.draw_polyline(points, Color(SHADOW_COLOR, alpha), stroke * 1.8, true)
	canvas.draw_polyline(points, Color(SPRING_COLOR, alpha), stroke, true)
