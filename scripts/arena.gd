class_name Arena
extends Node2D

enum Outcome {
	NONE,
	CLEAR,
	FALL,
}

@export var fall_restart_delay := 0.45
@export var clear_restart_delay := 1.25
@export_file("*.tscn") var next_arena_path := ""
@export var clear_message := "АРЕНА ПРОЙДЕНА  /  ПЕРЕЗАПУСК..."

@onready var death_zone: Area2D = $DeathZone
@onready var status_label: Label = $UI/Status
@onready var hazard_feedback: Node = get_node_or_null("HazardFeedback")

var enemies_remaining := 0
var restart_scheduled := false
var advance_after_delay := false
var pending_outcome := Outcome.NONE
var outcome_generation := 0


func _ready() -> void:
	enemies_remaining = _register_arena_enemies()
	death_zone.body_entered.connect(_on_death_zone_body_entered)
	_connect_player_defeat_signals()


func _input(event: InputEvent) -> void:
	if (
		event is InputEventKey
		and event.pressed
		and not event.echo
		and event.physical_keycode == KEY_R
	):
		_reload_scene()


func _on_death_zone_body_entered(body: Node2D) -> void:
	resolve_lethal_hazard(body)


func resolve_lethal_hazard(
	body: Node2D,
	player_cause: int = Player.DefeatCause.FALL,
	effect_direction := Vector2.ZERO
) -> bool:
	if body is Player:
		if is_ancestor_of(body):
			return body.receive_lethal_hit(player_cause, effect_direction)
		return false

	if body is PatrolEnemy:
		if player_cause == Player.DefeatCause.FALL and body.survives_fall():
			if is_ancestor_of(body) and not restart_scheduled:
				body.return_to_spawn()
			return false
		if body.variant_id == "crush_only":
			return false
		if player_cause == Player.DefeatCause.HAZARD and body.variant_id == "armored":
			return false
	return _eliminate_enemy(body, effect_direction)


func _eliminate_enemy(body: Node2D, effect_direction: Vector2) -> bool:
	if restart_scheduled or not is_ancestor_of(body) or not body.is_in_group("enemies"):
		return false

	var elimination_position := body.global_position
	var elimination_direction := effect_direction.normalized()
	if elimination_direction.is_zero_approx() and body is CharacterBody2D:
		elimination_direction = (body as CharacterBody2D).velocity.normalized()
	if elimination_direction.is_zero_approx():
		elimination_direction = Vector2.DOWN
	var elimination_color := _enemy_elimination_color(body)

	# queue_free() is deferred, so remove the group marker synchronously to make
	# duplicate DeathZone callbacks idempotent within the same physics frame.
	body.remove_from_group("enemies")
	body.queue_free()
	enemies_remaining = maxi(enemies_remaining - 1, 0)
	var clears_arena := enemies_remaining == 0
	if clears_arena:
		status_label.text = clear_message
		_schedule_outcome(clear_restart_delay, _should_advance_after_clear(), Outcome.CLEAR)
		_begin_player_clear_celebration()

	if is_instance_valid(hazard_feedback) and hazard_feedback.has_method("play_elimination"):
		hazard_feedback.call("play_elimination", clears_arena)
	_play_enemy_elimination_feedback(
		elimination_position, elimination_direction, elimination_color, clears_arena
	)
	return true


func _connect_player_defeat_signals() -> void:
	for node: Node in get_tree().get_nodes_in_group("player"):
		if not node is Player or not is_ancestor_of(node):
			continue
		var player := node as Player
		if not player.defeated.is_connected(_on_player_defeated):
			player.defeated.connect(_on_player_defeated)


func _begin_player_clear_celebration() -> void:
	for node: Node in get_tree().get_nodes_in_group("player"):
		if not node is Player or not is_ancestor_of(node):
			continue
		(node as Player).begin_clear_celebration(clear_restart_delay)


func _on_player_defeated(
	player_node: Node2D,
	cause: int,
	impact_direction: Vector2
) -> void:
	if pending_outcome != Outcome.NONE:
		return
	var player := player_node as Player
	if not is_instance_valid(player):
		return

	var fell_into_pit := cause == Player.DefeatCause.FALL
	match cause:
		Player.DefeatCause.FALL:
			status_label.text = "ПАДЕНИЕ  /  ПЕРЕЗАПУСК..."
		Player.DefeatCause.LAVA:
			status_label.text = "ЛАВА  /  ПЕРЕЗАПУСК..."
		Player.DefeatCause.HAZARD:
			status_label.text = "ШИПЫ  /  ПЕРЕЗАПУСК..."
		_:
			status_label.text = "ПОРАЖЕНИЕ  /  ПЕРЕЗАПУСК..."
	_schedule_outcome(fall_restart_delay, false, Outcome.FALL)
	if fell_into_pit:
		player.begin_fall_out(fall_restart_delay)
		if (
			is_instance_valid(hazard_feedback)
			and hazard_feedback.has_method("play_fall")
		):
			hazard_feedback.call("play_fall")
	else:
		player.begin_combat_defeat(
			impact_direction,
			fall_restart_delay
		)
		_play_combat_defeat_feedback(impact_direction)


func _play_combat_defeat_feedback(
	_impact_direction: Vector2
) -> void:
	pass


func _play_enemy_elimination_feedback(
	_world_position: Vector2,
	_fall_direction: Vector2,
	_source_color: Color,
	_clears_arena: bool
) -> void:
	pass


func _schedule_outcome(
	delay: float,
	should_advance: bool,
	outcome: Outcome
) -> bool:
	if pending_outcome != Outcome.NONE:
		return false
	restart_scheduled = true
	advance_after_delay = should_advance
	pending_outcome = outcome
	outcome_generation += 1
	get_tree().create_timer(delay, false).timeout.connect(
		_finish_outcome.bind(outcome_generation)
	)
	return true


func _finish_outcome(generation: int) -> void:
	if generation != outcome_generation:
		return

	if advance_after_delay and _advance_arena():
		return

	_reload_scene()


func _should_advance_after_clear() -> bool:
	return not next_arena_path.is_empty()


func _advance_arena() -> bool:
	if next_arena_path.is_empty():
		return false

	var change_error := get_tree().change_scene_to_file(next_arena_path)
	if change_error == OK:
		return true

	push_error(
		"Could not open the next arena '%s' (error %d)."
		% [next_arena_path, change_error]
	)
	return false


func _reload_scene() -> void:
	get_tree().reload_current_scene()


func _register_arena_enemies() -> int:
	var count := 0
	for enemy: Node in get_tree().get_nodes_in_group("enemies"):
		if is_ancestor_of(enemy):
			if enemy is PatrolEnemy and enemy.variant_id == "crush_only":
				enemy.crushed.connect(_eliminate_enemy)
			count += 1
	return count


func _enemy_elimination_color(enemy: Node2D) -> Color:
	var body_visual := enemy.get_node_or_null("Visual/Body") as Polygon2D
	if is_instance_valid(body_visual):
		return body_visual.color
	return Color(0.439, 0.827, 0.816, 1.0)
