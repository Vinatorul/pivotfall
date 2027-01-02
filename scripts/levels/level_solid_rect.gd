class_name LevelSolidRect
extends StaticBody2D

const TOP_EDGE_HEIGHT := 6.0
const ONE_WAY_COLLISION_MARGIN := 4.0
const SOLID_BODY_COLOR := Color(0.235, 0.302, 0.416, 1.0)
const SOLID_EDGE_COLOR := Color(0.392, 0.455, 0.584, 1.0)
const ONE_WAY_BODY_COLOR := Color(0.267, 0.365, 0.498, 1.0)
const ONE_WAY_EDGE_COLOR := Color(0.439, 0.827, 0.816, 0.9)
const GRATE_LAYER := 1 << 4
const GRATE_COLOR := Color(0.827, 0.639, 0.365)
const GRATE_SLOT_COLOR := Color(0.157, 0.2, 0.286)

var rect_size := Vector2.ZERO
var is_one_way := false
var is_ice := false


func configure(rect: Rect2, one_way := false, shoot_through := false, ice := false) -> void:
	position = rect.get_center()
	rect_size = rect.size
	is_one_way = one_way
	is_ice = ice
	collision_layer = GRATE_LAYER if shoot_through else 1


func _ready() -> void:
	var collision_shape := $CollisionShape2D as CollisionShape2D
	var shape := RectangleShape2D.new()
	shape.size = rect_size
	collision_shape.shape = shape
	collision_shape.one_way_collision = is_one_way
	if is_one_way:
		collision_shape.one_way_collision_margin = ONE_WAY_COLLISION_MARGIN
	if collision_layer != GRATE_LAYER and not is_ice:
		_setup_solid_visual()


func _setup_solid_visual() -> void:
	var half_size := rect_size * 0.5
	var body_visual := $Body as Polygon2D
	var top_edge := $TopEdge as Polygon2D

	body_visual.color = ONE_WAY_BODY_COLOR if is_one_way else SOLID_BODY_COLOR
	top_edge.color = ONE_WAY_EDGE_COLOR if is_one_way else SOLID_EDGE_COLOR
	body_visual.polygon = PackedVector2Array(
		[
			Vector2(-half_size.x, -half_size.y),
			Vector2(half_size.x, -half_size.y),
			Vector2(half_size.x, half_size.y),
			Vector2(-half_size.x, half_size.y),
		]
	)

	var edge_height := minf(TOP_EDGE_HEIGHT, rect_size.y)
	top_edge.polygon = PackedVector2Array(
		[
			Vector2(-half_size.x, -half_size.y),
			Vector2(half_size.x, -half_size.y),
			Vector2(half_size.x, -half_size.y + edge_height),
			Vector2(-half_size.x, -half_size.y + edge_height),
		]
	)


func _draw() -> void:
	var rect := Rect2(-rect_size * 0.5, rect_size)
	if is_ice:
		draw_ice(self, rect, 1.0, 1.0)
	elif collision_layer == GRATE_LAYER:
		draw_grate(self, rect, 1.0, 1.0)


static func draw_ice(canvas: CanvasItem, rect: Rect2, zoom: float, alpha: float) -> void:
	canvas.draw_rect(rect, Color(0.28, 0.69, 0.88, alpha))
	var shine := Color(0.83, 0.97, 1.0, alpha)
	var edge := minf(4.0 * zoom, rect.size.y * 0.3)
	canvas.draw_rect(Rect2(rect.position, Vector2(rect.size.x, edge)), shine)
	var count := maxi(1, roundi(rect.size.x / (40.0 * zoom)))
	var pitch := rect.size.x / count
	var length := minf(rect.size.y - edge, pitch * 0.5)
	for index in count:
		var start := rect.position + Vector2(pitch * (index + 0.3), edge)
		var strip := Rect2(start, Vector2(pitch * 0.18, length))
		var points := ObjectGeometry.rect_points(strip)
		points[0].x += length
		points[1].x += length
		canvas.draw_colored_polygon(points, Color(shine, alpha * 0.55))


static func draw_grate(canvas: CanvasItem, rect: Rect2, zoom: float, alpha: float) -> void:
	canvas.draw_rect(rect, Color(GRATE_COLOR, alpha))
	var axis := rect.size.max_axis_index()
	var count := clampi(roundi(rect.size[axis] / (14.0 * zoom)), 1, 70)
	var pitch := rect.size[axis] / count
	var rim := minf(3.0 * zoom, rect.size[1 - axis] * 0.2)
	var slot := rect.grow(-rim)
	slot.size[axis] = pitch * 0.6
	for index in count:
		slot.position[axis] = rect.position[axis] + (index + 0.2) * pitch
		canvas.draw_rect(slot, Color(GRATE_SLOT_COLOR, alpha))
