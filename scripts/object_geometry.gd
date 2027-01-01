class_name ObjectGeometry
extends RefCounted

const EDGE_THICKNESS := 5.0


static func rect_points(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array(
		[
			rect.position,
			Vector2(rect.end.x, rect.position.y),
			rect.end,
			Vector2(rect.position.x, rect.end.y),
		]
	)


static func set_collision(collision: CollisionShape2D, rect: Rect2) -> void:
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	collision.position = rect.get_center()
	collision.shape = shape


static func set_visual(root: Node2D, rect: Rect2, vertical := false) -> void:
	var body := root.get_node("Body") as Polygon2D
	var outline := root.get_node("Outline") as Line2D
	body.polygon = rect_points(rect)
	outline.points = body.polygon
	var edge := root.get_node_or_null("TopEdge") as Polygon2D
	if not is_instance_valid(edge):
		return
	if vertical:
		rect.size.x = minf(EDGE_THICKNESS, rect.size.x)
	else:
		rect.size.y = minf(EDGE_THICKNESS, rect.size.y)
	edge.polygon = rect_points(rect)
