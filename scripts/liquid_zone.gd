class_name LiquidZone
extends Area2D

signal lethal_contact(body: Node2D)

const WATER_CONTACTS := &"water_contacts"
const WATER_SPEED := 0.5
const WATER_COLOR := Color("218cea")
const WATER_RIM := Color("71e4ff")
const LAVA_COLOR := Color("f03920")
const LAVA_RIM := Color("ffc849")

var kind: String
var zone_size: Vector2


func configure(rect: Rect2, liquid: String) -> void:
	position = rect.get_center()
	zone_size = rect.size
	kind = liquid
	ObjectGeometry.set_collision($CollisionShape2D, Rect2(-zone_size * 0.5, zone_size))


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	if kind == LevelObjectCatalog.TYPE_WATER:
		body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node2D) -> void:
	if not body is Player and not body.is_in_group("enemies"):
		return
	var lethal := kind == LevelObjectCatalog.TYPE_LAVA
	if body.has_method("is_liquid_lethal"):
		lethal = body.call("is_liquid_lethal", kind)
	if lethal:
		if body is Player and body.defer_protected_contact(self, _on_body_entered):
			return
		lethal_contact.emit(body)
	elif kind == LevelObjectCatalog.TYPE_WATER:
		body.set_meta(WATER_CONTACTS, int(body.get_meta(WATER_CONTACTS, 0)) + 1)


func _on_body_exited(body: Node2D) -> void:
	var remaining := int(body.get_meta(WATER_CONTACTS, 0)) - 1
	if remaining > 0:
		body.set_meta(WATER_CONTACTS, remaining)
	elif remaining == 0:
		body.remove_meta(WATER_CONTACTS)


static func move_actor(actor: CharacterBody2D) -> void:
	if not actor.has_meta(WATER_CONTACTS):
		actor.move_and_slide()
		return
	actor.velocity *= WATER_SPEED
	actor.move_and_slide()
	actor.velocity /= WATER_SPEED


func _draw() -> void:
	var rect := Rect2(-zone_size * 0.5, zone_size)
	draw_liquid(self, rect, 1.0, 1.0, kind == LevelObjectCatalog.TYPE_LAVA)


static func draw_liquid(
	canvas: CanvasItem, rect: Rect2, zoom: float, alpha: float, is_lava: bool
) -> void:
	var fill := LAVA_COLOR if is_lava else WATER_COLOR
	var rim := LAVA_RIM if is_lava else WATER_RIM
	canvas.draw_rect(rect, Color(fill, alpha * (0.85 if is_lava else 0.55)))
	var count := maxi(1, roundi(rect.size.x / (24.0 * zoom)))
	var pitch := rect.size.x / count
	var line := minf(3.0 * zoom, rect.size.y * 0.25)
	for index in count:
		var start := rect.position + Vector2(pitch * index, 0.0)
		var crest := Rect2(start, Vector2(pitch * 0.6, line))
		var trough := Rect2(start + crest.size, Vector2(pitch * 0.4, line))
		canvas.draw_rect(crest, Color(rim, alpha))
		canvas.draw_rect(trough, Color(rim, alpha))
		if rect.size.y < 15.0 * zoom:
			continue
		var point := start + Vector2(pitch * 0.5, rect.size.y * (0.3 + 0.2 * (index % 3)))
		if is_lava:
			canvas.draw_circle(point, minf(line, pitch * 0.25), Color(rim, alpha * 0.8))
		else:
			var dash := Vector2(pitch * 0.44, line * 0.5)
			canvas.draw_rect(Rect2(point - dash * 0.5, dash), Color(rim, alpha * 0.6))
