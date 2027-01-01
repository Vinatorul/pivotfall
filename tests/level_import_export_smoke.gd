extends SceneTree

const EDITOR_SCENE := preload("res://scenes/level_editor.tscn")
const LEVEL_STORAGE := preload(
	"res://scripts/levels/level_storage.gd"
)
const LEVEL_DATA_CODEC := preload(
	"res://scripts/levels/level_data_codec.gd"
)

class WebCanvasStub:
	extends RefCounted
	var bounds := {"left": 0.0, "top": 0.0, "width": 960.0, "height": 540.0}

	func getBoundingClientRect() -> Dictionary:
		return bounds


var failures: Array[String] = []
var temporary_level_ids: Array[String] = []
var queued_import_result: Dictionary = {}
var exported_files: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run")


func _finalize() -> void:
	_cleanup_temporary_levels()


func _run() -> void:
	var editor := EDITOR_SCENE.instantiate() as LevelEditor
	root.add_child(editor)
	current_scene = editor
	await process_frame

	_expect(
		is_instance_valid(editor.import_button)
		and is_instance_valid(editor.export_button)
		and is_instance_valid(editor.file_transfer)
		and not editor.problems.bbcode_enabled,
		"Editor did not expose Import, Export, and file transfer controls."
	)
	_expect(
		editor.file_transfer.configure_for_tests(
			_fake_export,
			_fake_import
		),
		"Debug build rejected the file-transfer test seam."
	)

	await _test_export(editor)
	await _test_invalid_imports(editor)
	await _test_new_import(editor)
	await _test_gate_in_lift_path(editor)
	await _test_dirty_and_conflicting_import(editor)
	await _test_transport_results(editor)
	await _test_web_import_overlay()

	editor.queue_free()
	await editor.tree_exited
	_finish()


func _test_web_import_overlay() -> void:
	var transfer := LevelFileTransfer.new()
	root.add_child(transfer)
	var canvas := WebCanvasStub.new()
	transfer._web_file_input = {"style": {}}
	transfer._web_canvas = canvas
	transfer.configure_web_import_hit_rect(Rect2(100, 80, 90, 30), Vector2(960, 540))
	transfer.set_web_import_overlay_visible(true)
	_expect(
		transfer._web_file_input.style.left == "100.000000px",
		"Web import overlay did not follow its configured button."
	)
	transfer._on_web_window_resized([])
	_expect(
		transfer._web_file_input.style.display == "none",
		"Resize left the old browser import position active during layout."
	)
	canvas.bounds = {"left": 12.0, "top": 20.0, "width": 1920.0, "height": 1200.0}
	await process_frame
	var style: Dictionary = transfer._web_file_input.style
	_expect(
		style.left == "212.000000px" and style.top == "240.000000px"
		and style.width == "180.000000px" and style.height == "60.000000px",
		"Browser resize misplaced the import overlay in the letterboxed canvas."
	)
	await _test_web_import_overlay_visibility(transfer, canvas)
	transfer.free()


func _test_web_import_overlay_visibility(
	transfer: LevelFileTransfer,
	canvas: WebCanvasStub
) -> void:
	transfer.set_web_import_overlay_visible(false)
	_expect(
		transfer._web_file_input.style.display == "none",
		"Closed file panel left an active browser import overlay."
	)
	transfer.configure_web_import_hit_rect(Rect2(240, 100, 90, 30), Vector2(960, 540))
	transfer.set_web_import_overlay_visible(true)
	_expect(
		transfer._web_file_input.style.display == "block"
		and transfer._web_file_input.style.left == "492.000000px",
		"Reopened file panel retained the previous import position."
	)
	transfer.configure_web_import_hit_rect(Rect2(), Vector2(960, 540))
	await transfer._on_web_window_resized([])
	_expect(
		transfer._web_file_input.style.display == "none",
		"Empty import rect retained a stale clickable browser overlay."
	)
	transfer.configure_web_import_hit_rect(Rect2(100, 80, 90, 30), Vector2(960, 540))
	transfer.set_web_import_overlay_visible(true)
	canvas.bounds.width = 0.0
	await transfer._on_web_window_resized([])
	_expect(
		transfer._web_file_input.style.display == "none",
		"Hidden browser canvas retained a clickable import overlay."
	)


