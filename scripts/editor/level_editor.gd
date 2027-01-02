class_name LevelEditor
extends Node

const LEVEL_DRAFT := preload(
	"res://scripts/editor/level_draft.gd"
)
const LEVEL_STORAGE := preload(
	"res://scripts/levels/level_storage.gd"
)
const LEVEL_DATA_CODEC := preload(
	"res://scripts/levels/level_data_codec.gd"
)
const LEVEL_DATA_VALIDATOR := preload(
	"res://scripts/levels/level_data_validator.gd"
)
const LEVEL_OBJECT_CATALOG := preload(
	"res://scripts/levels/level_object_catalog.gd"
)
const PLAYTEST_SCENE := preload(
	"res://scenes/level_runtime_arena.tscn"
)

const TOOL_SELECT := "select"
const TOOL_SOLID := LEVEL_OBJECT_CATALOG.TYPE_SOLID_RECT
const TOOL_ONE_WAY := "one_way"
const TOOL_GRATE := "grate"
const TOOL_ICE := "ice"
const TOOL_WATER := LEVEL_OBJECT_CATALOG.TYPE_WATER
const TOOL_LAVA := LEVEL_OBJECT_CATALOG.TYPE_LAVA
const SOLID_PRESETS := {
	TOOL_SOLID: {"one_way": false},
	TOOL_ONE_WAY: {"one_way": true},
	TOOL_GRATE: {"one_way": false, "shoot_through": true},
	TOOL_ICE: {"one_way": false, "ice": true},
}
const TOOL_SPIKE_TRAP := LEVEL_OBJECT_CATALOG.TYPE_SPIKE_TRAP
const TOOL_PLAYER := LEVEL_OBJECT_CATALOG.TYPE_PLAYER_SPAWN
const TOOL_DOUBLE_JUMP_PICKUP := (
	LEVEL_OBJECT_CATALOG.TYPE_DOUBLE_JUMP_PICKUP
)
const TOOL_ARMOR_PICKUP := LEVEL_OBJECT_CATALOG.TYPE_ARMOR_PICKUP
const TOOL_INVINCIBILITY_PICKUP := LEVEL_OBJECT_CATALOG.TYPE_INVINCIBILITY_PICKUP
const TOOL_SHOOTING_PICKUP := LEVEL_OBJECT_CATALOG.TYPE_SHOOTING_PICKUP
const DEFAULT_PICKUP_SECONDS := 5.0
const TOOL_PATROL := LEVEL_OBJECT_CATALOG.TYPE_PATROL_ENEMY
const TOOL_SHOVE := LEVEL_OBJECT_CATALOG.TYPE_SHOVE_ENEMY
const TOOL_SHOOTER := LEVEL_OBJECT_CATALOG.TYPE_SHOOTER_ENEMY
const TOOL_CATAPULT := LEVEL_OBJECT_CATALOG.TYPE_CATAPULT_PLATFORM
const TOOL_LIFT := LEVEL_OBJECT_CATALOG.TYPE_VERTICAL_PLATFORM
const TOOL_PISTON := LEVEL_OBJECT_CATALOG.TYPE_PISTON
const TOOL_TOGGLE := LEVEL_OBJECT_CATALOG.TYPE_TOGGLE_PLATFORM
const TOOL_WALL := LEVEL_OBJECT_CATALOG.TYPE_TOGGLE_WALL
const TOOL_HINGE := LEVEL_OBJECT_CATALOG.TYPE_HINGE
const TOOL_PRESSURE_PLATE := LEVEL_OBJECT_CATALOG.TYPE_PRESSURE_PLATE

const LIFT_DIRECTION_LABELS := {"down": "ВНИЗ", "left": "ВЛЕВО", "right": "ВПРАВО", "up": "ВВЕРХ"}
const SETTING_LABELS := {
	"patrol_speed": "ПАТРУЛЬ",
	"detection_range": "РАДИУС",
	"vertical_detection_tolerance": "ДОПУСК Y",
	"telegraph_time": "ЗАМАХ, С",
	"lunge_speed": "СКОРОСТЬ",
	"lunge_time": "РЫВОК, С",
	"recovery_time": "ОТДЫХ, С",
	"shove_horizontal_impulse": "ТОЛЧОК X",
	"shove_vertical_impulse": "ТОЛЧОК Y",
	"line_length": "ДАЛЬНОСТЬ",
	"aim_time": "ПРИЦЕЛ",
	"aim_lock_time": "ФИКСАЦИЯ, С",
	"cooldown_time": "ПЕРЕЗАРЯДКА, С",
	"muzzle_flash_time": "ВСПЫШКА, С",
	"launch_impulse": "БРОСОК",
	"swing_angle_degrees": "УГОЛ, °",
	"warning_time": "СИГНАЛ, С",
	"swing_out_time": "ВЗМАХ, С",
	"swing_hold_time": "ПАУЗА, С",
	"return_time": "ВОЗВРАТ, С",
	"clearance_time": "ОЖИДАНИЕ, С",
	"clearance_attempts": "ПОПЫТКИ",
	"clearance_impulse": "СДВИГ",
}

var linking_hinge_id := ""
var linking_pressure_plate_id := ""
var linking_target_id := ""

@onready var editor_view: Control = $EditorView
@onready var discard_dialog: ConfirmationDialog = $DiscardDialog
@onready var file_transfer: LevelFileTransfer = $LevelFileTransfer
@onready var playtest_host: Node2D = $PlaytestHost
@onready var playtest_overlay: CanvasLayer = $PlaytestOverlay
@onready var return_button: Button = $PlaytestOverlay/ReturnButton

@onready var canvas: LevelEditorCanvas = $EditorView/EditorCanvas
@onready var dirty_label: Label = $EditorView/Toolbar/DirtyLabel
@onready var exit_button: Button = $EditorView/Toolbar/ExitButton
@onready var undo_button: Button = $EditorView/Toolbar/UndoButton
@onready var redo_button: Button = $EditorView/Toolbar/RedoButton
@onready var test_button: Button = $EditorView/Toolbar/TestButton

@onready var select_button: Button = (
	$EditorView/PalettePanel/SelectButton
)
@onready var tool_scroll: ScrollContainer = (
	$EditorView/PalettePanel/ToolScroll
)
@onready var solid_button: Button = (
	$EditorView/PalettePanel/ToolScroll/ToolList/SolidButton
)
@onready var one_way_button: Button = $EditorView/PalettePanel/ToolScroll/ToolList/OneWayButton
@onready var grate_button: Button = $EditorView/PalettePanel/ToolScroll/ToolList/GrateButton
@onready var ice_button: Button = $EditorView/PalettePanel/ToolScroll/ToolList/IceButton
@onready var water_button: Button = $EditorView/PalettePanel/ToolScroll/ToolList/WaterButton
@onready var lava_button: Button = $EditorView/PalettePanel/ToolScroll/ToolList/LavaButton
@onready var spike_button: Button = (
	$EditorView/PalettePanel/ToolScroll/ToolList/SpikeButton
)
@onready var player_button: Button = (
	$EditorView/PalettePanel/ToolScroll/ToolList/PlayerButton
)
@onready var double_jump_button: Button = (
	$EditorView/PalettePanel/ToolScroll/ToolList/DoubleJumpButton
)
@onready var patrol_button: Button = (
	$EditorView/PalettePanel/ToolScroll/ToolList/PatrolButton
)
@onready var shove_button: Button = (
	$EditorView/PalettePanel/ToolScroll/ToolList/ShoveButton
)
@onready var shooter_button: Button = (
	$EditorView/PalettePanel/ToolScroll/ToolList/ShooterButton
)
@onready var toggle_button: Button = (
	$EditorView/PalettePanel/ToolScroll/ToolList/ToggleButton
)
@onready var wall_button: Button = (
	$EditorView/PalettePanel/ToolScroll/ToolList/WallButton
)
@onready var catapult_button: Button = (
	$EditorView/PalettePanel/ToolScroll/ToolList/CatapultButton
)
@onready var lift_button: Button = (
	$EditorView/PalettePanel/ToolScroll/ToolList/LiftButton
)
@onready var piston_button: Button = $EditorView/PalettePanel/ToolScroll/ToolList/PistonButton
@onready var hinge_button: Button = (
	$EditorView/PalettePanel/ToolScroll/ToolList/HingeButton
)
@onready var pressure_plate_button: Button = (
	$EditorView/PalettePanel/ToolScroll/ToolList/PressurePlateButton
)
@onready var duplicate_button: Button = (
	$EditorView/PalettePanel/DuplicateButton
)
@onready var delete_button: Button = (
	$EditorView/PalettePanel/DeleteButton
)

@onready var level_id_edit: LineEdit = (
	$EditorView/PanelHost/SettingsPanel/LevelIdEdit
)
@onready var title_edit: LineEdit = (
	$EditorView/PanelHost/SettingsPanel/TitleEdit
)
@onready var objective_edit: LineEdit = (
	$EditorView/PanelHost/SettingsPanel/ObjectiveEdit
)
@onready var validation_chip: Button = (
	$EditorView/ValidationChip
)
@onready var problems: RichTextLabel = (
	$EditorView/PanelHost/ProblemsPanel/Problems
)

@onready var load_options: OptionButton = (
	$EditorView/PanelHost/FilePanel/LoadOptions
)
@onready var new_button: Button = $EditorView/PanelHost/FilePanel/NewButton
@onready var load_button: Button = $EditorView/PanelHost/FilePanel/LoadButton
@onready var save_button: Button = $EditorView/Toolbar/SaveButton
@onready var import_button: Button = (
	$EditorView/PanelHost/FilePanel/ImportButton
)
@onready var export_button: Button = (
	$EditorView/PanelHost/FilePanel/ExportButton
)
@onready var inspector_title: Label = (
	$EditorView/InspectorPanel/InspectorTitle
)
@onready var properties: VBoxContainer = (
	$EditorView/InspectorPanel/PropertiesScroll/Properties
)
@onready var inspector_hint: Label = (
	$EditorView/InspectorPanel/HintScroll/InspectorHint
)

@onready var file_button: Button = $EditorView/Toolbar/FileButton
@onready var settings_button: Button = $EditorView/Toolbar/SettingsButton
@onready var help_button: Button = $EditorView/Toolbar/HelpButton
@onready var inspector_button: Button = $EditorView/PalettePanel/InspectorButton
@onready var inspector_panel: Control = $EditorView/InspectorPanel
@onready var panel_host: Control = $EditorView/PanelHost
@onready var file_panel: Control = $EditorView/PanelHost/FilePanel
@onready var settings_panel: Control = $EditorView/PanelHost/SettingsPanel
@onready var help_panel: Control = $EditorView/PanelHost/HelpPanel
@onready var problems_panel: Control = $EditorView/PanelHost/ProblemsPanel
@onready var clear_message_edit: LineEdit = $EditorView/PanelHost/SettingsPanel/ClearMessageEdit
@onready var _tool_buttons: Dictionary[String, Button] = {
	TOOL_SELECT: select_button,
	TOOL_SOLID: solid_button,
	TOOL_ONE_WAY: one_way_button,
	TOOL_GRATE: grate_button,
	TOOL_ICE: ice_button,
	TOOL_WATER: water_button,
	TOOL_LAVA: lava_button,
	TOOL_SPIKE_TRAP: spike_button,
	TOOL_PLAYER: player_button,
	TOOL_DOUBLE_JUMP_PICKUP: double_jump_button,
	TOOL_ARMOR_PICKUP: $EditorView/PalettePanel/ToolScroll/ToolList/ArmorButton,
	TOOL_INVINCIBILITY_PICKUP: $EditorView/PalettePanel/ToolScroll/ToolList/InvincibilityButton,
	TOOL_SHOOTING_PICKUP: $EditorView/PalettePanel/ToolScroll/ToolList/ShootingButton,
	TOOL_PATROL: patrol_button,
	TOOL_SHOVE: shove_button,
	TOOL_SHOOTER: shooter_button,
	TOOL_TOGGLE: toggle_button,
	TOOL_WALL: wall_button,
	TOOL_CATAPULT: catapult_button,
	TOOL_LIFT: lift_button,
	TOOL_PISTON: piston_button,
	TOOL_HINGE: hinge_button,
	TOOL_PRESSURE_PLATE: pressure_plate_button,
}

