extends RefCounted

const GRAVITY := RotatingPlatform.CATAPULT_PREVIEW_GRAVITY
const MAX_IMPULSE := 10000.0
const MAX_FLIGHT_SECONDS := 2


static func impulse(object: Dictionary) -> Vector2:
	var behavior := LevelObjectCatalog.behavior(object)
	var values: Array = behavior["launch_impulse"]
	return Vector2(
		clampf(values[0], 0.0, MAX_IMPULSE) * behavior["launch_direction"],
		clampf(values[1], -MAX_IMPULSE, MAX_IMPULSE)
	)


static func targets(object: Dictionary, objects: Array) -> Array[Dictionary]:
	var deck := LevelObjectCatalog.object_rect(object)
	var zone := RotatingPlatform.launch_rect(deck.size)
	zone.position += Vector2(deck.position.x, deck.get_center().y)
	var result: Array[Dictionary] = []
	for actor: Variant in objects:
		if (
			not actor is Dictionary
			or not LevelObjectCatalog.has_actor_half_extents(actor.get("type", ""))
		):
			continue
		var bounds := LevelObjectCatalog.object_rect(actor)
		if bounds.intersects(zone):
			result.append(_target(object, deck, actor, bounds))
	if result.is_empty():
		var patrol := {"type": LevelObjectCatalog.TYPE_PATROL_ENEMY}
		result.append(_target(object, deck, patrol, Rect2()))
	return result


static func _target(
	object: Dictionary, deck: Rect2, actor: Dictionary, bounds: Rect2
) -> Dictionary:
	var player: bool = actor["type"] == LevelObjectCatalog.TYPE_PLAYER_SPAWN
	var x := bounds.get_center().x if bounds.has_area() else deck.get_center().x
	var origin := Vector2(x, deck.position.y)
	var body_height := LevelObjectCatalog.object_size(actor).y
	var velocity := impulse(object)
	var target := {
		"bounds": bounds,
		"origin": origin,
		"drag": Player.KNOCKBACK_DRAG if player else PatrolEnemy.KNOCKBACK_DRAG,
		"lock": Player.KNOCKBACK_LOCK_TIME if player else PatrolEnemy.KNOCKBACK_LOCK_TIME,
		"fall": Player.MAXIMUM_FALL_SPEED if player else PatrolEnemy.MAXIMUM_FALL_SPEED,
		"player": player,
		"patrol": _patrol_speed(actor),
		"facing": actor.get("direction", LevelDataValidator.DEFAULT_PATROL_DIRECTION),
		"vertical": velocity.y,
		"ceiling": minf(origin.y, LevelDataValidator.PLAYFIELD_TOP + body_height),
	}
	var height: float = object.get("landing_y", origin.y)
	var points := _trajectory(target, velocity.x, velocity.y, height)
	target["points"] = points
	target["point"] = points[-1]
	return target


static func _patrol_speed(actor: Dictionary) -> float:
	match actor["type"]:
		LevelObjectCatalog.TYPE_PATROL_ENEMY:
			return actor.get("speed", LevelDataValidator.DEFAULT_PATROL_SPEED)
		LevelObjectCatalog.TYPE_SHOVE_ENEMY:
			return LevelObjectCatalog.behavior(actor)["patrol_speed"]
	return -1.0


static func _next_speed(target: Dictionary, speed: float, lock: float, tick: float) -> float:
	if lock <= 0.0:
		if target["patrol"] >= 0.0:
			return target["patrol"]
		if target["player"]:
			return move_toward(speed, 0.0, Player.GROUND_DECELERATION * tick)
	return move_toward(speed, 0.0, target["drag"] * tick)


static func _trajectory(
	target: Dictionary, speed: float, vertical: float, height: float
) -> PackedVector2Array:
	var position: Vector2 = target["origin"]
	var points := PackedVector2Array([position])
	var tick := 1.0 / Engine.physics_ticks_per_second
	var lock: float = target["lock"]
	var horizontal := absf(speed)
	var direction: float = target["facing"] if is_zero_approx(speed) else signf(speed)
	for step in MAX_FLIGHT_SECONDS * Engine.physics_ticks_per_second:
		horizontal = _next_speed(target, horizontal, lock, tick)
		lock -= tick
		position.x += direction * horizontal * tick
		var next_y := position.y + vertical * tick
		if vertical >= 0.0 and next_y >= height:
			position.y = maxf(height, position.y)
			points.append(position)
			break
		if next_y < target["ceiling"]:
			vertical = 0.0
		position.y = maxf(next_y, target["ceiling"])
		points.append(position)
		vertical = minf(vertical + GRAVITY * tick, target["fall"])
	return points


static func aim(target: Dictionary, point: Vector2) -> Dictionary:
	var origin: Vector2 = target["origin"]
	var previous: Vector2 = target["point"]
	var height := clampi(roundi(point.y), 0, LevelDataValidator.CANVAS_HEIGHT)
	var vertical := minf(target["vertical"], -1.0)
	var rise := maxf(origin.y - height, 0.0)
	var old_rise := maxf(origin.y - previous.y, 0.0)
	var clearance := maxf(vertical * vertical - 2.0 * GRAVITY * old_rise, 1.0)
	vertical = -minf(MAX_IMPULSE, sqrt(clearance + 2.0 * GRAVITY * rise))
	var distance := absf(point.x - origin.x)
	var low := 0.0
	var high := 0.0 if is_zero_approx(distance) else MAX_IMPULSE
	for step in 24:
		var speed := (low + high) * 0.5
		var path := _trajectory(target, speed, vertical, height)
		if path[-1].x - origin.x < distance:
			low = speed
		else:
			high = speed
	return {
		"launch_impulse": [high, vertical],
		"launch_direction": -1 if point.x < origin.x else 1,
		"landing_y": height,
	}