func _test_export(editor: LevelEditor) -> void:
	var level_id := _new_level_id("export")
	var data := _make_level(level_id, "SHARED EXPORT")
	editor.draft.replace(data, false)
	var history_before := editor.draft.can_undo()
	exported_files.clear()

	editor.export_button.pressed.emit()
	_expect(
		exported_files.size() == 1,
		"Export button did not invoke the configured transfer."
	)
	if exported_files.size() == 1:
		var exported := exported_files[0]
		var decoded: Dictionary = LEVEL_DATA_CODEC.decode_text(
			(exported["bytes"] as PackedByteArray).get_string_from_utf8()
		)
		_expect(
			exported["file_name"] == "%s.json" % level_id
			and exported["mime_type"] == "application/json"
			and bool(decoded.get("ok", false))
			and decoded["data"] == data,
			"Export did not produce the canonical current level JSON."
		)
		_expect(
			_has_object_type(decoded.get("data", {}), "pressure_plate"),
			"Pressure plate disappeared from exported canonical JSON."
		)
	_expect(
		editor.draft.is_dirty()
		and editor.draft.can_undo() == history_before
		and not bool(
			LEVEL_STORAGE.user_level_exists(level_id).get(
				"data",
				false
			)
		),
		"Export saved or altered the current draft."
	)

	var invalid_data := data.duplicate(true)
	invalid_data["level_id"] = "INVALID ID"
	editor.draft.replace(invalid_data, false)
	exported_files.clear()
	editor.call("_request_export_level")
	_expect(
		exported_files.is_empty()
		and editor.notice_is_error
		and "Экспорт не выполнен" in editor.notice_text,
		"Invalid draft was exported or did not report an error."
	)


func _test_invalid_imports(editor: LevelEditor) -> void:
	var baseline := _make_level(
		_new_level_id("baseline"),
		"IMPORT BASELINE"
	)
	editor.draft.replace(baseline, true)
	var snapshot := editor.draft.to_dictionary()

	queued_import_result = {
		"ok": true,
		"file_name": "broken.json",
		"bytes": "{broken".to_utf8_buffer(),
	}
	editor.import_button.pressed.emit()
	_expect(
		editor.draft.to_dictionary() == snapshot
		and editor.pending_import_data.is_empty()
		and editor.notice_is_error
		and "Invalid level JSON" in editor.notice_text,
		"Malformed imported JSON mutated the editor."
	)

	var oversized := PackedByteArray()
	oversized.resize(LEVEL_DATA_CODEC.MAX_FILE_BYTES + 1)
	queued_import_result = {
		"ok": true,
		"file_name": "oversized.json",
		"bytes": oversized,
	}
	editor.import_button.pressed.emit()
	_expect(
		editor.draft.to_dictionary() == snapshot
		and editor.pending_import_data.is_empty()
		and "%d КБ" % int(
			LEVEL_DATA_CODEC.MAX_FILE_BYTES / 1024
		) in editor.notice_text,
		"Oversized imported JSON was accepted or changed the draft."
	)


func _test_new_import(editor: LevelEditor) -> void:
	var level_id := _new_level_id("new_import")
	var data := _make_level(level_id, "FRIEND LEVEL")
	var lift := {"id": "lift", "type": "vertical_platform", "position": [360, 280]}
	lift["travel_direction"] = "right"
	data["objects"].append(lift)
	var shared_file_name := "friend_[color=red]level.json"
	queued_import_result = _import_result(data, shared_file_name)
	editor.import_button.pressed.emit()

	var stored: Dictionary = LEVEL_STORAGE.load_user_level(level_id)
	_expect(
		bool(stored.get("ok", false))
		and stored["data"] == data
		and editor.draft.to_dictionary() == data
		and not editor.draft.is_dirty()
		and editor.source_label == "USER"
		and editor.loaded_user_level_id == level_id
		and shared_file_name in editor.notice_text,
		(
			"Valid imported level was not stored and opened as a clean draft: "
			+ "%s / %s" % [stored.get("errors", []), editor.notice_text]
		)
	)
	_expect(
		_selected_load_id(editor) == level_id
		and not _has_auxiliary_storage_files(level_id),
		"Imported level was not selected cleanly in Load."
	)


