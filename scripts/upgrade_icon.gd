class_name UpgradeIcon
extends Node2D

const COLORS := {
	LevelObjectCatalog.TYPE_DOUBLE_JUMP_PICKUP: Color(1, 0.82, 0.49),
	LevelObjectCatalog.TYPE_ARMOR_PICKUP: Color(0.47, 0.73, 1),
	LevelObjectCatalog.TYPE_INVINCIBILITY_PICKUP: Color(0.9, 0.65, 1),
	LevelObjectCatalog.TYPE_SHOOTING_PICKUP: Color(1, 0.57, 0.29),
}
const DIAMOND := [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]
const CHEVRON := [
	Vector2(-5, 1), Vector2(0, -4), Vector2(5, 1), Vector2(3, 3), Vector2(0, 0), Vector2(-3, 3)
]
const SHIELD := [
	Vector2(-5, -4), Vector2(0, -6), Vector2(5, -4), Vector2(5, 2), Vector2(0, 7), Vector2(-5, 2)
]
const STAR := [
	Vector2(0, -8),
	Vector2(2, -2),
	Vector2(7, 0),
	Vector2(2, 2),
	Vector2(0, 8),
	Vector2(-2, 2),
	Vector2(-7, 0),
	Vector2(-2, -2)
]
const BOLT := [
	Vector2(-6, -2),
	Vector2(0, -2),
	Vector2(0, -5),
	Vector2(8, 0),
	Vector2(0, 5),
	Vector2(0, 2),
	Vector2(-6, 2)
]

var upgrade_type: String


func _draw() -> void:
	draw_icon(self, upgrade_type, Vector2.ZERO, Vector2(10, 10), 1.0)


static func draw_icon(
	canvas: CanvasItem, kind: String, center: Vector2, radius: Vector2, alpha: float
) -> void:
	var color := Color(COLORS[kind], alpha)
	var scale_factor := radius / 12.0
	_polygon(canvas, DIAMOND, center, radius, color)
	_polygon(canvas, DIAMOND, center, radius * 0.86, Color(0.055, 0.071, 0.125, alpha))
	match kind:
		LevelObjectCatalog.TYPE_DOUBLE_JUMP_PICKUP:
			for offset in [-3, 3]:
				var base := center + Vector2(0, offset) * scale_factor
				_polygon(canvas, CHEVRON, base, scale_factor, color)
		LevelObjectCatalog.TYPE_ARMOR_PICKUP:
			_polygon(canvas, SHIELD, center, scale_factor, color)
		LevelObjectCatalog.TYPE_INVINCIBILITY_PICKUP:
			_polygon(canvas, STAR, center, scale_factor, color)
		LevelObjectCatalog.TYPE_SHOOTING_PICKUP:
			_polygon(canvas, BOLT, center, scale_factor, color)


static func _polygon(
	canvas: CanvasItem, vertices: Array, center: Vector2, size: Vector2, color: Color
) -> void:
	var points := PackedVector2Array()
	for vertex: Vector2 in vertices:
		points.append(center + vertex * size)
	canvas.draw_colored_polygon(points, color)
