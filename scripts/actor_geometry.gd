class_name ActorGeometry
extends RefCounted


static func resize_rectangle(collision: CollisionShape2D, dimensions: Vector2) -> Vector2:
	var previous_size := collision.shape.get_rect().size
	ObjectGeometry.set_collision(collision, Rect2(-dimensions * 0.5, dimensions))
	return dimensions / previous_size


static func resize_attack(pivot: Node2D, ratio: Vector2) -> void:
	var area := pivot.get_node("AttackArea") as Area2D
	var collision := area.get_node("CollisionShape2D") as CollisionShape2D
	resize_rectangle(collision, collision.shape.get_rect().size * ratio)
	area.position *= ratio
	var strike := pivot.get_node("AttackVisual") as Polygon2D
	strike.scale *= ratio


static func resize_sensor(collision: CollisionShape2D, dimensions: Vector2) -> Vector2:
	var previous_size := collision.shape.get_rect().size
	if dimensions.x == dimensions.y:
		var circle := CircleShape2D.new()
		circle.radius = dimensions.x * 0.5
		collision.shape = circle
	else:
		var points := PackedVector2Array()
		for index in 32:
			points.append(Vector2.from_angle(index * TAU / 32.0) * dimensions * 0.5)
		var ellipse := ConvexPolygonShape2D.new()
		ellipse.points = points
		collision.shape = ellipse
	return dimensions / previous_size