func _test_gate_in_lift_path(editor: LevelEditor) -> void:
	var level_id := _new_level_id("lift")
	var data := _make_level(level_id, "LIFT AND GATE")
	var lift := {"id": "shared_lift", "type": "vertical_platform", "position": [750, 230]}
	data["objects"].append(lift)
	queued_import_result = _import_result(data, "lift.json")
	editor.import_button.pressed.emit()
	var stored := LEVEL_STORAGE.load_user_level(level_id)
	_expect(
		(
			stored.get("data") == data
			and "shared_lift" in editor.problems.text
			and "clearance corridor overlaps toggle_wall 'shared_gate'" in editor.problems.text
			and not editor.save_button.disabled
			and not editor.export_button.disabled
			and not editor.test_button.disabled
		),
		"Gate in the lift corridor should warn without blocking the editor."
	)
	exported_files.clear()
	editor.export_button.pressed.emit()
	_expect(exported_files.size() == 1, "Gate clearance warning blocked export.")
	editor.test_button.pressed.emit()
	await process_frame
	var runtime := editor.playtest_runtime as LevelRuntimeArena
	_expect(
		is_instance_valid(runtime) and runtime.level_loaded,
		"Gate clearance warning blocked playtest."
	)
	editor.call("_stop_playtest")


func _test_dirty_and_conflicting_import(editor: LevelEditor) -> void:
	var level_id := _new_level_id("conflict")
	var old_data := _make_level(level_id, "OLD LEVEL")
	var new_data := _make_level(level_id, "NEW LEVEL")
	var fixture_result: Dictionary = LEVEL_STORAGE.save_user_level(old_data)
	_expect(
		bool(fixture_result.get("ok", false)),
		"Could not create the import collision fixture: %s"
		% [fixture_result.get("errors", [])]
	)

	editor.draft.set_root_value("title", "UNSAVED LOCAL DRAFT")
	var dirty_snapshot := editor.draft.to_dictionary()
	queued_import_result = _import_result(new_data, "replacement.json")
	editor.import_button.pressed.emit()
	var stored_before: Dictionary = LEVEL_STORAGE.load_user_level(level_id)
	_expect(
		editor.discard_dialog.visible
		and editor.pending_destructive_action == "import"
		and editor.pending_import_data == new_data
		and "черновик" in editor.discard_dialog.dialog_text
		and "будет заменён" in editor.discard_dialog.dialog_text
		and stored_before["data"]["title"] == "OLD LEVEL",
		"Dirty/conflicting import did not wait for combined confirmation."
	)

	editor.discard_dialog.hide()
	editor.discard_dialog.canceled.emit()
	var stored_after_cancel: Dictionary = LEVEL_STORAGE.load_user_level(
		level_id
	)
	_expect(
		editor.draft.to_dictionary() == dirty_snapshot
		and editor.pending_destructive_action.is_empty()
		and editor.pending_import_data.is_empty()
		and stored_after_cancel["data"]["title"] == "OLD LEVEL",
		"Cancelling import changed the draft, pending state, or old file."
	)

	queued_import_result = _import_result(new_data, "replacement.json")
	editor.import_button.pressed.emit()
	editor.discard_dialog.hide()
	editor.call("_on_discard_confirmed")
	var stored_after_confirm: Dictionary = LEVEL_STORAGE.load_user_level(
		level_id
	)
	_expect(
		bool(stored_after_confirm.get("ok", false))
		and stored_after_confirm["data"]["title"] == "NEW LEVEL"
		and editor.draft.to_dictionary() == new_data
		and not editor.draft.is_dirty()
		and editor.pending_import_data.is_empty()
		and not _has_auxiliary_storage_files(level_id),
		"Confirmed import did not atomically replace and open the level."
	)


func _test_transport_results(editor: LevelEditor) -> void:
	var snapshot := editor.draft.to_dictionary()
	var notice_before := editor.notice_text
	queued_import_result = {"ok": true, "cancelled": true}
	editor.import_button.pressed.emit()
	_expect(
		editor.draft.to_dictionary() == snapshot
		and editor.notice_text == notice_before,
		"Cancelling the browser picker changed editor state."
	)

	queued_import_result = {
		"ok": false,
		"error": "browser read failed",
	}
	editor.import_button.pressed.emit()
	_expect(
		editor.draft.to_dictionary() == snapshot
		and editor.notice_is_error
		and "browser read failed" in editor.notice_text,
		"File-transfer failure was not surfaced without mutation."
	)


