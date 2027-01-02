extends RefCounted

const CATALOG := preload("res://scripts/levels/level_object_catalog.gd")
const PLAYFIELD := LevelDataValidator.PLAYFIELD
const SIDES := [
	Vector2.LEFT,
	Vector2.RIGHT,
	Vector2.UP,
	Vector2.DOWN,
	Vector2(-1, -1),
	Vector2(1, -1),
	Vector2(1, 1),
	Vector2(-1, 1),
]


static func cursor(side: Vector2) -> Control.CursorShape:
	if side.is_zero_approx():
		return Control.CURSOR_MOVE
	if side.x == 0:
		return Control.CURSOR_VSIZE
	if side.y == 0:
		return Control.CURSOR_HSIZE
	return Control.CURSOR_FDIAGSIZE if side.x == side.y else Control.CURSOR_BDIAGSIZE


static func resize(object: Dictionary, side: Vector2, delta: Vector2) -> Dictionary:
	var rect := CATALOG.object_rect(object)
	var limits := _limits(object)
	var origin := rect.position
	var end := rect.end
	for axis in 2:
		var step := 2 if _centered(object, axis) else 1
		var amount := snappedf(delta[axis], step)
		var minimum := step if int(rect.size[axis]) % step == 0 else 1
		if side[axis] < 0:
			var low := ceilf((limits.position[axis] - origin[axis]) / step) * step
			origin[axis] += clampf(amount, low, rect.size[axis] - minimum)
		elif side[axis] > 0:
			var high := floorf((limits.end[axis] - end[axis]) / step) * step
			end[axis] += clampf(amount, minimum - rect.size[axis], high)
	if origin == rect.position and end == rect.end:
		return {}
	var dimensions := end - origin
	if object.has("rect"):
		return {"rect": [int(origin.x), int(origin.y), int(dimensions.x), int(dimensions.y)]}
	var anchor := (origin + end) * 0.5
	if object["type"] == CATALOG.TYPE_CATAPULT_PLATFORM:
		anchor.x = origin.x
	return {
		"position": [int(anchor.x), int(anchor.y)], "size": [int(dimensions.x), int(dimensions.y)]
	}


static func _centered(object: Dictionary, axis: int) -> bool:
	return not object.has("rect") and (axis == 1 or CATALOG.is_lift(object["type"]))


static func _limits(object: Dictionary) -> Rect2:
	match object["type"]:
		CATALOG.TYPE_SOLID_RECT:
			return Rect2(0, 0, LevelDataValidator.CANVAS_WIDTH, LevelDataValidator.CANVAS_HEIGHT)
		CATALOG.TYPE_VERTICAL_PLATFORM, CATALOG.TYPE_PISTON:
			var reversed := Rect2(PLAYFIELD.position - CATALOG.lift_offset(object), PLAYFIELD.size)
			return PLAYFIELD.intersection(reversed)
		CATALOG.TYPE_CATAPULT_PLATFORM:
			return PLAYFIELD.grow_side(SIDE_TOP, -CATALOG.CATAPULT_CLEARANCE)
	return PLAYFIELD


static func max_travel(lift: Dictionary) -> int:
	var deck := CATALOG.object_rect(lift)
	var direction: Vector2 = CATALOG.LIFT_DIRECTIONS[lift.get("travel_direction", "down")]
	var limit := PLAYFIELD.end
	if direction in [Vector2.LEFT, Vector2.UP]:
		limit = PLAYFIELD.position
	var extent := deck.size.dot(direction.abs()) * 0.5
	return floori((limit - deck.get_center()).dot(direction) - extent)


static func travel(lift: Dictionary, stop: Vector2) -> Dictionary:
	var deck := CATALOG.object_rect(lift)
	var direction: Vector2 = CATALOG.LIFT_DIRECTIONS[lift.get("travel_direction", "down")]
	var distance := roundi((stop - deck.get_center()).dot(direction))
	return {"travel_distance": clampi(distance, 1, maxi(1, max_travel(lift)))}
