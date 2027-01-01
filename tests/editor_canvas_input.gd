extends RefCounted


static func press(canvas: LevelEditorCanvas, point: Vector2) -> void:
	canvas.call("_begin_primary_action", _local_point(canvas, point))


static func drag(canvas: LevelEditorCanvas, start: Vector2, finish: Vector2) -> void:
	press(canvas, start)
	var destination := _local_point(canvas, finish)
	canvas.call("_update_drag", destination)
	canvas.call("_finish_primary_action", destination)


static func _local_point(canvas: LevelEditorCanvas, point: Vector2) -> Vector2:
	return canvas.call("_logical_point_to_local", point, canvas.call("_canvas_view_rect"))