func _fake_export(
	file_name: String,
	bytes: PackedByteArray,
	mime_type: String
) -> Dictionary:
	exported_files.append(
		{
			"file_name": file_name,
			"bytes": bytes.duplicate(),
			"mime_type": mime_type,
		}
	)
	return {"ok": true}


func _fake_import() -> Dictionary:
	return queued_import_result.duplicate(true)


func _import_result(data: Dictionary, file_name: String) -> Dictionary:
	var encoded: Dictionary = LEVEL_DATA_CODEC.encode(data)
	if not bool(encoded.get("ok", false)):
		return {
			"ok": false,
			"error": "Could not encode import fixture.",
		}
	return {
		"ok": true,
		"file_name": file_name,
		"bytes": str(encoded["text"]).to_utf8_buffer(),
	}


func _make_level(level_id: String, title: String) -> Dictionary:
	var result: Dictionary = LEVEL_STORAGE.make_default_level(level_id)
	if not bool(result.get("ok", false)):
		failures.append("Could not create level fixture '%s'." % level_id)
		return {}
	var data: Dictionary = result["data"]
	data["title"] = title
	_append_shared_pressure_fixture(data)
	data["objects"].append(
		{
			"id": "shared_spikes",
			"type": "spike_trap",
			"rect": [420, 476, 120, 20],
		}
	)
	var normalized: Dictionary = LEVEL_DATA_CODEC.encode(data)
	if not bool(normalized.get("ok", false)):
		failures.append("Could not normalize level fixture '%s'." % level_id)
		return data
	return normalized["data"]


func _append_shared_pressure_fixture(data: Dictionary) -> void:
	var gate := {
		"id": "shared_gate",
		"type": "toggle_wall",
		"rect": [740, 300, 20, 100],
		"starts_active": false,
	}
	var bridge := {
		"id": "shared_bridge",
		"type": "toggle_platform",
		"rect": [600, 436, 120, 20],
		"starts_active": false,
	}
	var plate := {
		"id": "shared_plate",
		"type": "pressure_plate",
		"rect": [420, 436, 80, 20],
		"target_ids": ["shared_bridge", "shared_gate"],
		"active_while_pressed": true,
	}
	data["objects"].append_array([gate, bridge, plate])


func _has_object_type(data: Dictionary, object_type: String) -> bool:
	for object: Dictionary in data.get("objects", []):
		if object.get("type", "") == object_type:
			return true
	return false


func _new_level_id(kind: String) -> String:
	var level_id := "share_%s_%d" % [kind, Time.get_ticks_usec()]
	temporary_level_ids.append(level_id)
	return level_id


func _selected_load_id(editor: LevelEditor) -> String:
	var selected := editor.load_options.selected
	if selected < 0 or selected >= editor.load_entries.size():
		return ""
	return str(editor.load_entries[selected].get("id", ""))


func _has_auxiliary_storage_files(level_id: String) -> bool:
	var directory := DirAccess.open("user://levels")
	if not is_instance_valid(directory):
		return false
	directory.include_hidden = true
	for file_name: String in directory.get_files():
		if file_name.begins_with(".level_editor.%s." % level_id):
			return true
	return false


func _cleanup_temporary_levels() -> void:
	var directory := DirAccess.open("user://levels")
	if is_instance_valid(directory):
		directory.include_hidden = true
	for level_id: String in temporary_level_ids:
		var target := ProjectSettings.globalize_path(
			"user://levels/%s.json" % level_id
		)
		if FileAccess.file_exists(target):
			DirAccess.remove_absolute(target)
		if not is_instance_valid(directory):
			continue
		for file_name: String in directory.get_files():
			if file_name.begins_with(".level_editor.%s." % level_id):
				DirAccess.remove_absolute(
					ProjectSettings.globalize_path(
						"user://levels/%s" % file_name
					)
				)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _finish() -> void:
	_cleanup_temporary_levels()
	if failures.is_empty():
		print("LEVEL_IMPORT_EXPORT_SMOKE_OK")
		quit(0)
		return
	for failure: String in failures:
		push_error(failure)
	quit(1)
