class_name PressurePlate
extends Area2D

signal pressed_changed(is_pressed: bool)

const HELD_TARGETS := &"held_by_pressure_plate"
const DEFAULT_SIZE := Vector2(80.0, 20.0)
const BASE_COLOR := Color(0.098, 0.145, 0.227, 1.0)
const RELEASED_COLOR := Color(0.314, 0.745, 0.698, 1.0)
const PRESSED_COLOR := Color(1.0, 0.82, 0.49, 1.0)
const OUTLINE_COLOR := Color(0.439, 0.827, 0.816, 0.9)

var targets: Array[Node] = []
var target: Node:
	get:
		return targets.front() if not targets.is_empty() else null
	set(value):
		targets = [value]
var active_while_pressed := true
var is_pressed := false
var plate_size := DEFAULT_SIZE
var occupied_instance_ids := {}

@onready var base_visual: Polygon2D = $Base
@onready var pad_visual: Polygon2D = $Pad
@onready var outline: Line2D = $Outline
@onready var collision_shape: CollisionShape2D = $CollisionShape2D


func configure(rect: Rect2, active: bool) -> void:
	if is_inside_tree():
		push_error("PressurePlate must be configured before entering the tree.")
		return
	position = rect.get_center()
	plate_size = rect.size
	active_while_pressed = active


func configure_target(target_node: Node) -> void:
	configure_targets([target_node])


func configure_targets(target_nodes: Array[Node]) -> void:
	targets.assign(target_nodes)
	if is_inside_tree():
		_sync_targets_when_ready()


func occupant_count() -> int:
	return occupied_instance_ids.size()


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_apply_geometry()
	_apply_pressed_visual()
	_sync_targets_when_ready()


func _sync_targets_when_ready() -> void:
	for node: Node in targets:
		if not is_instance_valid(node):
			continue
		if node.is_node_ready():
			_request_target_state(node)
			continue
		var callback := _request_target_state.bind(node)
		if not node.ready.is_connected(callback):
			node.ready.connect(callback, CONNECT_ONE_SHOT)


func _on_body_entered(body: Node2D) -> void:
	if not _is_valid_occupant(body):
		return
	var instance_id := body.get_instance_id()
	if occupied_instance_ids.has(instance_id):
		return
	occupied_instance_ids[instance_id] = true
	_connect_tree_exit(body, instance_id)
	if occupied_instance_ids.size() == 1:
		_set_pressed(true)


func _on_body_exited(body: Node2D) -> void:
	_remove_occupant(body.get_instance_id())


func _connect_tree_exit(body: Node2D, instance_id: int) -> void:
	var callback := _on_occupant_tree_exiting.bind(instance_id)
	if not body.tree_exiting.is_connected(callback):
		body.tree_exiting.connect(callback, CONNECT_ONE_SHOT)


func _on_occupant_tree_exiting(instance_id: int) -> void:
	_remove_occupant(instance_id)


func _remove_occupant(instance_id: int) -> void:
	if not occupied_instance_ids.erase(instance_id):
		return
	if occupied_instance_ids.is_empty():
		_set_pressed(false)


func _set_pressed(pressed: bool) -> void:
	if is_pressed == pressed:
		return
	is_pressed = pressed
	_apply_pressed_visual()
	_sync_targets_when_ready()
	pressed_changed.emit(is_pressed)


func _request_target_state(node: Node) -> void:
	if not node.is_inside_tree():
		return
	if is_pressed:
		node.add_to_group(HELD_TARGETS)
	elif node.is_in_group(HELD_TARGETS):
		node.remove_from_group(HELD_TARGETS)
	var desired := active_while_pressed if is_pressed else not active_while_pressed
	node.call("request_active", desired)


func _is_valid_occupant(body: Node2D) -> bool:
	return body.is_in_group("player") or body.is_in_group("enemies")


func _apply_pressed_visual() -> void:
	if not is_instance_valid(pad_visual):
		return
	pad_visual.position.y = minf(4.0, plate_size.y * 0.2) if is_pressed else 0.0
	pad_visual.color = PRESSED_COLOR if is_pressed else RELEASED_COLOR


func _apply_geometry() -> void:
	var rect := Rect2(-plate_size * 0.5, plate_size)
	base_visual.polygon = ObjectGeometry.rect_points(rect)
	pad_visual.polygon = ObjectGeometry.rect_points(pad_rect(rect))
	outline.points = base_visual.polygon
	ObjectGeometry.set_collision(collision_shape, rect)


static func pad_rect(rect: Rect2) -> Rect2:
	var inset := Vector2(4.0, 2.0).min(rect.size * Vector2(0.2, 0.1))
	return Rect2(
		rect.position + inset, Vector2(rect.size.x - 2.0 * inset.x, minf(8.0, rect.size.y * 0.4))
	)