var draft: LevelDraft = LEVEL_DRAFT.new()
var selected_id := ""
var active_tool := TOOL_SELECT
var validation_result: Dictionary = {}
var load_entries: Array[Dictionary] = []
var playtest_runtime: LevelRuntimeArena
var playtest_snapshot_json := ""
var playtest_generation := 0
var playtest_transitioning := false
var source_label := "ПРИМЕР"
var notice_text := ""
var notice_is_error := false
var syncing_ui := false
var pending_destructive_action := ""
var pending_load_index := -1
var pending_save_level_id := ""
var pending_import_data: Dictionary = {}
var pending_import_file_name := ""
var loaded_user_level_id := ""


func _connect_panels() -> void:
	file_button.pressed.connect(_toggle_panel.bind(file_panel))
	settings_button.pressed.connect(_toggle_panel.bind(settings_panel))
	help_button.pressed.connect(_toggle_panel.bind(help_panel))
	validation_chip.pressed.connect(_toggle_panel.bind(problems_panel))
	inspector_button.pressed.connect(_toggle_inspector)
	$EditorView/InspectorPanel/CloseButton.pressed.connect(_toggle_inspector)
	$EditorView/InspectorPanel/DetailsButton.toggled.connect(_toggle_inspector_details)
	for panel: Control in [file_panel, settings_panel, help_panel, problems_panel]:
		panel.get_node("CloseButton").pressed.connect(_close_panel)
	for panel: Control in [file_panel, settings_panel]:
		panel.get_node("NoticeButton").pressed.connect(_toggle_panel.bind(problems_panel))
	editor_view.resized.connect(_on_workspace_resized)
	_connect_library_panel()
	_layout_workspace()


func _connect_library_panel() -> void:
	load_options.item_selected.connect(_refresh_library_selection.unbind(1))
	load_options.get_popup().about_to_popup.connect(
		file_transfer.set_web_import_overlay_visible.bind(false)
	)
	load_options.get_popup().popup_hide.connect(_sync_web_import_overlay.call_deferred)
	import_button.item_rect_changed.connect(_sync_web_import_overlay)
	discard_dialog.visibility_changed.connect(_sync_web_import_overlay)
	for dialog: Window in [file_transfer._import_dialog, file_transfer._export_dialog]:
		dialog.visibility_changed.connect(_sync_web_import_overlay)


func _toggle_panel(panel: Control) -> void:
	if _dialog_is_open() or is_instance_valid(playtest_runtime):
		return
	var was_visible := panel.is_visible_in_tree()
	_close_panel()
	if was_visible:
		return
	canvas.cancel_drag()
	editor_view.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	panel_host.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED
	panel_host.show()
	panel.show()
	panel.focus_mode = Control.FOCUS_ALL
	panel.grab_focus()
	_sync_web_import_overlay()


func _close_panel() -> void:
	_commit_all_metadata()
	for panel: Control in [file_panel, settings_panel, help_panel, problems_panel]:
		panel.hide()
	panel_host.hide()
	_sync_web_import_overlay()
	editor_view.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	canvas.grab_focus()


func _toggle_inspector() -> void:
	if selected_id.is_empty() or canvas.is_drag_active():
		return
	_release_text_focus()
	inspector_panel.visible = not inspector_panel.visible
	_layout_workspace()
	canvas.grab_focus()


func _toggle_inspector_details(show_details: bool) -> void:
	$EditorView/InspectorPanel/Details.visible = show_details
	$EditorView/InspectorPanel/HintScroll.visible = not show_details


