class_name CameraRig
extends Node3D

signal camera_mode_changed(is_first_person: bool)

@export var player_body: CharacterBody3D
@export var visual_rig: Node3D
@export var first_person_pivot: Node3D
@export var first_person_camera: Camera3D
@export var first_person_claw: Node3D
@export var third_person_pivot: Node3D
@export var third_person_arm: SpringArm3D
@export var third_person_camera: Camera3D
@export var mouse_sensitivity: float = 0.0022
@export var min_pitch_deg: float = -78.0
@export var max_pitch_deg: float = 78.0

var look_locked: bool = false

var _pitch: float = 0.0
var _is_first_person: bool = true


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_apply_camera_mode()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return

	if event is InputEventMouseButton:
		var mouse_btn: InputEventMouseButton = event
		if mouse_btn.pressed and mouse_btn.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()
			return

	if event.is_action_pressed(&"toggle_camera"):
		_is_first_person = not _is_first_person
		_apply_camera_mode()
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not look_locked:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		if player_body != null:
			player_body.rotate_y(-motion.relative.x * mouse_sensitivity)
		var min_rad: float = deg_to_rad(min_pitch_deg)
		var max_rad: float = deg_to_rad(max_pitch_deg)
		_pitch = clampf(_pitch - motion.relative.y * mouse_sensitivity, min_rad, max_rad)
		if first_person_pivot != null:
			first_person_pivot.rotation.x = _pitch
		if third_person_pivot != null:
			third_person_pivot.rotation.x = _pitch


func is_first_person() -> bool:
	return _is_first_person


func get_active_camera() -> Camera3D:
	return first_person_camera if _is_first_person else third_person_camera


func _apply_camera_mode() -> void:
	if first_person_camera != null:
		first_person_camera.current = _is_first_person
	if third_person_camera != null:
		third_person_camera.current = not _is_first_person
	if visual_rig != null:
		visual_rig.visible = not _is_first_person
	if first_person_claw != null:
		first_person_claw.visible = _is_first_person
	camera_mode_changed.emit(_is_first_person)