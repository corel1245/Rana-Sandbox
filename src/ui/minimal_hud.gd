class_name MinimalHud
extends CanvasLayer

@export var player: PlayerController

var _mode_label: Label
var _prompt_label: Label
var _charge_bar: ProgressBar
var _is_fp: bool = true
var _auto_orient: bool = true


func _ready() -> void:
	_build_ui()
	if player != null:
		player.jump_charge_changed.connect(_on_jump_charge_changed)
		if player.camera_rig != null:
			player.camera_rig.camera_mode_changed.connect(_on_camera_mode_changed)
			_is_fp = player.camera_rig.is_first_person()
		if player.grabber != null:
			player.grabber.prompt_changed.connect(_on_prompt_changed)
			player.grabber.auto_orient_changed.connect(_on_auto_orient_changed)
			_auto_orient = player.grabber.is_auto_orient_enabled()
	_refresh_mode_label()


func _build_ui() -> void:
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var crosshair: ColorRect = ColorRect.new()
	crosshair.color = Color(1.0, 1.0, 1.0, 0.8)
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.custom_minimum_size = Vector2(6.0, 6.0)
	crosshair.offset_left = -3.0
	crosshair.offset_top = -3.0
	crosshair.offset_right = 3.0
	crosshair.offset_bottom = 3.0
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(crosshair)

	_mode_label = Label.new()
	_mode_label.position = Vector2(16.0, 14.0)
	_mode_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_mode_label)

	_prompt_label = Label.new()
	_prompt_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.offset_left = -380.0
	_prompt_label.offset_top = -92.0
	_prompt_label.offset_right = 380.0
	_prompt_label.offset_bottom = -64.0
	_prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_prompt_label)

	_charge_bar = ProgressBar.new()
	_charge_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_charge_bar.offset_left = -90.0
	_charge_bar.offset_top = -52.0
	_charge_bar.offset_right = 90.0
	_charge_bar.offset_bottom = -34.0
	_charge_bar.min_value = 0.0
	_charge_bar.max_value = 1.0
	_charge_bar.show_percentage = false
	_charge_bar.visible = false
	_charge_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_charge_bar)


func _on_camera_mode_changed(is_first_person: bool) -> void:
	_is_fp = is_first_person
	_refresh_mode_label()


func _on_auto_orient_changed(enabled: bool) -> void:
	_auto_orient = enabled
	_refresh_mode_label()


func _refresh_mode_label() -> void:
	var cam_text: String = "1ª Persona" if _is_fp else "3ª Persona"
	var snap_text: String = "ON" if _auto_orient else "OFF"
	_mode_label.text = "%s [V] | Auto-Orienta [T]: %s | Spazio: Salto | Esc: Mouse" % [cam_text, snap_text]


func _on_prompt_changed(text: String) -> void:
	_prompt_label.text = text


func _on_jump_charge_changed(ratio: float) -> void:
	_charge_bar.value = ratio
	_charge_bar.visible = ratio > 0.01