func _handle_panel_escape(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed or event.echo:
		return false
	if _event_key(event) != KEY_ESCAPE or not editor_view.visible or _dialog_is_open():
		return false
	if panel_host.visible:
		_close_panel()
	elif canvas.is_drag_active():
		canvas.cancel_drag()
	elif _is_linking():
		_cancel_linking()
	elif inspector_panel.visible:
		_toggle_inspector()
	elif _text_field_has_focus():
		_release_text_focus()
	else:
		return false
	get_viewport().set_input_as_handled()
	return true


func _dialog_is_open() -> bool:
	return (
		discard_dialog.visible
		or load_options.get_popup().visible
		or file_transfer._import_dialog.visible
		or file_transfer._export_dialog.visible
	)


func _sync_web_import_overlay() -> void:
	if not is_node_ready():
		return
	file_transfer.set_web_import_overlay_visible(
		file_panel.is_visible_in_tree() and not _dialog_is_open()
		and not is_instance_valid(playtest_runtime) and not playtest_transitioning
	)
	file_transfer.configure_web_import_hit_rect(
		import_button.get_global_rect(), get_viewport().get_visible_rect().size
	)


func _on_workspace_resized() -> void:
	if not is_node_ready():
		return
	canvas.cancel_drag()
	_layout_workspace()


func _layout_workspace() -> void:
	var view_size := editor_view.size
	var palette: Control = $EditorView/PalettePanel
	palette.size.y = view_size.y - 86.0
	$EditorView/Toolbar.size.x = view_size.x - 16.0
	canvas.size = Vector2(view_size.x - 168.0, view_size.y - 86.0)
	inspector_panel.position.x = view_size.x - 256.0
	inspector_panel.size.y = palette.size.y
	if inspector_panel.visible:
		canvas.size.x -= 256.0
	validation_chip.position.y = view_size.y - 30.0
	validation_chip.size.x = view_size.x - 16.0
	tool_scroll.size.y = palette.size.y - (138.0 if inspector_button.visible else 68.0)
	inspector_button.position.y = palette.size.y - 72.0
	duplicate_button.position.y = palette.size.y - 38.0
	delete_button.position.y = palette.size.y - 38.0
	for panel: Control in [file_panel, settings_panel, help_panel, problems_panel]:
		panel.position = (view_size - panel.size) * 0.5
	_sync_web_import_overlay()


func _refresh_selection_controls(empty: bool) -> void:
	inspector_button.visible = not empty
	duplicate_button.visible = not empty
	delete_button.visible = not empty
	if empty:
		inspector_panel.hide()
	_layout_workspace()


func _refresh_blocked_tooltips(is_valid: bool) -> void:
	var reason := "Исправьте ошибки уровня:\n" + _first_error(validation_result)
	save_button.tooltip_text = "Сохранить — Cmd/Ctrl+S" if is_valid else reason
	test_button.tooltip_text = "Запустить тест — F5" if is_valid else reason
	export_button.tooltip_text = "Экспортировать JSON" if is_valid else reason


func _refresh_library_selection() -> void:
	var index := load_options.selected
	var text := "Выберите уровень из библиотеки."
	if index >= 0 and index < load_options.item_count:
		text = load_options.get_item_text(index)
		load_options.tooltip_text = text
	$EditorView/PanelHost/FilePanel/SelectedLevel.text = text
	for item in load_options.item_count:
		if not load_options.is_item_disabled(item):
			load_options.set_item_tooltip(item, load_options.get_item_text(item))


func _ready() -> void:
	return_button.text = "В редактор · Esc"
	file_transfer.max_import_bytes = LEVEL_DATA_CODEC.MAX_FILE_BYTES
	_connect_panels()
	_connect_ui()
	draft.changed.connect(_on_draft_changed)
	_set_debug_selector_suppressed(true)
	var storage_notice := _refresh_load_options()

	var loaded: Dictionary = LEVEL_STORAGE.load_builtin_arena_01()
	if bool(loaded.get("ok", false)):
		source_label = "ПРИМЕР"
		draft.replace(loaded["data"], true)
		_set_notice(
			_append_storage_notice(
				"Загружен встроенный пример Arena 01.",
				storage_notice
			),
			not storage_notice.is_empty()
		)
	else:
		source_label = "НОВЫЙ"
		var id_result: Dictionary = (
			LEVEL_STORAGE.next_available_level_id("my_arena")
		)
		var fallback_id := (
			str(id_result["data"])
			if bool(id_result.get("ok", false))
			else "my_arena"
		)
		var default_result: Dictionary = (
			LEVEL_STORAGE.make_default_level(fallback_id)
		)
		if bool(default_result.get("ok", false)):
			draft.replace(default_result["data"], false)
			_set_notice(
				_append_storage_notice(
					"Не удалось открыть пример; создан новый уровень.",
					storage_notice
				),
				true
			)

	_set_tool(TOOL_SELECT)
	_sync_web_import_overlay()


func _exit_tree() -> void:
	_set_debug_selector_suppressed(false)


func _input(event: InputEvent) -> void:
	if _handle_panel_escape(event):
		return
	if is_instance_valid(playtest_runtime) and playtest_runtime.is_local_pause_open():
		return
	var key_event := event as InputEventKey
	if (
		(
			is_instance_valid(playtest_runtime)
			or playtest_transitioning
		)
		and is_instance_valid(key_event)
		and key_event.pressed
		and not key_event.echo
		and _event_key(key_event) == KEY_ESCAPE
	):
		_stop_playtest()
		get_viewport().set_input_as_handled()


func _unhandled_key_input(event: InputEvent) -> void:
	var key_event := event as InputEventKey
	if (
		not is_instance_valid(key_event)
		or not key_event.pressed
		or key_event.echo
		or is_instance_valid(playtest_runtime)
		or playtest_transitioning
	):
		return

	if _dialog_is_open():
		return
	var key := _event_key(key_event)
	if key == KEY_F5:
		_start_playtest()
		get_viewport().set_input_as_handled()
		return

	if key == KEY_ESCAPE and _is_linking():
		_cancel_linking()
		get_viewport().set_input_as_handled()
		return

	if _text_field_has_focus():
		return

	var command_pressed := key_event.ctrl_pressed or key_event.meta_pressed
	if command_pressed:
		if panel_host.visible and key not in [KEY_S, KEY_N, KEY_O]:
			return
		if key == KEY_Z and key_event.shift_pressed:
			_redo()
		elif key == KEY_Z:
			_undo()
		elif key == KEY_Y:
			_redo()
		elif key == KEY_D:
			_duplicate_selected()
		elif key == KEY_S:
			_save_level()
		elif key == KEY_N:
			_new_level()
		elif key == KEY_O:
			_load_selected_level()
		else:
			return
		get_viewport().set_input_as_handled()
		return

	if panel_host.visible:
		return
	match key:
		KEY_Q:
			_set_tool(TOOL_SELECT)
		KEY_1:
			_set_tool(TOOL_SOLID)
		KEY_U:
			_set_tool(TOOL_ONE_WAY)
		KEY_G:
			_set_tool(TOOL_GRATE)
		KEY_I:
			_set_tool(TOOL_ICE)
		KEY_W:
			_set_tool(TOOL_WATER)
		KEY_L:
			_set_tool(TOOL_LAVA)
		KEY_K:
			_set_tool(TOOL_SPIKE_TRAP)
		KEY_2:
			_set_tool(TOOL_PLAYER)
		KEY_J:
			_set_tool(TOOL_DOUBLE_JUMP_PICKUP)
		KEY_A:
			_set_tool(TOOL_ARMOR_PICKUP)
		KEY_V:
			_set_tool(TOOL_INVINCIBILITY_PICKUP)
		KEY_F:
			_set_tool(TOOL_SHOOTING_PICKUP)
		KEY_3:
			_set_tool(TOOL_PATROL)
		KEY_4:
			_set_tool(TOOL_TOGGLE)
		KEY_5:
			_set_tool(TOOL_HINGE)
		KEY_6:
			_set_tool(TOOL_SHOVE)
		KEY_7:
			_set_tool(TOOL_SHOOTER)
		KEY_8:
			_set_tool(TOOL_CATAPULT)
		KEY_9:
			_set_tool(TOOL_LIFT)
		KEY_T:
			_set_tool(TOOL_PISTON)
		KEY_0:
			_set_tool(TOOL_WALL)
		KEY_P:
			_set_tool(TOOL_PRESSURE_PLATE)
		KEY_DELETE, KEY_BACKSPACE:
			_delete_selected()
		KEY_LEFT:
			_nudge_selected(Vector2i.LEFT, key_event.shift_pressed)
		KEY_RIGHT:
			_nudge_selected(Vector2i.RIGHT, key_event.shift_pressed)
		KEY_UP:
			_nudge_selected(Vector2i.UP, key_event.shift_pressed)
		KEY_DOWN:
			_nudge_selected(Vector2i.DOWN, key_event.shift_pressed)
		KEY_ESCAPE:
			if active_tool != TOOL_SELECT:
				_set_tool(TOOL_SELECT)
			elif not selected_id.is_empty():
				_select_object("")
			else:
				_request_return_to_game()
		_:
			return

	get_viewport().set_input_as_handled()


func _connect_palette() -> void:
	var tool_group := ButtonGroup.new()
	for tool: String in _tool_buttons:
		var button := _tool_buttons[tool]
		button.button_group = tool_group
		button.pressed.connect(_set_tool.bind(tool))
	duplicate_button.pressed.connect(_duplicate_selected)
	delete_button.pressed.connect(_delete_selected)
	canvas.selection_requested.connect(_select_object)
	canvas.placement_requested.connect(_place_object)
	canvas.move_requested.connect(_move_object)
	canvas.edit_requested.connect(draft.update_object)
	canvas.nudge_requested.connect(_nudge_selected)
	canvas.link_target_requested.connect(_on_link_target_requested)
	canvas.link_cancel_requested.connect(_cancel_linking)


func _connect_ui() -> void:
	_connect_palette()
	undo_button.pressed.connect(_undo)
	redo_button.pressed.connect(_redo)
	test_button.pressed.connect(_start_playtest)
	exit_button.pressed.connect(_request_return_to_game)
	return_button.pressed.connect(_stop_playtest)

	new_button.pressed.connect(_new_level)
	load_button.pressed.connect(_load_selected_level)
	save_button.pressed.connect(_save_level)
	import_button.pressed.connect(_request_import_level)
	export_button.pressed.connect(_request_export_level)
	file_transfer.import_requested.connect(_commit_all_metadata)
	file_transfer.import_selected.connect(_on_import_file_selected)
	file_transfer.transfer_failed.connect(_on_file_transfer_failed)
	file_transfer.export_completed.connect(_on_export_completed)
	discard_dialog.confirmed.connect(_on_discard_confirmed)
	discard_dialog.canceled.connect(_clear_pending_destructive_action)

	_connect_metadata_field(level_id_edit, "level_id")
	_connect_metadata_field(title_edit, "title")
	_connect_metadata_field(objective_edit, "objective")
	_connect_metadata_field(clear_message_edit, "clear_message")
	for key: String in LEVEL_OBJECT_CATALOG.BOUNCY_BORDERS:
		_border_toggle(key).toggled.connect(draft.set_bouncy_border.bind(key))


func _border_toggle(key: String) -> CheckButton:
	return settings_panel.get_node("BouncyBorders/" + LEVEL_OBJECT_CATALOG.BOUNCY_BORDERS[key])


func _connect_metadata_field(field: LineEdit, key: String) -> void:
	field.tooltip_text = "Enter или выход из поля — применить"
	field.text_submitted.connect(
		func(_text: String) -> void:
			_commit_metadata_field(field, key)
	)
	field.focus_exited.connect(
		func() -> void:
			_commit_metadata_field(field, key)
	)


func _on_draft_changed() -> void:
	if not selected_id.is_empty() and draft.find_object(selected_id).is_empty():
		selected_id = ""
	if _is_linking():
		var source := draft.find_object(_active_link_source_id())
		var ids := LEVEL_OBJECT_CATALOG.link_target_ids(source)
		if source.is_empty() or (not linking_target_id.is_empty() and linking_target_id not in ids):
			_cancel_linking(false)

	var document := draft.to_dictionary()
	canvas.set_document(document)
	canvas.set_selected_id(selected_id)
	validation_result = LEVEL_DATA_VALIDATOR.validate_and_normalize(document)
	_sync_metadata_fields(document)
	_rebuild_inspector()
	_refresh_inspector_hint()
	_refresh_validation()
	_refresh_buttons()


func _sync_metadata_fields(document: Dictionary) -> void:
	syncing_ui = true
	if not level_id_edit.has_focus():
		level_id_edit.text = str(document.get("level_id", ""))
	if not title_edit.has_focus():
		title_edit.text = str(document.get("title", ""))
	if not objective_edit.has_focus():
		objective_edit.text = str(document.get("objective", ""))
	if not clear_message_edit.has_focus():
		clear_message_edit.text = str(document.get("clear_message", ""))
	for key: String in LEVEL_OBJECT_CATALOG.BOUNCY_BORDERS:
		_border_toggle(key).set_pressed_no_signal(document["canvas"].get(key, false))
	syncing_ui = false


func _refresh_validation() -> void:
	var errors: Array = validation_result.get("errors", [])
	var warnings: Array = validation_result.get("warnings", [])
	var messages := PackedStringArray()
	if not notice_text.is_empty():
		messages.append(notice_text)
	if not errors.is_empty():
		messages.append("Сохранение, тест и экспорт недоступны. Исправьте ошибки:")
	for error: String in errors:
		messages.append("Ошибка: %s" % error)
	for warning: String in warnings:
		messages.append("Предупреждение: %s" % warning)
	problems.text = "\n\n".join(messages)
	if problems.text.is_empty():
		problems.text = "Ошибок нет. Можно сохранить, запустить тест или экспортировать."
	_refresh_validation_status(errors, warnings)
	_refresh_panel_notices()
	_refresh_dirty_label()


func _refresh_panel_notices() -> void:
	for panel: Control in [file_panel, settings_panel]:
		var button: Button = panel.get_node("NoticeButton")
		button.text = validation_chip.text
		button.modulate = validation_chip.modulate
		button.tooltip_text = validation_chip.tooltip_text


func _refresh_validation_status(errors: Array, warnings: Array) -> void:
	var status := "Готово к тесту"
	var color := Color(0.439, 0.878, 0.816)
	if not errors.is_empty():
		status = "Ошибок: %d. Тест, сохранение и экспорт недоступны: %s" % [errors.size(), errors[0]]
		color = Color(1.0, 0.49, 0.36)
	elif not warnings.is_empty():
		status = "Готово к тесту / Предупреждений: %d" % warnings.size()
		color = Color(0.973, 0.68, 0.367)
	if notice_is_error:
		status = "Ошибка: " + notice_text.get_slice("\n", 0) + " / " + status
		color = Color(1.0, 0.49, 0.36)
	elif errors.is_empty() and not notice_text.is_empty():
		status += " / " + notice_text.get_slice("\n", 0)
	validation_chip.text = status
	validation_chip.modulate = color
	validation_chip.tooltip_text = problems.text + "\nНажмите, чтобы прочитать полностью."
	problems.modulate = Color(0.85, 0.89, 0.95)


func _refresh_dirty_label() -> void:
	dirty_label.text = "* Не сохранено" if draft.is_dirty() else "Без изменений"
	dirty_label.tooltip_text = "%s / %s" % [source_label, draft.to_dictionary().get("title", "")]
	dirty_label.modulate = (
		Color(0.973, 0.68, 0.367) if draft.is_dirty() else Color(0.439, 0.827, 0.816)
	)


func _refresh_buttons() -> void:
	var is_valid := bool(validation_result.get("ok", false))
	undo_button.disabled = not draft.can_undo()
	redo_button.disabled = not draft.can_redo()
	test_button.disabled = not is_valid
	save_button.disabled = not is_valid
	export_button.disabled = not is_valid
	_refresh_blocked_tooltips(is_valid)

	var selected := draft.find_object(selected_id)
	delete_button.disabled = selected.is_empty()
	duplicate_button.disabled = (
		selected.is_empty()
		or selected.get("type", "") == TOOL_PLAYER
	)

	_refresh_selection_controls(selected.is_empty())


func _set_tool(tool: String) -> void:
	if _is_linking():
		_cancel_linking(false)
	active_tool = tool
	var object_type := TOOL_SOLID if tool in SOLID_PRESETS else tool
	canvas.set_tool(object_type, SOLID_PRESETS.get(tool, {}))
	for key: String in _tool_buttons:
		_tool_buttons[key].set_pressed_no_signal(key == tool)
	var active_button := _palette_button_for_tool(tool)
	if is_instance_valid(active_button) and active_button != select_button:
		tool_scroll.call_deferred("ensure_control_visible", active_button)


func _palette_button_for_tool(tool: String) -> Button:
	return _tool_buttons.get(tool)


func _object_tool(object: Dictionary) -> String:
	if object.get("one_way", false):
		return TOOL_ONE_WAY
	if object.get("shoot_through", false):
		return TOOL_GRATE
	if object.get("ice", false):
		return TOOL_ICE
	return object["type"]


func _select_object(object_id: String) -> void:
	selected_id = object_id
	canvas.set_selected_id(selected_id)
	_rebuild_inspector()
	_refresh_inspector_hint()
	_refresh_buttons()


func _place_object(object_type: String, payload: Variant) -> void:
	notice_text = ""
	match object_type:
		TOOL_SOLID:
			selected_id = draft.make_unique_id("floor")
			var solid := {"id": selected_id, "type": TOOL_SOLID, "rect": payload}
			solid.merge(SOLID_PRESETS.get(active_tool, SOLID_PRESETS[TOOL_SOLID]))
			draft.add_object(solid)
		TOOL_SPIKE_TRAP, TOOL_WATER, TOOL_LAVA:
			var prefix := "spikes" if object_type == TOOL_SPIKE_TRAP else object_type
			selected_id = draft.make_unique_id(prefix)
			draft.add_object({"id": selected_id, "type": object_type, "rect": payload})
		TOOL_PLAYER:
			var existing := draft.find_first_object_of_type(TOOL_PLAYER)
			if existing.is_empty():
				var object_id := draft.make_unique_id("player_start")
				selected_id = object_id
				draft.add_object(
					{
						"id": object_id,
						"type": TOOL_PLAYER,
						"position": (payload as Array).duplicate(),
					}
				)
			else:
				selected_id = existing["id"]
				draft.update_object(
					selected_id,
					{"position": (payload as Array).duplicate()}
				)
			_set_tool(TOOL_SELECT)
		_ when object_type in LEVEL_OBJECT_CATALOG.PICKUP_TYPES:
			selected_id = draft.make_unique_id(object_type.trim_suffix("_pickup"))
			var pickup := {"id": selected_id, "type": object_type, "position": payload}
			if object_type == TOOL_INVINCIBILITY_PICKUP:
				pickup["duration_seconds"] = DEFAULT_PICKUP_SECONDS
			draft.add_object(pickup)
		TOOL_PATROL:
			var object_id := draft.make_unique_id("patrol")
			selected_id = object_id
			draft.add_object(
				{
					"id": object_id,
					"type": TOOL_PATROL,
					"position": (payload as Array).duplicate(),
					"speed": 65.0,
					"direction": 1,
				}
			)
		TOOL_SHOVE:
			var object_id := draft.make_unique_id("shove")
			selected_id = object_id
			draft.add_object(
				{
					"id": object_id,
					"type": TOOL_SHOVE,
					"position": (payload as Array).duplicate(),
					"direction": -1,
				}
			)
		TOOL_SHOOTER:
			var object_id := draft.make_unique_id("shooter")
			selected_id = object_id
			draft.add_object(
				{
					"id": object_id,
					"type": TOOL_SHOOTER,
					"position": (payload as Array).duplicate(),
				}
			)
		TOOL_TOGGLE:
			var object_id := draft.make_unique_id("bridge")
			selected_id = object_id
			draft.add_object(
				{
					"id": object_id,
					"type": TOOL_TOGGLE,
					"rect": (payload as Array).duplicate(),
					"starts_active": true,
				}
			)
		TOOL_WALL:
			var object_id := draft.make_unique_id("gate")
			selected_id = object_id
			draft.add_object(
				{
					"id": object_id,
					"type": TOOL_WALL,
					"rect": (payload as Array).duplicate(),
					"starts_active": true,
				}
			)
		TOOL_CATAPULT:
			var object_id := draft.make_unique_id("catapult")
			selected_id = object_id
			draft.add_object(
				{
					"id": object_id,
					"type": TOOL_CATAPULT,
					"position": (payload as Array).duplicate(),
				}
			)
		TOOL_LIFT, TOOL_PISTON:
			selected_id = draft.make_unique_id("lift" if object_type == TOOL_LIFT else "piston")
			draft.add_object({"id": selected_id, "type": object_type, "position": payload})
		TOOL_HINGE:
			var object_id := draft.make_unique_id("hinge")
			selected_id = object_id
			draft.add_object(
				{
					"id": object_id,
					"type": TOOL_HINGE,
					"position": (payload as Array).duplicate(),
					"target_id": "",
				}
			)
			_begin_linking(object_id)
		TOOL_PRESSURE_PLATE:
			var object_id := draft.make_unique_id("plate")
			selected_id = object_id
			draft.add_object(
				{
					"id": object_id,
					"type": TOOL_PRESSURE_PLATE,
					"rect": (payload as Array).duplicate(),
					"target_id": "",
					"active_while_pressed": true,
				}
			)
			_begin_pressure_linking(object_id)


func _move_object(object_id: String, payload: Variant) -> void:
	var object := draft.find_object(object_id)
	if object.is_empty():
		return

	selected_id = object_id
	var key := (
		"rect"
		if LEVEL_OBJECT_CATALOG.is_in_category(
			str(object.get("type", "")),
			LEVEL_OBJECT_CATALOG.Category.RECT
		)
		else "position"
	)
	draft.update_object(
		object_id,
		{key: (payload as Array).duplicate()}
	)


func _begin_linking(hinge_id: String) -> void:
	_begin_link_mode(hinge_id, TOOL_HINGE)


func _begin_pressure_linking(plate_id: String) -> void:
	_begin_link_mode(plate_id, TOOL_PRESSURE_PLATE)


func _begin_link_mode(source_id: String, source_type: String, slot := 0) -> void:
	var source := draft.find_object(source_id)
	if source.is_empty() or source.get("type", "") != source_type:
		return

	_set_tool(TOOL_SELECT)
	selected_id = source_id
	canvas.set_selected_id(selected_id)
	if _link_targets(source_type).is_empty():
		_cancel_linking(false)
		_rebuild_inspector()
		_refresh_inspector_hint()
		_set_notice(_missing_link_target_notice(source_type), true)
		return
	var ids := LEVEL_OBJECT_CATALOG.link_target_ids(source)
	linking_target_id = ids[slot] if slot < ids.size() else ""
	_set_linking_source(source_id, source_type)
	canvas.set_link_source(source_id)
	_refresh_inspector_hint()
	_set_notice(_choose_link_target_notice(source_id, source_type))


func _on_link_target_requested(target_id: String) -> void:
	var source_id := _active_link_source_id()
	if source_id.is_empty():
		return
	if target_id.is_empty():
		_set_notice("Нужен механизм: выберите его на поле.", true)
		return

	var source_type := _active_link_source_type()
	var target := draft.find_object(target_id)
	if not _is_link_target_type(source_type, str(target.get("type", ""))):
		_set_notice(_invalid_link_target_notice(source_type), true)
		return
	_set_link_target(source_id, linking_target_id, target_id)


func _cancel_linking(show_notice := true) -> void:
	if not _is_linking():
		return
	linking_hinge_id = ""
	linking_pressure_plate_id = ""
	linking_target_id = ""
	canvas.set_link_source("")
	_refresh_inspector_hint()
	if show_notice:
		_set_notice("Выбор цели отменён.")


func _set_linking_source(source_id: String, source_type: String) -> void:
	linking_hinge_id = source_id if source_type == TOOL_HINGE else ""
	linking_pressure_plate_id = (
		source_id if source_type == TOOL_PRESSURE_PLATE else ""
	)


func _is_linking() -> bool:
	return not _active_link_source_id().is_empty()


func _active_link_source_id() -> String:
	if not linking_hinge_id.is_empty():
		return linking_hinge_id
	return linking_pressure_plate_id


func _active_link_source_type() -> String:
	return TOOL_HINGE if not linking_hinge_id.is_empty() else TOOL_PRESSURE_PLATE


func _missing_link_target_notice(source_type: String) -> String:
	if source_type == TOOL_HINGE:
		return "Сначала добавьте механизм на поле."
	return "Сначала нужна платформа, ворота, лифт или поршень."


func _choose_link_target_notice(source_id: String, source_type: String) -> String:
	if source_type == TOOL_HINGE:
		return "Выберите механизм для шарнира '%s'." % source_id
	return "Выберите цель для плиты '%s'." % source_id


func _invalid_link_target_notice(source_type: String) -> String:
	if source_type == TOOL_HINGE:
		return "Цель шарнира должна быть поддерживаемым механизмом."
	return "С плитой можно связать платформу, ворота, лифт или поршень."


func _link_targets(source_type: String) -> Array[String]:
	var result: Array[String] = []
	for object: Dictionary in draft.to_dictionary().get("objects", []):
		if _is_link_target_type(source_type, str(object.get("type", ""))):
			result.append(object["id"])
	return result


func _is_hinge_target_type(object_type: String) -> bool:
	return LEVEL_OBJECT_CATALOG.is_in_category(
		object_type,
		LEVEL_OBJECT_CATALOG.Category.HINGE_TARGET
	)


func _is_pressure_target_type(object_type: String) -> bool:
	return LEVEL_OBJECT_CATALOG.is_in_category(
		object_type,
		LEVEL_OBJECT_CATALOG.Category.PRESSURE_TARGET
	)


func _is_link_target_type(source_type: String, target_type: String) -> bool:
	if source_type == TOOL_HINGE:
		return _is_hinge_target_type(target_type)
	if source_type == TOOL_PRESSURE_PLATE:
		return _is_pressure_target_type(target_type)
	return false


func _refresh_inspector_hint() -> void:
	if not is_instance_valid(inspector_hint):
		return
	if _is_linking():
		var pressure_link := not linking_pressure_plate_id.is_empty()
		inspector_hint.text = (
			"ВЫБЕРИТЕ ЦЕЛЬ ДЛЯ ПЛИТЫ\nEsc — отменить связь"
			if pressure_link
			else "ВЫБЕРИТЕ МЕХАНИЗМ НА ПОЛЕ\nEsc — отменить связь"
		)
		inspector_hint.modulate = (
			Color(1.0, 0.82, 0.36)
			if pressure_link
			else Color(0.439, 0.878, 0.816)
		)
		return
	var selected := draft.find_object(selected_id)
	if selected.get("type", "") == TOOL_SOLID:
		inspector_hint.text = (
			"GRATE — пропускает снаряды.\n"
			+ "ONE WAY — можно запрыгнуть снизу.\n"
			+ "ICE — на льду герой скользит."
		)
		inspector_hint.modulate = Color.WHITE
		return
	if selected.get("type", "") == TOOL_PATROL:
		inspector_hint.text = PatrolEnemy.VARIANT_HINTS[selected.get("variant", "normal")]
		inspector_hint.modulate = Color.WHITE
		return
	if selected.get("type", "") in [TOOL_SHOVE, TOOL_SHOOTER, TOOL_CATAPULT]:
		_show_behavior_hint(selected)
		return
	if LEVEL_OBJECT_CATALOG.is_lift(selected.get("type", "")):
		var direction: String = LIFT_DIRECTION_LABELS[selected.get("travel_direction", "down")]
		inspector_hint.text = (
			"ХОД %s НА %d PX\n" % [direction, LEVEL_OBJECT_CATALOG.lift_offset(selected).length()]
			+ "Q — жёлтый маркер задаёт вторую остановку.\n"
			+ "Бирюзовые маркеры меняют размер платформы."
		)
		inspector_hint.modulate = Color(0.439, 0.827, 0.816)
		return
	if selected.get("type", "") == TOOL_WALL:
		inspector_hint.text = (
			"ТВЁРДАЯ СТЕНА\n"
			+ "Шарнир включает и убирает ворота."
		)
		inspector_hint.modulate = Color(0.439, 0.827, 0.816)
		return
	if selected.get("type", "") == TOOL_SPIKE_TRAP:
		inspector_hint.text = (
			"СМЕРТЕЛЬНАЯ ЛОВУШКА\n"
			+ "Не является опорой и не блокирует выстрелы.\n"
			+ "Шипы крепятся к ближайшему краю опоры сверху или снизу."
		)
		inspector_hint.modulate = Color(0.961, 0.306, 0.267)
		return
	if selected.get("type", "") in UpgradePickup.HINTS:
		inspector_hint.text = UpgradePickup.HINTS[selected["type"]]
		inspector_hint.modulate = Color(1.0, 0.82, 0.36)
		return
	if selected.get("type", "") in [TOOL_PRESSURE_PLATE, TOOL_HINGE]:
		_refresh_link_hint(selected)
		return
	inspector_hint.text = (
		"Enter или выход из поля — применить.\n"
		+ "На арене объект можно перетащить или сдвинуть стрелками."
	)
	inspector_hint.modulate = Color(0.439, 0.502, 0.616)


func _refresh_link_hint(source: Dictionary) -> void:
	var ids := LEVEL_OBJECT_CATALOG.link_target_ids(source)
	inspector_hint.modulate = Color(0.973, 0.58, 0.267)
	if ids.is_empty():
		inspector_hint.text = "TARGET НЕ НАЗНАЧЕН\nВыберите цель в списке или на поле."
		return
	for target_id in ids:
		var target := draft.find_object(target_id)
		if not _is_link_target_type(source["type"], target.get("type", "")):
			inspector_hint.text = "Замените или уберите цель «%s»." % target_id
			return
	inspector_hint.modulate = Color(0.439, 0.827, 0.816)
	inspector_hint.text = (
		"Пока игрок или враг стоит на плите, она удерживает все выбранные механизмы."
		if source["type"] == TOOL_PRESSURE_PLATE
		else "Удар игрока, рывок толкача или снаряд запускает все выбранные механизмы."
	)


func _format_number(value: float) -> String:
	return String.num(value).trim_suffix(".0")


func _show_behavior_hint(selected: Dictionary) -> void:
	var values := LEVEL_OBJECT_CATALOG.behavior(selected)
	if selected["type"] == TOOL_SHOVE:
		var radius := _format_number(values["detection_range"])
		var height := _format_number(values["vertical_detection_tolerance"])
		inspector_hint.text = (
			"ЗОНА ±%s × ±%s\n" % [radius, height]
			+ "Жёлтые маркеры меняют зону обнаружения.\nНаправление задаёт старт патруля."
		)
		inspector_hint.modulate = Color(0.925, 0.365, 0.231)
	elif selected["type"] == TOOL_SHOOTER:
		if draft.find_first_object_of_type(TOOL_PLAYER).is_empty():
			inspector_hint.text = "Для линии прицела нужен игрок."
			inspector_hint.modulate = Color(0.973, 0.58, 0.267)
		else:
			inspector_hint.text = (
				"ЛИНИЯ %s PX\n" % _format_number(values["line_length"])
				+ "Жёлтый маркер задаёт дальность.\nЛиния прицела проходит сквозь решётки."
			)
			inspector_hint.modulate = Color(0.718, 0.376, 0.925)
	elif selected["type"] == TOOL_CATAPULT:
		var impulse: Array = values["launch_impulse"]
		var horizontal := _format_number(impulse[0] * values["launch_direction"])
		inspector_hint.text = (
			"БРОСОК %s, %s\n" % [horizontal, _format_number(impulse[1])]
			+ "Q — жёлтый маркер задаёт место посадки.\n"
			+ "Расчёт без управления и препятствий."
		)
		inspector_hint.modulate = Color(0.439, 0.827, 0.816)


func _delete_selected() -> void:
	if selected_id.is_empty():
		return
	var deleted_id := selected_id
	if deleted_id == _active_link_source_id():
		_cancel_linking(false)
	selected_id = ""
	if draft.remove_object(deleted_id):
		_set_notice("Объект '%s' удалён." % deleted_id)


func _duplicate_selected() -> void:
	if _is_linking():
		_cancel_linking(false)
	var duplicate := draft.find_object(selected_id)
	if duplicate.is_empty():
		return
	if duplicate.get("type", "") == TOOL_PLAYER:
		_set_notice("В уровне может быть только один игрок.", true)
		return

	duplicate["id"] = draft.make_unique_id("%s_copy" % duplicate["id"])
	if duplicate["type"] == TOOL_PRESSURE_PLATE:
		duplicate.erase("target_ids")
		duplicate["target_id"] = ""
	if duplicate.has("rect"):
		var rect: Array = duplicate["rect"]
		rect[0] = clampi(rect[0] + 20, 0, 960 - rect[2])
		rect[1] = clampi(rect[1] + 20, 0, 540 - rect[3])
		duplicate["rect"] = rect
	elif not LEVEL_OBJECT_CATALOG.is_lift(duplicate["type"]):
		duplicate["position"] = _offset_point(duplicate, Vector2i(20, 20))
	else:
		var position: Variant = _find_valid_lift_duplicate_position(duplicate)
		if position == null:
			_set_notice("На арене нет свободного места для копии механизма.", true)
			return
		duplicate["position"] = position

	selected_id = duplicate["id"]
	draft.add_object(duplicate)


func _find_valid_lift_duplicate_position(duplicate: Dictionary) -> Variant:
	if not bool(validation_result.get("ok", false)):
		return null
	var data := draft.to_dictionary()
	var grid := int(data["canvas"]["grid_size"])
	var height := LEVEL_OBJECT_CATALOG.passenger_height(data["objects"])
	var candidates := _lift_duplicate_positions(duplicate, grid, height)
	var candidate_object := duplicate.duplicate(true)
	data["objects"].append(candidate_object)
	for candidate: Vector2 in candidates:
		candidate_object["position"] = [roundi(candidate.x), roundi(candidate.y)]
		if LEVEL_DATA_VALIDATOR.validate_and_normalize(data)["ok"]:
			return candidate_object["position"]
	return null


func _lift_duplicate_positions(duplicate: Dictionary, grid: int, height: float) -> Array[Vector2]:
	var point: Array = duplicate["position"]
	var origin := Vector2(point[0], point[1])
	var minimum := LevelEditorCanvas.clamp_vertical_platform_position(Vector2.ZERO, duplicate)
	var maximum := LevelEditorCanvas.clamp_vertical_platform_position(
		LevelEditorCanvas.LOGICAL_SIZE, duplicate
	)
	var clearance := LevelEditorCanvas.vertical_platform_passenger_clearance_rect(
		origin, duplicate, height
	)
	var across := Vector2.RIGHT * clearance.size.x
	var down := Vector2.DOWN * ceilf((clearance.size.y + 1.0) / grid) * grid
	var candidates: Array[Vector2] = []
	var seen := {}
	for offset: Vector2 in [across, -across, down, -down]:
		_append_lift_duplicate_candidate(
			candidates, seen, origin + offset, origin, minimum, maximum
		)
	for point_on_grid in _lift_grid_positions(origin, minimum, maximum, grid):
		_append_lift_duplicate_candidate(candidates, seen, point_on_grid, origin, minimum, maximum)
	return candidates


func _lift_grid_positions(
	origin: Vector2, minimum: Vector2, maximum: Vector2, grid: int
) -> Array[Vector2]:
	var first_step := Vector2i(((minimum - origin) / grid).ceil())
	var last_step := Vector2i(((maximum - origin) / grid).floor())
	var candidates: Array[Vector2] = []
	for y in range(first_step.y, last_step.y + 1):
		for x in range(first_step.x, last_step.x + 1):
			candidates.append(origin + Vector2(x, y) * grid)
	candidates.sort_custom(
		func(first: Vector2, second: Vector2) -> bool:
			var first_distance := first.distance_squared_to(origin)
			var second_distance := second.distance_squared_to(origin)
			if not is_equal_approx(first_distance, second_distance):
				return first_distance < second_distance
			if not is_equal_approx(first.y, second.y):
				return first.y < second.y
			return first.x < second.x
	)
	return candidates


func _append_lift_duplicate_candidate(
	candidates: Array[Vector2],
	seen: Dictionary,
	candidate: Vector2,
	origin: Vector2,
	minimum: Vector2,
	maximum: Vector2
) -> void:
	if (
		not candidate.is_equal_approx(
			candidate.clamp(minimum, maximum)
		)
		or candidate.is_equal_approx(origin)
	):
		return
	var rounded := Vector2(
		roundi(candidate.x),
		roundi(candidate.y)
	)
	var key := "%d:%d" % [roundi(rounded.x), roundi(rounded.y)]
	if seen.has(key):
		return
	seen[key] = true
	candidates.append(rounded)


func _nudge_selected(direction: Vector2i, fine: bool) -> void:
	var object := draft.find_object(selected_id)
	if object.is_empty():
		return

	var grid_size: int = draft.to_dictionary().get("canvas", {}).get("grid_size", 20)
	var amount := 1 if fine else grid_size
	var delta := direction * amount
	if LEVEL_OBJECT_CATALOG.is_in_category(str(object["type"]), LEVEL_OBJECT_CATALOG.Category.RECT):
		var rect: Array = object["rect"]
		rect[0] = clampi(rect[0] + delta.x, 0, 960 - rect[2])
		rect[1] = clampi(rect[1] + delta.y, 0, 540 - rect[3])
		draft.update_object(selected_id, {"rect": rect})
	else:
		draft.update_object(selected_id, {"position": _offset_point(object, delta)})


func _offset_point(object: Dictionary, delta: Vector2i) -> Array:
	var point: Array = object["position"]
	var next := LevelEditorCanvas.clamp_point_position(
		Vector2(point[0] + delta.x, point[1] + delta.y), object
	)
	return [roundi(next.x), roundi(next.y)]


func _undo() -> void:
	if draft.undo():
		_set_notice("Undo.")


func _redo() -> void:
	if draft.redo():
		_set_notice("Redo.")


func _new_level() -> void:
	if draft.is_dirty():
		_show_confirmation(
			"Несохранённые изменения",
			"Текущий черновик изменён. Отбросить изменения?",
			"ОТБРОСИТЬ",
			"new"
		)
		return
	_create_new_level()


func _create_new_level() -> void:
	_release_text_focus()
	var id_result: Dictionary = (
		LEVEL_STORAGE.next_available_level_id("my_arena")
	)
	if not bool(id_result.get("ok", false)):
		_set_notice(
			"Новый уровень не создан: %s" % _first_error(id_result),
			true
		)
		return

	var level_id := str(id_result["data"])
	var default_result: Dictionary = (
		LEVEL_STORAGE.make_default_level(level_id)
	)
	if not bool(default_result.get("ok", false)):
		_set_notice(
			"Новый уровень не создан: %s"
			% _first_error(default_result),
			true
		)
		return

	source_label = "НОВЫЙ"
	loaded_user_level_id = ""
	selected_id = ""
	draft.replace(default_result["data"], false)
	_set_tool(TOOL_SELECT)
	_set_notice("Создан новый черновик '%s'." % level_id)


func _load_selected_level() -> void:
	if load_entries.is_empty():
		return

	var selected := load_options.selected
	if selected < 0 or selected >= load_entries.size():
		return

	if draft.is_dirty():
		_show_confirmation(
			"Несохранённые изменения",
			"Текущий черновик изменён. Отбросить изменения?",
			"ОТБРОСИТЬ",
			"load",
			selected
		)
		return
	_perform_load_selected_level(selected)


func _perform_load_selected_level(selected: int) -> void:
	_release_text_focus()
	var entry: Dictionary = load_entries[selected]
	if entry["kind"] == "invalid":
		_set_notice(
			"Этот уровень повреждён и не может быть загружен.",
			true
		)
		return

	var result: Dictionary
	var loaded_source := ""
	if entry["kind"] == "builtin":
		result = LEVEL_STORAGE.load_builtin_level(entry["id"])
		loaded_source = "ПРИМЕР"
	else:
		result = LEVEL_STORAGE.load_user_level(entry["id"])
		loaded_source = "USER"

	if not bool(result.get("ok", false)):
		_set_notice(
			_append_storage_notice(
				(
					"Не удалось загрузить уровень: %s"
					% _first_error(result)
				),
				_storage_notice_from_result(result)
			),
			true
		)
		return

	var storage_notice := _storage_notice_from_result(result)
	source_label = loaded_source
	loaded_user_level_id = (
		str(result["data"]["level_id"])
		if entry["kind"] == "user"
		else ""
	)
	selected_id = ""
	draft.replace(result["data"], true)
	_set_tool(TOOL_SELECT)
	_set_notice(
		_append_storage_notice(
			"Уровень '%s' загружен." % result["data"]["level_id"],
			storage_notice
		),
		not storage_notice.is_empty()
	)


func _on_discard_confirmed() -> void:
	var action := pending_destructive_action
	var load_index := pending_load_index
	var save_level_id := pending_save_level_id
	var import_data := pending_import_data.duplicate(true)
	var import_file_name := pending_import_file_name
	_clear_pending_destructive_action()
	if action == "new":
		_create_new_level()
	elif action == "load" and load_index >= 0:
		_perform_load_selected_level(load_index)
	elif action == "overwrite" and not save_level_id.is_empty():
		_perform_save_level(save_level_id)
	elif action == "import" and not import_data.is_empty():
		_perform_import_level(import_data, import_file_name)
	elif action == "exit":
		_perform_return_to_game()


func _clear_pending_destructive_action() -> void:
	pending_destructive_action = ""
	pending_load_index = -1
	pending_save_level_id = ""
	pending_import_data = {}
	pending_import_file_name = ""
	_sync_web_import_overlay.call_deferred()


func _show_confirmation(
	title: String,
	message: String,
	confirm_text: String,
	action: String,
	load_index := -1,
	save_level_id := ""
) -> void:
	pending_destructive_action = action
	pending_load_index = load_index
	pending_save_level_id = save_level_id
	discard_dialog.title = title
	discard_dialog.dialog_text = message
	discard_dialog.ok_button_text = confirm_text
	discard_dialog.cancel_button_text = "ОСТАТЬСЯ"
	file_transfer.set_web_import_overlay_visible(false)
	discard_dialog.popup_centered()


func _save_level() -> void:
	_commit_all_metadata()
	if not bool(validation_result.get("ok", false)):
		_set_notice("Сначала исправьте ошибки уровня.", true)
		return

	var level_id := str(draft.to_dictionary().get("level_id", ""))
	var exists_result: Dictionary = LEVEL_STORAGE.user_level_exists(
		level_id
	)
	var exists_notice := _storage_notice_from_result(exists_result)
	if not bool(exists_result.get("ok", false)):
		_set_notice(
			_append_storage_notice(
				(
					"Сохранение не удалось: %s"
					% _first_error(exists_result)
				),
				exists_notice
			),
			true
		)
		return
	if (
		bool(exists_result.get("data", false))
		and loaded_user_level_id != level_id
	):
		if not exists_notice.is_empty():
			_set_notice(exists_notice, true)
		_show_confirmation(
			"Перезаписать уровень?",
			(
				"Пользовательский уровень '%s' уже существует. "
				+ "Заменить его текущим черновиком?"
			)
			% level_id,
			"ПЕРЕЗАПИСАТЬ",
			"overwrite",
			-1,
			level_id
		)
		return

	_perform_save_level(level_id)


func _perform_save_level(expected_level_id: String) -> void:
	if (
		str(draft.to_dictionary().get("level_id", ""))
		!= expected_level_id
	):
		_set_notice(
			"ID уровня изменился; повторите сохранение.",
			true
		)
		return

	var result: Dictionary = LEVEL_STORAGE.save_user_level(
		draft.to_dictionary()
	)
	var result_notice := _storage_notice_from_result(result)
	if not bool(result.get("ok", false)):
		_set_notice(
			_append_storage_notice(
				"Сохранение не удалось: %s" % _first_error(result),
				result_notice
			),
			true
		)
		return

	source_label = "USER"
	loaded_user_level_id = expected_level_id
	draft.mark_saved()
	var storage_notice := _refresh_load_options(
		result["data"]["level_id"]
	)
	storage_notice = _combine_storage_notices(
		result_notice,
		storage_notice
	)
	_set_notice(
		_append_storage_notice(
			(
				"Сохранено: user://levels/%s.json"
				% result["data"]["level_id"]
			),
			storage_notice
		),
		not storage_notice.is_empty()
	)


func _request_export_level() -> void:
	_commit_all_metadata()
	var encoded: Dictionary = LEVEL_DATA_CODEC.encode(
		draft.to_dictionary()
	)
	if not bool(encoded.get("ok", false)):
		_set_notice(
			"Экспорт не выполнен: %s" % _first_error(encoded),
			true
		)
		return

	var level_id := str(encoded["data"]["level_id"])
	file_transfer.export_file(
		"%s.json" % level_id,
		str(encoded["text"]).to_utf8_buffer(),
		LevelFileTransfer.JSON_MIME_TYPE
	)


func _request_import_level() -> void:
	_commit_all_metadata()
	file_transfer.request_import()


func _on_import_file_selected(
	file_name: String,
	bytes: PackedByteArray
) -> void:
	if bytes.size() > LEVEL_DATA_CODEC.MAX_FILE_BYTES:
		_sync_web_import_overlay.call_deferred()
		_set_notice(
			(
				"Импорт не выполнен: файл превышает лимит "
				+ "%d КБ."
			)
			% int(LEVEL_DATA_CODEC.MAX_FILE_BYTES / 1024),
			true
		)
		return

	var decoded: Dictionary = LEVEL_DATA_CODEC.decode_text(
		bytes.get_string_from_utf8()
	)
	if not bool(decoded.get("ok", false)):
		_sync_web_import_overlay.call_deferred()
		_set_notice(
			"Импорт не выполнен: %s" % _first_error(decoded),
			true
		)
		return
	_queue_import_level(decoded["data"], file_name)


func _queue_import_level(data: Dictionary, file_name: String) -> void:
	var level_id := str(data.get("level_id", ""))
	var exists_result: Dictionary = LEVEL_STORAGE.user_level_exists(
		level_id
	)
	if not bool(exists_result.get("ok", false)):
		_sync_web_import_overlay.call_deferred()
		_set_notice(
			_append_storage_notice(
				"Импорт не выполнен: %s" % _first_error(exists_result),
				_storage_notice_from_result(exists_result)
			),
			true
		)
		return

	var consequences := PackedStringArray()
	if draft.is_dirty():
		consequences.append(
			(
				"Несохранённый текущий черновик будет "
				+ "отброшен."
			)
		)
	if bool(exists_result.get("data", false)):
		consequences.append(
			"Сохранённый уровень '%s' будет заменён."
			% level_id
		)
	if not consequences.is_empty():
		consequences.append("Продолжить импорт?")
		_show_confirmation(
			"Импортировать уровень?",
			"\n".join(consequences),
			"ИМПОРТИРОВАТЬ",
			"import"
		)
		pending_import_data = data.duplicate(true)
		pending_import_file_name = file_name
		return

	_perform_import_level(data, file_name)


func _perform_import_level(
	data: Dictionary,
	file_name: String
) -> void:
	var result: Dictionary = LEVEL_STORAGE.save_user_level(data)
	var result_notice := _storage_notice_from_result(result)
	if not bool(result.get("ok", false)):
		_sync_web_import_overlay.call_deferred()
		_set_notice(
			_append_storage_notice(
				"Импорт не выполнен: %s" % _first_error(result),
				result_notice
			),
			true
		)
		return

	var level_id := str(result["data"]["level_id"])
	source_label = "USER"
	loaded_user_level_id = level_id
	selected_id = ""
	draft.replace(result["data"], true)
	_set_tool(TOOL_SELECT)
	var storage_notice := _refresh_load_options(level_id)
	storage_notice = _combine_storage_notices(
		result_notice,
		storage_notice
	)
	var source_name := (
		file_name
		if not file_name.is_empty()
		else "%s.json" % level_id
	)
	_set_notice(
		_append_storage_notice(
			"Импортирован уровень '%s' из %s."
			% [level_id, source_name],
			storage_notice
		),
		not storage_notice.is_empty()
	)
	_sync_web_import_overlay.call_deferred()


func _on_file_transfer_failed(message: String) -> void:
	_sync_web_import_overlay.call_deferred()
	_set_notice(
		"Операция с файлом не выполнена: %s" % message,
		true
	)


func _on_export_completed(file_name: String) -> void:
	_set_notice("Экспортирован файл %s." % file_name)


func _request_return_to_game() -> void:
	_commit_all_metadata()
	if draft.is_dirty():
		_show_confirmation(
			"Выйти из редактора?",
			"Текущий черновик изменён. Выйти без сохранения?",
			"ВЫЙТИ",
			"exit"
		)
		return
	_perform_return_to_game()


func _perform_return_to_game() -> void:
	var scene_path := "res://scenes/main_menu.tscn"
	var selector := get_node_or_null("/root/DebugLevelSelector")
	if (
		is_instance_valid(selector)
		and selector.has_method("get_editor_return_scene_path")
	):
		scene_path = str(
			selector.call("get_editor_return_scene_path")
		)

	if not ResourceLoader.exists(scene_path):
		_set_notice(
			"Не найдена сцена для возврата: %s" % scene_path,
			true
		)
		return

	_set_debug_selector_suppressed(false)
	var change_error := get_tree().change_scene_to_file(scene_path)
	if change_error != OK:
		_set_debug_selector_suppressed(true)
		_set_notice(
			"Не удалось вернуться в игру (ошибка %d)." % change_error,
			true
		)


func _refresh_load_options(select_id := "") -> String:
	load_entries.clear()
	load_options.clear()
	var builtin_result: Dictionary = (
		LEVEL_STORAGE.load_builtin_catalog()
	)
	for builtin: Dictionary in builtin_result.get("entries", []):
		var label := "Пример: %s" % builtin["title"]
		load_entries.append(
			{
				"kind": "builtin",
				"id": builtin["id"],
				"title": label,
			}
		)
		load_options.add_item(label)

	var result: Dictionary = LEVEL_STORAGE.list_user_levels()
	for entry: Dictionary in result.get("entries", []):
		if not bool(entry.get("ok", false)):
			var invalid_index := load_entries.size()
			var invalid_id := str(entry.get("level_id", "unknown"))
			load_entries.append(
				{
					"kind": "invalid",
					"id": invalid_id,
					"title": "ТРЕБУЕТ ВНИМАНИЯ",
					"errors": entry.get("errors", []),
				}
			)
			load_options.add_item(
				"! %s / ТРЕБУЕТ ВНИМАНИЯ" % invalid_id
			)
			load_options.set_item_disabled(invalid_index, true)
			load_options.set_item_tooltip(
				invalid_index,
				_first_error(entry)
			)
			continue
		var level_id := str(entry["level_id"])
		load_entries.append(
			{
				"kind": "user",
				"id": level_id,
				"title": entry["title"],
			}
		)
		load_options.add_item("%s  /  %s" % [level_id, entry["title"]])

	if not select_id.is_empty():
		for index in load_entries.size():
			if load_entries[index]["id"] == select_id:
				load_options.select(index)

	_refresh_library_selection()

	var storage_messages := PackedStringArray()
	if not bool(builtin_result.get("ok", false)):
		storage_messages.append(
			"Встроенная кампания недоступна: %s"
			% _first_error(builtin_result)
		)
	var result_notice := _storage_notice_from_result(result)
	if not result_notice.is_empty():
		storage_messages.append(result_notice)
	for entry: Dictionary in result.get("entries", []):
		if bool(entry.get("ok", false)):
			continue
		storage_messages.append(
			"Уровень '%s' требует внимания: %s"
			% [entry.get("level_id", "?"), _first_error(entry)]
		)
	return "\n".join(storage_messages)


func _start_playtest() -> void:
	if is_instance_valid(playtest_runtime) or playtest_transitioning:
		return
	if _is_linking():
		_cancel_linking(false)
	_commit_all_metadata()

	var encoded: Dictionary = LEVEL_DATA_CODEC.encode(draft.to_dictionary())
	if not bool(encoded.get("ok", false)):
		validation_result = encoded
		_refresh_validation()
		_refresh_buttons()
		_set_notice("Тест заблокирован: исправьте ошибки.", true)
		return

	_close_panel()
	playtest_snapshot_json = encoded["text"]
	playtest_generation += 1
	editor_view.visible = false
	editor_view.process_mode = Node.PROCESS_MODE_DISABLED
	file_transfer.set_web_import_overlay_visible(false)
	playtest_overlay.visible = true
	_spawn_playtest(playtest_generation)


func _spawn_playtest(generation: int) -> void:
	if (
		generation != playtest_generation
		or playtest_snapshot_json.is_empty()
	):
		return

	var runtime := PLAYTEST_SCENE.instantiate() as LevelRuntimeArena
	runtime.configure_embedded_snapshot(playtest_snapshot_json)
	runtime.embedded_restart_requested.connect(
		_on_playtest_restart_requested.bind(runtime, generation)
	)
	runtime.embedded_exit_requested.connect(_stop_playtest)
	playtest_host.add_child(runtime)
	playtest_runtime = runtime
	playtest_transitioning = false


func _on_playtest_restart_requested(
	runtime: LevelRuntimeArena,
	generation: int
) -> void:
	if (
		runtime != playtest_runtime
		or generation != playtest_generation
		or playtest_transitioning
	):
		return

	playtest_transitioning = true
	playtest_runtime = null
	runtime.queue_free()
	await runtime.tree_exited
	if (
		generation == playtest_generation
		and not playtest_snapshot_json.is_empty()
	):
		_spawn_playtest(generation)


func _stop_playtest() -> void:
	if (
		not is_instance_valid(playtest_runtime)
		and not playtest_transitioning
	):
		return

	playtest_generation += 1
	playtest_snapshot_json = ""
	playtest_transitioning = false
	if is_instance_valid(playtest_runtime):
		playtest_runtime.close_local_pause_menu()
		playtest_runtime.queue_free()
	playtest_runtime = null
	playtest_overlay.visible = false
	editor_view.visible = true
	editor_view.process_mode = Node.PROCESS_MODE_INHERIT
	_sync_web_import_overlay.call_deferred()
	_set_notice("Возврат из теста: черновик и Undo/Redo сохранены.")
	canvas.grab_focus()


func _rebuild_inspector() -> void:
	syncing_ui = true
	for child: Node in properties.get_children():
		child.queue_free()

	var object := draft.find_object(selected_id)
	if object.is_empty():
		syncing_ui = false
		return

	var tool_button := _palette_button_for_tool(_object_tool(object))
	inspector_title.text = tool_button.text.substr(3) if tool_button != null else "Объект"
	$EditorView/InspectorPanel/Details.text = "ID: %s\nТип: %s" % [object["id"], object["type"]]
	if LEVEL_OBJECT_CATALOG.is_in_category(object["type"], LEVEL_OBJECT_CATALOG.Category.SUPPORT):
		_add_bouncy_property(object)
	if object.has("rect"):
		_add_rect_object_properties(object)
	else:
		_add_point_properties(object)
	syncing_ui = false


func _add_bouncy_property(object: Dictionary) -> void:
	var target_id: String = object["id"]
	var row := _make_property_row("ПРУЖИНИТ")
	var toggle := CheckButton.new()
	toggle.button_pressed = object.get("bouncy", false)
	toggle.tooltip_text = "Игрок и враги отскакивают от этой поверхности."
	toggle.toggled.connect(
		func(enabled: bool) -> void: draft.update_object(target_id, {"bouncy": enabled})
	)
	row.add_child(toggle)


func _add_point_properties(object: Dictionary) -> void:
	var position: Array = object["position"]
	var dimensions := LEVEL_OBJECT_CATALOG.object_size(object)
	_add_numeric_property("X", "position:0", position[0])
	_add_numeric_property("Y", "position:1", position[1])
	_add_numeric_property("WIDTH", "size:0", int(dimensions.x))
	_add_numeric_property("HEIGHT", "size:1", int(dimensions.y))
	match object["type"]:
		TOOL_PATROL:
			_add_numeric_property("SPEED", "speed", object["speed"], true)
			_add_direction_property(int(object["direction"]))
			_add_patrol_variant_property(object.get("variant", "normal"))
		TOOL_SHOVE:
			_add_direction_property(int(object["direction"]))
		TOOL_LIFT, TOOL_PISTON:
			_add_lift_travel_property(object)
		TOOL_HINGE:
			_add_link_properties(object)
		_ when object["type"] in LEVEL_OBJECT_CATALOG.PICKUP_TYPES:
			_add_pickup_properties(object)
	_add_behavior_properties(object)


func _add_pickup_properties(object: Dictionary) -> void:
	var row := _make_property_row("ДЕЙСТВИЕ")
	var options := OptionButton.new()
	options.add_item("До конца уровня")
	options.add_item("На время")
	options.add_theme_font_size_override("font_size", 12)
	options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var timed := object.has("duration_seconds")
	options.select(1 if timed else 0)
	options.item_selected.connect(
		func(index: int) -> void:
			if syncing_ui:
				return
			var duration: Variant = DEFAULT_PICKUP_SECONDS if index == 1 else null
			draft.update_object(object["id"], {"duration_seconds": duration})
	)
	row.add_child(options)
	if timed:
		_add_numeric_property("ВРЕМЯ, С", "duration_seconds", object["duration_seconds"], true)


func _add_behavior_properties(object: Dictionary) -> void:
	var values := LEVEL_OBJECT_CATALOG.behavior(object)
	for key: String in values:
		if key == "launch_direction":
			_add_direction_property(int(values[key]), key)
			continue
		var label: String = SETTING_LABELS[key]
		if values[key] is Array:
			_add_numeric_property(label + " X", key + ":0", values[key][0], true)
			_add_numeric_property(label + " Y", key + ":1", values[key][1], true)
		else:
			_add_numeric_property(label, key, values[key], key != "clearance_attempts")


func _add_rect_object_properties(object: Dictionary) -> void:
	var rect: Array = object["rect"]
	_add_numeric_property("X", "rect:0", rect[0])
	_add_numeric_property("Y", "rect:1", rect[1])
	_add_numeric_property("WIDTH", "rect:2", rect[2])
	_add_numeric_property("HEIGHT", "rect:3", rect[3])
	match object["type"]:
		TOOL_SOLID:
			_add_collision_property(object)
		TOOL_TOGGLE, TOOL_WALL:
			_add_start_state_property(bool(object.get("starts_active", true)))
		TOOL_PRESSURE_PLATE:
			_add_pressure_plate_properties(object)


func _add_pressure_plate_properties(object: Dictionary) -> void:
	_add_link_properties(object)
	var directions := {}
	var has_switch := false
	for target_id in LEVEL_OBJECT_CATALOG.link_target_ids(object):
		var target := draft.find_object(target_id)
		if LEVEL_OBJECT_CATALOG.is_lift(target.get("type", "")):
			directions[target.get("travel_direction", "down")] = true
		else:
			has_switch = true
	if directions.is_empty():
		_add_pressed_state_property(bool(object.get("active_while_pressed", true)))
		return
	var action := "ХОД"
	if directions.size() == 1:
		action = LIFT_DIRECTION_LABELS[directions.keys()[0]]
	_add_readonly_property("ПРИ НАЖАТИИ", "ВКЛ / " + action if has_switch else action)


func _add_lift_travel_property(object: Dictionary) -> void:
	var distance := LEVEL_OBJECT_CATALOG.lift_offset(object).length()
	_add_numeric_property("ХОД, PX", "travel_distance", roundi(distance))
	var row := _make_property_row("TRAVEL")
	var options := OptionButton.new()
	for direction: String in LIFT_DIRECTION_LABELS:
		if direction == "up" and object["type"] != TOOL_PISTON:
			continue
		var index := options.item_count
		options.add_item(LIFT_DIRECTION_LABELS[direction])
		options.set_item_metadata(index, direction)
		if direction == object.get("travel_direction", "down"):
			options.select(index)
	options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options.item_selected.connect(
		func(index: int) -> void:
			if syncing_ui:
				return
			_change_lift_direction(object, options.get_item_metadata(index))
	)
	row.add_child(options)


func _change_lift_direction(lift: Dictionary, direction: String) -> void:
	var axis := Vector2.AXIS_Y if direction in ["down", "up"] else Vector2.AXIS_X
	var half := ceilf(LEVEL_OBJECT_CATALOG.object_size(lift)[axis] * 0.5)
	var maximum := int(LEVEL_DATA_VALIDATOR.PLAYFIELD.size[axis] - half * 2)
	if maximum < 1:
		_set_notice("Для движения в эту сторону нужно уменьшить платформу.", true)
		_rebuild_inspector()
		return
	var distance := roundi(LEVEL_OBJECT_CATALOG.lift_offset(lift).length())
	var changes := {"travel_direction": direction, "travel_distance": mini(distance, maximum)}
	changes["position"] = _offset_point(lift.merged(changes, true), Vector2i.ZERO)
	draft.update_object(lift["id"], changes)


func _add_readonly_property(label_text: String, value: String) -> void:
	var row := _make_property_row(label_text)
	var value_label := Label.new()
	value_label.text = value
	value_label.modulate = Color(0.651, 0.714, 0.82)
	value_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(value_label)


func _add_numeric_property(
	label_text: String, key: String, value: Variant, is_float := false
) -> void:
	var target_id := selected_id
	var row := _make_property_row(label_text)
	var field := LineEdit.new()
	field.text = str(value)
	field.set_meta("original", field.text)
	field.custom_minimum_size = Vector2(104, 28)
	field.select_all_on_focus = true
	field.set_meta("is_float", is_float)
	field.text_submitted.connect(
		func(_text: String) -> void: _commit_object_property(field, key, target_id)
	)
	field.focus_exited.connect(func() -> void: _commit_object_property(field, key, target_id))
	row.add_child(field)


func _add_patrol_variant_property(current: String) -> void:
	var target_id := selected_id
	var row := _make_property_row("ВАРИАНТ")
	var options := OptionButton.new()
	options.add_theme_font_size_override("font_size", 14)
	for kind: String in LEVEL_OBJECT_CATALOG.PATROL_VARIANTS:
		var index := options.item_count
		options.add_item(LEVEL_OBJECT_CATALOG.PATROL_VARIANTS[kind])
		options.set_item_metadata(index, kind)
		if kind == current:
			options.select(index)
	options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options.item_selected.connect(
		func(index: int) -> void:
			if not syncing_ui:
				draft.update_object(target_id, {"variant": options.get_item_metadata(index)})
	)
	row.add_child(options)


func _add_direction_property(current: int, key := "direction") -> void:
	var target_id := selected_id
	var row := _make_property_row("DIRECTION")
	var options := OptionButton.new()
	options.add_item("<  -1")
	options.add_item(">  +1")
	options.select(0 if current == -1 else 1)
	options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options.item_selected.connect(
		func(index: int) -> void:
			if syncing_ui:
				return
			var direction := -1 if index == 0 else 1
			draft.update_object(target_id, {key: direction})
	)
	row.add_child(options)


func _add_start_state_property(current: bool) -> void:
	var target_id := selected_id
	var row := _make_property_row("START")
	var options := OptionButton.new()
	options.add_item("ON")
	options.set_item_metadata(0, true)
	options.add_item("OFF")
	options.set_item_metadata(1, false)
	options.select(0 if current else 1)
	options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options.item_selected.connect(
		func(index: int) -> void:
			if syncing_ui:
				return
			draft.update_object(
				target_id,
				{
					"starts_active": bool(
						options.get_item_metadata(index)
					)
				}
			)
	)
	row.add_child(options)


func _add_pressed_state_property(current: bool) -> void:
	var target_id := selected_id
	var row := _make_property_row("ПРИ НАЖАТИИ")
	var options := OptionButton.new()
	options.add_item("ВКЛ")
	options.set_item_metadata(0, true)
	options.add_item("ВЫКЛ")
	options.set_item_metadata(1, false)
	options.select(0 if current else 1)
	options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options.item_selected.connect(
		func(index: int) -> void:
			if syncing_ui:
				return
			draft.update_object(
				target_id,
				{
					"active_while_pressed": bool(
						options.get_item_metadata(index)
					)
				}
			)
	)
	row.add_child(options)


func _add_collision_property(object: Dictionary) -> void:
	var target_id := selected_id
	var row := _make_property_row("COLLISION")
	var options := OptionButton.new()
	var labels := {
		TOOL_SOLID: "SOLID", TOOL_ONE_WAY: "ONE WAY", TOOL_GRATE: "GRATE", TOOL_ICE: "ICE"
	}
	var defaults := {"shoot_through": false, "ice": false}
	for tool: String in SOLID_PRESETS:
		var index := options.item_count
		options.add_item(labels[tool])
		options.set_item_metadata(index, defaults.merged(SOLID_PRESETS[tool], true))
		if _object_tool(object) == tool:
			options.select(index)
	options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options.item_selected.connect(
		func(index: int) -> void:
			if syncing_ui:
				return
			draft.update_object(target_id, options.get_item_metadata(index))
	)
	row.add_child(options)


func _add_link_properties(source: Dictionary) -> void:
	var ids := LEVEL_OBJECT_CATALOG.link_target_ids(source)
	var source_type: String = source["type"]
	var targets := _link_targets(source_type)
	var used := {}
	for target_id in ids:
		used[target_id] = true
	for slot in ids.size():
		_add_link_target_property(source_type, slot, ids[slot], targets, used)
	if ids.is_empty() or targets.any(func(id: String) -> bool: return not used.has(id)):
		_add_link_target_property(source_type, ids.size(), "", targets, used)


func _add_link_target_property(
	source_type: String, slot: int, current_id: String, targets: Array[String], used: Dictionary
) -> void:
	var source_id := selected_id
	var label := "TARGET" if slot == 0 else "ЦЕЛЬ %d" % (slot + 1)
	var row := _make_property_row("+ ЦЕЛЬ" if slot > 0 and current_id.is_empty() else label)
	var options := OptionButton.new()
	options.fit_to_longest_item = false
	options.select(_populate_target_options(options, current_id, targets, used))
	options.tooltip_text = current_id
	options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options.item_selected.connect(
		func(index: int) -> void:
			if not syncing_ui:
				_set_link_target(source_id, current_id, str(options.get_item_metadata(index)))
	)
	row.add_child(options)
	var choose_button := Button.new()
	choose_button.text = "Поле"
	choose_button.tooltip_text = "Выбрать цель на поле"
	choose_button.pressed.connect(_begin_link_mode.bind(source_id, source_type, slot))
	row.add_child(choose_button)


func _populate_target_options(
	options: OptionButton, current_target_id: String, targets: Array[String], used: Dictionary
) -> int:
	options.add_item("Выбрать" if current_target_id.is_empty() else "Убрать")
	options.set_item_metadata(0, "")
	var selected_index := 0
	var found_current := current_target_id.is_empty()
	for target_id in targets:
		if target_id != current_target_id and used.has(target_id):
			continue
		var index := options.item_count
		options.add_item(target_id)
		options.set_item_metadata(index, target_id)
		options.set_item_tooltip(index, target_id)
		if target_id == current_target_id:
			selected_index = index
			found_current = true
	if found_current:
		return selected_index
	selected_index = options.item_count
	options.add_item("⚠ %s" % current_target_id)
	options.set_item_metadata(selected_index, current_target_id)
	options.set_item_tooltip(selected_index, current_target_id)
	options.set_item_disabled(selected_index, true)
	return selected_index


func _set_link_target(source_id: String, previous_id: String, target_id: String) -> void:
	var source := draft.find_object(source_id)
	var ids := LEVEL_OBJECT_CATALOG.link_target_ids(source)
	if target_id != previous_id and target_id in ids:
		_set_notice("Эта цель уже выбрана.", true)
		return
	_cancel_linking(false)
	if target_id.is_empty():
		ids.erase(previous_id)
	elif previous_id.is_empty():
		ids.append(target_id)
	elif previous_id in ids:
		ids[ids.find(previous_id)] = target_id
	var changes := LEVEL_OBJECT_CATALOG.link_fields(ids)
	if (
		source.get("type") == TOOL_PRESSURE_PLATE
		and LEVEL_OBJECT_CATALOG.is_lift(draft.find_object(target_id).get("type", ""))
	):
		changes["active_while_pressed"] = true
	if not draft.update_object(source_id, changes):
		return
	if target_id.is_empty():
		_set_notice("Связь с «%s» удалена." % previous_id)
		return
	_set_notice("«%s» управляет «%s»." % [source_id, target_id])


func _make_property_row(label_text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var label := Label.new()
	label.text = label_text
	label.add_theme_font_size_override("font_size", 12)
	label.custom_minimum_size = Vector2(94, 28)
	label.modulate = Color(0.439, 0.502, 0.616)
	row.add_child(label)
	properties.add_child(row)
	return row


func _commit_object_property(field: LineEdit, key: String, target_id: String) -> void:
	if syncing_ui or target_id.is_empty() or field.text == field.get_meta("original"):
		return
	var text := field.text.strip_edges()
	var is_float := bool(field.get_meta("is_float", false))
	if (is_float and not text.is_valid_float()) or (not is_float and not text.is_valid_int()):
		_set_notice("Введите корректное число.", true)
		_rebuild_inspector()
		return
	var value: Variant = text.to_float() if is_float else text.to_int()
	if is_float and not is_finite(value):
		_set_notice("Число должно быть конечным.", true)
		_rebuild_inspector()
		return
	var object := draft.find_object(target_id)
	if object.is_empty():
		return
	if key == "travel_distance":
		var maximum := LevelEditorCanvas.HANDLES.max_travel(object)
		if value < 1 or value > maximum:
			_set_notice("Допустимый ход от 1 до %d пикселей." % maximum, true)
			_rebuild_inspector()
			return
	if ":" in key:
		_update_array_property(object, key, value)
	else:
		draft.update_object(target_id, {key: value})


func _update_array_property(object: Dictionary, key: String, value: Variant) -> void:
	var parts := key.split(":")
	var name := parts[0]
	var index := int(parts[1])
	if name == "size" or (name == "rect" and index >= 2):
		var maximum := int(LevelEditorCanvas.LOGICAL_SIZE[index % 2])
		if value < 1 or value > maximum:
			_set_notice("Допустимый размер от 1 до %d пикселей." % maximum, true)
			_rebuild_inspector()
			return
	var values: Array
	if name == "size":
		var dimensions := LEVEL_OBJECT_CATALOG.object_size(object)
		values = [int(dimensions.x), int(dimensions.y)]
	elif object.has(name):
		values = object[name]
	else:
		values = LEVEL_OBJECT_CATALOG.behavior(object)[name].duplicate()
	values[index] = value
	draft.update_object(object["id"], {name: values})


func _commit_metadata_field(field: LineEdit, key: String) -> void:
	if syncing_ui:
		return
	draft.set_root_value(key, field.text.strip_edges())


func _commit_all_metadata() -> void:
	var pending_values := {
		"level_id": level_id_edit.text.strip_edges(),
		"title": title_edit.text.strip_edges(),
		"objective": objective_edit.text.strip_edges(),
		"clear_message": clear_message_edit.text.strip_edges(),
	}
	for key: String in pending_values:
		draft.set_root_value(key, pending_values[key])
	_release_text_focus()


func _release_text_focus() -> void:
	var focus_owner := get_viewport().gui_get_focus_owner()
	if is_instance_valid(focus_owner):
		focus_owner.release_focus()


func _text_field_has_focus() -> bool:
	var focus_owner := get_viewport().gui_get_focus_owner()
	return (
		focus_owner is LineEdit
		or focus_owner is TextEdit
		or focus_owner is SpinBox
	)


func _set_notice(message: String, is_error := false) -> void:
	notice_text = message
	notice_is_error = is_error
	_refresh_validation()


func _append_storage_notice(
	primary: String,
	storage_notice: String
) -> String:
	if storage_notice.is_empty():
		return primary
	return "%s\n%s" % [primary, storage_notice]


func _combine_storage_notices(
	first: String,
	second: String
) -> String:
	if first.is_empty():
		return second
	if second.is_empty():
		return first
	return "%s\n%s" % [first, second]


func _storage_notice_from_result(result: Dictionary) -> String:
	var messages := PackedStringArray()
	for recovery: Dictionary in result.get("recoveries", []):
		var message := str(recovery.get("message", ""))
		if message.is_empty():
			message = "Recovery: %s" % recovery.get("path", "")
		if not messages.has(message):
			messages.append(message)
	for warning: Variant in result.get("warnings", []):
		var warning_message := str(warning)
		if (
			not warning_message.is_empty()
			and not messages.has(warning_message)
		):
			messages.append(warning_message)
	return "\n".join(messages)


func _first_error(result: Dictionary) -> String:
	var errors: Array = result.get("errors", [])
	return str(errors[0]) if not errors.is_empty() else "неизвестная ошибка"


func _event_key(event: InputEventKey) -> Key:
	return (
		event.physical_keycode
		if event.physical_keycode != 0
		else event.keycode
	)


func _set_debug_selector_suppressed(suppressed: bool) -> void:
	var selector := get_node_or_null("/root/DebugLevelSelector")
	if (
		is_instance_valid(selector)
		and selector.has_method("set_context_suppressed")
	):
		selector.call("set_context_suppressed", suppressed)
