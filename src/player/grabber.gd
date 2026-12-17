class_name Grabber
extends Node3D

signal prompt_changed(text: String)
signal auto_orient_changed(enabled: bool)

class SnapCandidate:
	var dist: float
	var marker_a: Marker3D
	var marker_b: Marker3D
	var held_part: PartUnit
	var target_part: PartUnit
	var target_body: ContraptionBody

	func _init(p_dist: float, p_ma: Marker3D, p_mb: Marker3D, p_hp: PartUnit, p_tp: PartUnit, p_tb: ContraptionBody) -> void:
		dist = p_dist
		marker_a = p_ma
		marker_b = p_mb
		held_part = p_hp
		target_part = p_tp
		target_body = p_tb

const LAYER_PARTS: int = 4
const MASK_WORLD_AND_PARTS: int = 5

const SNAP_VALID_COLOR: Color = Color(0.25, 1.0, 0.45, 0.85)
const SNAP_BLOCKED_COLOR: Color = Color(1.0, 0.25, 0.25, 0.9)
const BEAM_ACTIVE_COLOR: Color = Color(0.35, 0.95, 0.72, 0.9)
const BEAM_IMMOBILE_COLOR: Color = Color(1.0, 0.58, 0.15, 0.92)

@export var player_body: CharacterBody3D
@export var hold_origin_pivot: Node3D
@export var camera_rig: CameraRig
@export var claw_muzzle_fp: Node3D
@export var claw_muzzle_tp: Node3D
@export var grab_beam: MeshInstance3D
@export var snap_dot_a: MeshInstance3D
@export var snap_dot_b: MeshInstance3D
@export var snap_link: MeshInstance3D
@export var release_check_area: Area3D

@export var grab_reach: float = 5.0
@export var min_hold_distance: float = 1.85
@export var max_hold_distance: float = 4.8
@export var hold_spring_kp: float = 85.0
@export var hold_spring_kd: float = 18.0
@export var max_beam_accel: float = 24.0
@export var max_claw_force: float = 3400.0
@export var max_claw_torque: float = 360.0
@export var max_ground_reaction_accel: float = 32.0
@export var snap_radius: float = 1.4
@export var auto_orient_snap: bool = true
@export var snap_check_interval: float = 0.07
@export var snap_surface_gap: float = 0.02
@export var max_lift_mass: float = 120.0
@export var min_hold_clearance: float = 1.2
@export var max_tether_distance: float = 7.0
## Opzione solo da Inspector (nessun tasto): se true impedisce di spostare l'oggetto su cui sei sopra.
@export var block_standing_lift: bool = true
@export var stood_on_recover_delay_sec: float = 1.6
@export var recent_grab_memory_sec: float = 4.0
@export var recent_floor_clear_delay_sec: float = 0.35

var _ray_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _ray_hit: PhysicsIntersectRayResult3D = PhysicsIntersectRayResult3D.new()
var _clamp_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _clamp_hit: PhysicsIntersectRayResult3D = PhysicsIntersectRayResult3D.new()
var _shape_query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
var _shape_hit: PhysicsIntersectShapeResult3D = PhysicsIntersectShapeResult3D.new()
var _foot_query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
var _foot_hit: PhysicsIntersectShapeResult3D = PhysicsIntersectShapeResult3D.new()
var _foot_shape: CylinderShape3D = CylinderShape3D.new()
var _cast_query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
var _cast_result: PhysicsCastMotionResult3D = PhysicsCastMotionResult3D.new()
var _rest_result: PhysicsGetRestInfoResult3D = PhysicsGetRestInfoResult3D.new()

var _held_body: ContraptionBody
var _held_part: PartUnit
var _held_immovable: bool = false
var _immovable_reason: StringName = &""
var _held_basis_local: Basis = Basis.IDENTITY
var _hold_distance: float = 2.6

var _hovered_body: ContraptionBody
var _hovered_part: PartUnit

var _snap_target_body: ContraptionBody
var _snap_held_part: PartUnit
var _snap_target_part: PartUnit
var _snap_marker_a: Marker3D
var _snap_marker_b: Marker3D
var _snap_resolved_basis: Basis = Basis.IDENTITY
var _snap_resolved_pos: Vector3 = Vector3.ZERO
var _has_snap: bool = false
var _snap_blocked: bool = false
var _snap_check_timer: float = 0.0
var _snap_mat: StandardMaterial3D
var _beam_mat: StandardMaterial3D

var _frog_mass_kg: float = 25.0
var _player_gravity: float = 19.0
var _recent_parts: Dictionary = {}
var _since_last_grab_or_release: float = 999.0
var _standing_on_recent: bool = false
var _standing_on_held: bool = false
var _stood_on_clear_timer: float = 0.0
var _last_prompt: String = ""


func _ready() -> void:
	_ensure_toggle_action()
	_ray_query.collision_mask = MASK_WORLD_AND_PARTS
	_clamp_query.collision_mask = MASK_WORLD_AND_PARTS
	_shape_query.collision_mask = 7
	_shape_hit.max_intersections = 1
	_foot_shape.radius = 0.36
	_foot_shape.height = 0.20
	_foot_query.shape = _foot_shape
	_foot_hit.max_intersections = 8
	if grab_beam != null:
		grab_beam.visible = false
		if grab_beam.mesh is PrimitiveMesh:
			var beam_prim: PrimitiveMesh = grab_beam.mesh as PrimitiveMesh
			if beam_prim.material is StandardMaterial3D:
				_beam_mat = beam_prim.material as StandardMaterial3D
	if snap_link != null and snap_link.mesh is PrimitiveMesh:
		var prim: PrimitiveMesh = snap_link.mesh as PrimitiveMesh
		if prim.material is StandardMaterial3D:
			_snap_mat = prim.material as StandardMaterial3D
	_hide_snap_preview()
	auto_orient_changed.emit(auto_orient_snap)


func _ensure_toggle_action() -> void:
	if InputMap.has_action(&"toggle_auto_orient"):
		return
	InputMap.add_action(&"toggle_auto_orient")
	var ev: InputEventKey = InputEventKey.new()
	ev.physical_keycode = KEY_T
	InputMap.action_add_event(&"toggle_auto_orient", ev)


func _unhandled_input(event: InputEvent) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return

	if event.is_action_pressed(&"toggle_auto_orient"):
		auto_orient_snap = not auto_orient_snap
		_snap_check_timer = 0.0
		auto_orient_changed.emit(auto_orient_snap)
		return

	if _held_body != null and not _held_immovable:
		var is_advanced: bool = Input.is_action_pressed(&"advanced_mode")
		if camera_rig != null:
			camera_rig.look_locked = is_advanced

		if is_advanced and event is InputEventMouseMotion:
			var motion: InputEventMouseMotion = event as InputEventMouseMotion
			_held_basis_local = Basis(Vector3.UP, -motion.relative.x * 0.007) * _held_basis_local
			_held_basis_local = Basis(Vector3.RIGHT, -motion.relative.y * 0.007) * _held_basis_local
			_held_basis_local = _held_basis_local.orthonormalized()
			_snap_check_timer = 0.0
			return

		if event is InputEventMouseButton:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				_hold_distance = minf(_hold_distance + 0.25, max_hold_distance)
				_snap_check_timer = 0.0
				return
			if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_hold_distance = maxf(_hold_distance - 0.25, min_hold_distance)
				_snap_check_timer = 0.0
				return

		if event.is_action_pressed(&"rotate_piece"):
			var axis: Vector3 = Vector3.RIGHT if Input.is_key_pressed(KEY_SHIFT) else Vector3.UP
			_held_basis_local = (Basis(axis, PI * 0.25) * _held_basis_local).orthonormalized()
			_snap_check_timer = 0.0
			return
	elif camera_rig != null:
		camera_rig.look_locked = false

	if event.is_action_pressed(&"grab"):
		if _held_body != null:
			_release_held()
		elif _hovered_body != null:
			_try_grab_hovered()
		return

	if event.is_action_pressed(&"attach"):
		if _held_body != null:
			if not _held_immovable:
				_try_attach_held()
		elif _hovered_body != null and _hovered_part != null and _hovered_body.get_part_count() > 1:
			var detached_body: ContraptionBody = _hovered_body.detach_part(_hovered_part)
			_mark_body_parts_recent(detached_body)
		return

	if event.is_action_pressed(&"anchor_piece"):
		if _held_body != null:
			var target_to_anchor: ContraptionBody = _held_body
			_release_held()
			target_to_anchor.set_anchored(not target_to_anchor.is_anchored())
		elif _hovered_body != null:
			_hovered_body.set_anchored(not _hovered_body.is_anchored())


func _physics_process(delta: float) -> void:
	if _held_body != null and not is_instance_valid(_held_body):
		_clear_held_state()

	_update_raycast()

	if _held_body != null:
		if _held_immovable:
			var anchor_pos: Vector3 = _held_part.global_position if (_held_part != null and is_instance_valid(_held_part)) else _held_body.global_position
			if _get_hold_origin().distance_to(anchor_pos) > max_tether_distance:
				_release_held()
			else:
				if _immovable_reason == &"stood_on":
					var still_on_block: bool = block_standing_lift and (_is_player_standing_on_body(_held_body) or _check_player_standing_on_held())
					if still_on_block:
						_stood_on_clear_timer = 0.0
					else:
						_stood_on_clear_timer += delta
						if _stood_on_clear_timer >= stood_on_recover_delay_sec:
							_exit_immovable_to_movable()
				if _held_body != null and _held_immovable:
					_hide_snap_preview()
					_update_beam_visual()
				elif _held_body != null:
					_update_held_physics(delta)
		elif block_standing_lift and (_check_player_standing_on_held() or _is_player_landing_on_held()):
			_enter_immovable_grip(&"stood_on")
			_update_beam_visual()
		else:
			_mark_body_parts_recent(_held_body)
			_update_held_physics(delta)
	else:
		if camera_rig != null:
			camera_rig.look_locked = false
		_hide_snap_preview()
		if grab_beam != null:
			grab_beam.visible = false

	_update_recent_memory(delta)
	_refresh_prompt()


func is_holding() -> bool:
	return _held_body != null


func is_body_held(body: Node) -> bool:
	return _held_body != null and body == _held_body


func is_jump_blocked() -> bool:
	return (_held_body != null and _held_immovable) or _standing_on_recent or _standing_on_held


func get_held_lift_mass() -> float:
	if _held_body == null or _held_immovable or not is_instance_valid(_held_body):
		return 0.0
	return _held_body.mass


func configure_player_physics(p_mass_kg: float, p_gravity: float) -> void:
	_frog_mass_kg = maxf(p_mass_kg, 1.0)
	_player_gravity = p_gravity


func notify_player_jump_impulse(jump_dv: Vector3) -> void:
	if _held_body != null and not _held_immovable and is_instance_valid(_held_body):
		_held_body.apply_central_impulse(jump_dv * _held_body.mass)


func is_auto_orient_enabled() -> bool:
	return auto_orient_snap


func _update_raycast() -> void:
	_hovered_body = null
	_hovered_part = null

	if camera_rig == null:
		return
	var cam: Camera3D = camera_rig.get_active_camera()
	if cam == null:
		return

	var cam_pos: Vector3 = cam.global_position
	var cam_fwd: Vector3 = -cam.global_basis.z
	var start_offset: float = 0.0
	if hold_origin_pivot != null:
		start_offset = maxf((hold_origin_pivot.global_position - cam_pos).dot(cam_fwd), 0.0)

	var ray_start: Vector3 = cam_pos + cam_fwd * start_offset
	_ray_query.from = ray_start
	_ray_query.to = ray_start + cam_fwd * grab_reach

	var exclude_rids: Array[RID] = []
	if player_body != null:
		exclude_rids.append(player_body.get_rid())
	if _held_body != null:
		exclude_rids.append(_held_body.get_rid())
	_ray_query.exclude = exclude_rids

	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if not space.intersect_ray_into(_ray_query, _ray_hit):
		return

	var col: Object = _ray_hit.get_collider()
	if col is ContraptionBody:
		var body: ContraptionBody = col as ContraptionBody
		_hovered_body = body
		var owner_id: int = body.shape_find_owner(_ray_hit.get_collider_shape())
		if owner_id >= 0:
			var shape_obj: Object = body.shape_owner_get_owner(owner_id)
			if shape_obj is CollisionShape3D:
				_hovered_part = body.get_part_for_shape(shape_obj as CollisionShape3D)


func _try_grab_hovered() -> void:
	if _hovered_body == null or _hovered_body.is_anchored():
		return
	_held_body = _hovered_body
	_held_part = _hovered_part

	if _held_body.mass >= max_lift_mass:
		_enter_immovable_grip(&"too_heavy")
		return
	if block_standing_lift and _is_player_standing_on_body(_held_body):
		_enter_immovable_grip(&"stood_on")
		return

	_held_immovable = false
	_immovable_reason = &""
	_mark_body_parts_recent(_held_body)
	_held_body.set_held_physics_override(true)

	var origin_pos: Vector3 = _get_hold_origin()
	var dist_to_obj: float = origin_pos.distance_to(_held_body.global_position)
	_hold_distance = clampf(dist_to_obj, min_hold_distance, max_hold_distance)
	_held_basis_local = (player_body.global_basis.inverse() * _held_body.global_basis).orthonormalized()
	_snap_check_timer = 0.0


func _enter_immovable_grip(reason: StringName) -> void:
	if _held_body == null or not is_instance_valid(_held_body):
		return
	if _held_body.collision_mask == 7:
		_held_body.linear_velocity = _held_body.linear_velocity.limit_length(0.5)
		_held_body.angular_velocity = _held_body.angular_velocity.limit_length(0.5)
		_held_body.set_held_physics_override(false)
	_held_immovable = true
	_immovable_reason = reason
	_stood_on_clear_timer = 0.0
	_has_snap = false
	_snap_blocked = false
	if camera_rig != null:
		camera_rig.look_locked = false
	_hide_snap_preview()


func _exit_immovable_to_movable() -> void:
	if _held_body == null or not is_instance_valid(_held_body) or _held_body.is_anchored():
		return
	if _held_body.mass >= max_lift_mass:
		_immovable_reason = &"too_heavy"
		_stood_on_clear_timer = 0.0
		return
	_held_immovable = false
	_immovable_reason = &""
	_stood_on_clear_timer = 0.0
	_mark_body_parts_recent(_held_body)
	_held_body.set_held_physics_override(true)
	var origin_pos: Vector3 = _get_hold_origin()
	_hold_distance = clampf(origin_pos.distance_to(_held_body.global_position), min_hold_distance, max_hold_distance)
	_held_basis_local = (player_body.global_basis.inverse() * _held_body.global_basis).orthonormalized()
	_snap_check_timer = 0.0


func _is_player_standing_on_body(target: ContraptionBody) -> bool:
	if player_body == null or target == null:
		return false
	for i: int in range(player_body.get_slide_collision_count()):
		var col: KinematicCollision3D = player_body.get_slide_collision(i)
		for c_idx: int in range(col.get_collision_count()):
			if col.get_normal(c_idx).y > 0.35 and col.get_collider(c_idx) == target:
				return true
	if player_body.velocity.y > 0.5:
		return false
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	_foot_shape.radius = 0.38
	_foot_shape.height = 0.22
	_foot_query.collision_mask = LAYER_PARTS
	_foot_query.exclude = [player_body.get_rid()]
	_foot_query.transform = Transform3D(Basis.IDENTITY, player_body.global_position + Vector3(0.0, 0.04, 0.0))
	if not space.intersect_shape_into(_foot_query, _foot_hit):
		return false
	for i: int in range(_foot_hit.get_intersection_count()):
		if _foot_hit.get_collider(i) == target:
			return true
	return false


func _is_player_landing_on_held() -> bool:
	if player_body == null or _held_body == null:
		return false
	if player_body.is_on_floor() or player_body.velocity.y > 0.25:
		return false
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	_foot_shape.radius = 0.34
	_foot_shape.height = 0.16
	_foot_query.collision_mask = LAYER_PARTS
	_foot_query.exclude = [player_body.get_rid()]
	_foot_query.transform = Transform3D(Basis.IDENTITY, player_body.global_position + Vector3(0.0, 0.02, 0.0))
	if not space.intersect_shape_into(_foot_query, _foot_hit):
		return false
	for i: int in range(_foot_hit.get_intersection_count()):
		if _foot_hit.get_collider(i) == _held_body:
			return true
	return false


func _release_held() -> void:
	if _held_body != null and is_instance_valid(_held_body) and not _held_immovable:
		_mark_body_parts_recent(_held_body)
		_held_body.linear_velocity = _held_body.linear_velocity.limit_length(8.0)
		_held_body.angular_velocity = _held_body.angular_velocity.limit_length(6.0)
		_held_body.set_held_physics_override(false)
	_clear_held_state()
	_update_standing_state()


func _mark_body_parts_recent(body: ContraptionBody) -> void:
	if body == null or not is_instance_valid(body):
		return
	for part: PartUnit in body.get_parts():
		if is_instance_valid(part):
			_recent_parts[part.get_instance_id()] = recent_grab_memory_sec
	_since_last_grab_or_release = 0.0


func _update_recent_memory(delta: float) -> void:
	_since_last_grab_or_release += delta
	if not _recent_parts.is_empty():
		var expired_ids: Array[int] = []
		for raw_key: Variant in _recent_parts.keys():
			var part_id: int = int(raw_key)
			var remaining: float = float(_recent_parts.get(part_id, 0.0)) - delta
			if remaining <= 0.0:
				expired_ids.append(part_id)
			else:
				_recent_parts[part_id] = remaining
		for part_id: int in expired_ids:
			_recent_parts.erase(part_id)
	else:
		_standing_on_recent = false

	_update_standing_state()


func _update_standing_state() -> void:
	_standing_on_held = _check_player_standing_on_held()
	if _recent_parts.is_empty() or player_body == null:
		_standing_on_recent = false
		return

	var found_recent: bool = false
	var found_non_recent: bool = false

	for i: int in range(player_body.get_slide_collision_count()):
		var col: KinematicCollision3D = player_body.get_slide_collision(i)
		for c_idx: int in range(col.get_collision_count()):
			if col.get_normal(c_idx).y <= 0.35:
				continue
			var col_obj: Object = col.get_collider(c_idx)
			if col_obj is ContraptionBody:
				var body: ContraptionBody = col_obj as ContraptionBody
				var shape_obj: Object = col.get_collider_shape(c_idx)
				var part: PartUnit = body.get_part_for_shape(shape_obj as CollisionShape3D) if shape_obj is CollisionShape3D else null
				if part == null and body.get_part_count() > 0:
					part = body.get_parts()[0]
				if part != null and _recent_parts.has(part.get_instance_id()):
					found_recent = true
				else:
					found_non_recent = true
			else:
				found_non_recent = true

	if player_body.is_on_floor():
		var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
		_foot_shape.radius = 0.32
		_foot_shape.height = 0.14
		_foot_query.collision_mask = MASK_WORLD_AND_PARTS
		_foot_query.exclude = [player_body.get_rid()]
		_foot_query.transform = Transform3D(Basis.IDENTITY, player_body.global_position + Vector3(0.0, 0.01, 0.0))
		if space.intersect_shape_into(_foot_query, _foot_hit):
			for i: int in range(_foot_hit.get_intersection_count()):
				var col_obj: Object = _foot_hit.get_collider(i)
				if col_obj is ContraptionBody:
					var body: ContraptionBody = col_obj as ContraptionBody
					var shape_idx: int = _foot_hit.get_collider_shape(i)
					var owner_id: int = body.shape_find_owner(shape_idx)
					var part: PartUnit = null
					if owner_id >= 0:
						var shape_obj: Object = body.shape_owner_get_owner(owner_id)
						if shape_obj is CollisionShape3D:
							part = body.get_part_for_shape(shape_obj as CollisionShape3D)
					if part == null and body.get_part_count() > 0:
						part = body.get_parts()[0]
					if part != null and _recent_parts.has(part.get_instance_id()):
						found_recent = true
					else:
						found_non_recent = true
				else:
					found_non_recent = true

	if found_recent:
		_standing_on_recent = true
	elif found_non_recent and player_body.is_on_floor():
		_standing_on_recent = false
		if _since_last_grab_or_release >= recent_floor_clear_delay_sec:
			_recent_parts.clear()
	elif player_body.is_on_floor():
		_standing_on_recent = false


func _clear_held_state() -> void:
	_held_body = null
	_held_part = null
	_held_immovable = false
	_immovable_reason = &""
	_standing_on_held = false
	_stood_on_clear_timer = 0.0
	_has_snap = false
	_snap_blocked = false
	_snap_target_body = null
	_snap_held_part = null
	_snap_target_part = null
	_snap_marker_a = null
	_snap_marker_b = null
	if camera_rig != null:
		camera_rig.look_locked = false
	_hide_snap_preview()
	if grab_beam != null:
		grab_beam.visible = false


func _get_hold_origin() -> Vector3:
	if hold_origin_pivot != null:
		return hold_origin_pivot.global_position
	var cam: Camera3D = camera_rig.get_active_camera()
	return cam.global_position if cam != null else global_position


func _update_held_physics(delta: float) -> void:
	var cam: Camera3D = camera_rig.get_active_camera()
	if cam == null:
		return

	var origin_pos: Vector3 = _get_hold_origin()
	if origin_pos.distance_to(_held_body.global_position) > max_tether_distance:
		_release_held()
		return

	var cam_fwd: Vector3 = -cam.global_basis.z
	var effective_dist: float = _hold_distance
	_clamp_query.from = origin_pos
	_clamp_query.to = origin_pos + cam_fwd * _hold_distance
	var clamp_exclude: Array[RID] = [_held_body.get_rid()]
	if player_body != null:
		clamp_exclude.append(player_body.get_rid())
	_clamp_query.exclude = clamp_exclude
	var hit_vertical_wall: bool = false
	if get_world_3d().direct_space_state.intersect_ray_into(_clamp_query, _clamp_hit):
		if absf(_clamp_hit.get_normal().y) <= 0.55:
			hit_vertical_wall = true
			var hit_dist: float = origin_pos.distance_to(_clamp_hit.get_position())
			effective_dist = clampf(hit_dist - 0.55, 0.9, _hold_distance)

	var desired_pos: Vector3 = origin_pos + cam_fwd * effective_dist
	if player_body != null:
		var p_pos: Vector3 = player_body.global_position
		if desired_pos.y > p_pos.y - 0.15 and desired_pos.y < p_pos.y + 1.55:
			var clearance: float = minf(min_hold_clearance, effective_dist) if hit_vertical_wall else min_hold_clearance
			var horiz: Vector3 = Vector3(desired_pos.x - p_pos.x, 0.0, desired_pos.z - p_pos.z)
			var h_len: float = horiz.length()
			if h_len < clearance:
				var horiz_fwd: Vector3 = Vector3(cam_fwd.x, 0.0, cam_fwd.z)
				var push_dir: Vector3 = horiz.normalized() if h_len > 0.05 else (horiz_fwd.normalized() if horiz_fwd.length_squared() > 0.01 else -player_body.global_basis.z)
				desired_pos.x = p_pos.x + push_dir.x * clearance
				desired_pos.z = p_pos.z + push_dir.z * clearance

	var target_pos: Vector3 = _resolve_safe_target_pos(desired_pos)
	var target_basis: Basis = (player_body.global_basis * _held_basis_local).orthonormalized()

	var body_state: PhysicsDirectBodyState3D = PhysicsServer3D.body_get_direct_state(_held_body.get_rid())
	var body_gravity: Vector3 = body_state.total_gravity if body_state != null else Vector3(0.0, -9.8, 0.0)
	var contact_count: int = body_state.get_contact_count() if body_state != null else 0
	var kp_eff: float = hold_spring_kp * (0.55 if contact_count > 0 else 1.0)
	var torque_mult: float = 0.12 if contact_count > 0 else 1.0

	var pos_err: Vector3 = target_pos - _held_body.global_position
	var max_beam_force: float = minf(max_claw_force, maxf(_held_body.mass * max_beam_accel, 50.0))
	if _is_player_on_non_held_floor():
		var vel_err: Vector3 = player_body.velocity - _held_body.linear_velocity
		var desired_accel: Vector3 = -body_gravity + pos_err * kp_eff + vel_err * hold_spring_kd
		var beam_force: Vector3 = (_held_body.mass * desired_accel).limit_length(max_beam_force)
		_held_body.apply_central_force(beam_force)
		var reaction_xz: Vector3 = (Vector3(-beam_force.x, 0.0, -beam_force.z) / _frog_mass_kg).limit_length(max_ground_reaction_accel)
		player_body.velocity.x += reaction_xz.x * delta
		player_body.velocity.z += reaction_xz.z * delta
	elif player_body != null:
		var vel_err: Vector3 = player_body.velocity - _held_body.linear_velocity
		var m_red: float = (_frog_mass_kg * _held_body.mass) / maxf(_frog_mass_kg + _held_body.mass, 0.1)
		var beam_force: Vector3 = (m_red * (pos_err * kp_eff + vel_err * hold_spring_kd)).limit_length(max_beam_force)
		_held_body.apply_central_force(beam_force)
		var reaction_y: float = minf(-beam_force.y, 0.0)
		var reaction_xz: Vector3 = Vector3(-beam_force.x, 0.0, -beam_force.z) * 0.45
		player_body.velocity += (Vector3(reaction_xz.x, reaction_y, reaction_xz.z) / _frog_mass_kg) * delta

	var current_q: Quaternion = _held_body.global_basis.get_rotation_quaternion().normalized()
	var target_q: Quaternion = target_basis.get_rotation_quaternion().normalized()
	if current_q.dot(target_q) < 0.0:
		target_q = -target_q
	var diff_q: Quaternion = target_q * current_q.inverse()
	var angle: float = diff_q.get_angle()
	var axis: Vector3 = diff_q.get_axis()
	var rot_err: Vector3 = axis.normalized() * angle if (angle > 0.002 and axis.length_squared() > 0.0001) else Vector3.ZERO
	var ang_damp_gain: float = 28.0 if contact_count > 0 else 20.0
	var alpha_des: Vector3 = (rot_err * 110.0 - _held_body.angular_velocity * ang_damp_gain).limit_length(36.0)
	var inv_i: Basis = _held_body.get_inverse_inertia_tensor()
	var torque: Vector3 = inv_i.inverse() * alpha_des if absf(inv_i.determinant()) > 1e-10 else (_held_body.mass * 0.25 * alpha_des)
	var max_torque: float = minf(max_claw_torque, maxf(_held_body.mass * 11.0, 24.0)) * torque_mult
	_held_body.apply_torque(torque.limit_length(max_torque))

	_snap_check_timer -= delta
	if _snap_check_timer <= 0.0:
		_snap_check_timer = snap_check_interval
		_evaluate_glue_preview()
	elif _has_snap and _snap_marker_a != null and _snap_marker_b != null:
		_show_snap_preview(_snap_marker_a.global_position, _snap_marker_b.global_position, _snap_blocked)

	_update_beam_visual()


func _resolve_safe_target_pos(desired_pos: Vector3) -> Vector3:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	_cast_query.collision_mask = 7
	_cast_query.margin = 0.01

	var cur_pos: Vector3 = _held_body.global_position
	var cur_basis: Basis = _held_body.global_basis
	var remaining: Vector3 = desired_pos - cur_pos
	if remaining.length_squared() < 0.0001:
		return desired_pos

	var rest_exclude: Array[RID] = [_held_body.get_rid()]
	for _iter: int in range(3):
		_cast_query.exclude = rest_exclude
		var stripped_any: bool = false
		for part: PartUnit in _held_body.get_parts():
			for shape_node: CollisionShape3D in part.get_collision_shapes():
				if shape_node.shape == null:
					continue
				_cast_query.shape = shape_node.shape
				_cast_query.transform = Transform3D(cur_basis, cur_pos) * shape_node.transform
				_cast_query.motion = Vector3.ZERO
				if space.get_rest_info_into(_cast_query, _rest_result):
					var n: Vector3 = _rest_result.get_normal()
					if n.length_squared() > 0.01 and remaining.dot(n) < 0.0:
						remaining -= n * remaining.dot(n)
					var hit_rid: RID = _rest_result.get_collider_rid()
					if hit_rid.is_valid() and not rest_exclude.has(hit_rid):
						rest_exclude.append(hit_rid)
						stripped_any = true
		if not stripped_any:
			break

	if remaining.length_squared() < 0.0001:
		return cur_pos

	_cast_query.margin = 0.0
	_cast_query.exclude = [_held_body.get_rid()]
	var min_safe: float = 1.0
	var hit_normal: Vector3 = Vector3.ZERO
	for part: PartUnit in _held_body.get_parts():
		for shape_node: CollisionShape3D in part.get_collision_shapes():
			if shape_node.shape == null:
				continue
			_cast_query.shape = shape_node.shape
			_cast_query.transform = Transform3D(cur_basis, cur_pos) * shape_node.transform
			_cast_query.motion = remaining
			if space.cast_motion_into(_cast_query, _cast_result):
				var s: float = _cast_result.get_safe_fraction()
				if s < min_safe:
					min_safe = s
					var u: float = _cast_result.get_unsafe_fraction()
					_cast_query.transform = Transform3D(cur_basis, cur_pos + remaining * u) * shape_node.transform
					_cast_query.motion = Vector3.ZERO
					if space.get_rest_info_into(_cast_query, _rest_result):
						hit_normal = _rest_result.get_normal()

	if min_safe >= 0.999:
		return cur_pos + remaining

	var safe_pos: Vector3 = cur_pos + remaining * maxf(min_safe - 0.01, 0.0)
	var leftover: Vector3 = remaining * (1.0 - min_safe)
	if hit_normal.length_squared() > 0.01 and leftover.dot(hit_normal) < 0.0:
		leftover -= hit_normal * leftover.dot(hit_normal)
	if leftover.length_squared() < 0.0001:
		return safe_pos

	var slide_safe: float = 1.0
	for part: PartUnit in _held_body.get_parts():
		for shape_node: CollisionShape3D in part.get_collision_shapes():
			if shape_node.shape == null:
				continue
			_cast_query.shape = shape_node.shape
			_cast_query.transform = Transform3D(cur_basis, safe_pos) * shape_node.transform
			_cast_query.motion = leftover
			if space.cast_motion_into(_cast_query, _cast_result):
				slide_safe = minf(slide_safe, _cast_result.get_safe_fraction())

	return safe_pos + leftover * maxf(slide_safe - 0.01, 0.0)


func _check_player_standing_on_held() -> bool:
	if _held_body == null or player_body == null or not is_instance_valid(_held_body):
		return false
	for i: int in range(player_body.get_slide_collision_count()):
		var col: KinematicCollision3D = player_body.get_slide_collision(i)
		for c_idx: int in range(col.get_collision_count()):
			if col.get_normal(c_idx).y > 0.35 and col.get_collider(c_idx) == _held_body:
				return true
	return false


func _is_player_on_non_held_floor() -> bool:
	if player_body == null or not player_body.is_on_floor():
		return false
	for i: int in range(player_body.get_slide_collision_count()):
		var col: KinematicCollision3D = player_body.get_slide_collision(i)
		for c_idx: int in range(col.get_collision_count()):
			if col.get_normal(c_idx).y > 0.35 and col.get_collider(c_idx) != _held_body:
				return true
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	_foot_shape.radius = 0.34
	_foot_shape.height = 0.16
	_foot_query.collision_mask = MASK_WORLD_AND_PARTS
	var excl: Array[RID] = [player_body.get_rid()]
	if _held_body != null and is_instance_valid(_held_body):
		excl.append(_held_body.get_rid())
	_foot_query.exclude = excl
	_foot_query.transform = Transform3D(Basis.IDENTITY, player_body.global_position + Vector3(0.0, 0.01, 0.0))
	return space.intersect_shape_into(_foot_query, _foot_hit)


func _evaluate_glue_preview() -> void:
	_has_snap = false
	_snap_blocked = false
	_snap_target_body = null
	_snap_held_part = null
	_snap_target_part = null
	_snap_marker_a = null
	_snap_marker_b = null

	if Input.is_action_pressed(&"advanced_mode"):
		_hide_snap_preview()
		return

	if not auto_orient_snap:
		_evaluate_simple_snap_preview()
		return

	var candidates: Array[SnapCandidate] = _collect_snap_candidates()
	if candidates.is_empty():
		_hide_snap_preview()
		return

	var max_to_test: int = mini(candidates.size(), 8)
	for idx: int in range(max_to_test):
		var cand: SnapCandidate = candidates[idx]
		if _try_find_non_overlapping_pose(cand.marker_a, cand.held_part, cand.marker_b, cand.target_part):
			_has_snap = true
			_snap_blocked = false
			_snap_target_body = cand.target_body
			_snap_held_part = cand.held_part
			_snap_target_part = cand.target_part
			_snap_marker_a = cand.marker_a
			_snap_marker_b = cand.marker_b
			_show_snap_preview(cand.marker_a.global_position, cand.marker_b.global_position, false)
			return

	var fallback: SnapCandidate = candidates[0]
	_has_snap = true
	_snap_blocked = true
	_snap_target_body = fallback.target_body
	_snap_held_part = fallback.held_part
	_snap_target_part = fallback.target_part
	_snap_marker_a = fallback.marker_a
	_snap_marker_b = fallback.marker_b
	_show_snap_preview(_snap_marker_a.global_position, _snap_marker_b.global_position, true)


func _evaluate_simple_snap_preview() -> void:
	var candidates: Array[SnapCandidate] = _collect_snap_candidates()
	if candidates.is_empty():
		_hide_snap_preview()
		return

	var first_compat: SnapCandidate = null
	var max_to_test: int = mini(candidates.size(), 12)
	var back_offs: Array[float] = [0.0, 0.03, 0.07, 0.12]
	var cur_basis: Basis = _held_body.global_basis
	var cur_pos: Vector3 = _held_body.global_position

	for idx: int in range(max_to_test):
		var cand: SnapCandidate = candidates[idx]
		var out_a: Vector3 = cand.held_part.get_marker_outward_normal(cand.marker_a)
		var out_b: Vector3 = cand.target_part.get_marker_outward_normal(cand.marker_b)
		if out_a.dot(out_b) > 0.35:
			continue
		if first_compat == null:
			first_compat = cand
		for extra_gap: float in back_offs:
			var exact_delta: Vector3 = (cand.marker_b.global_position - cand.marker_a.global_position) + (out_b * (snap_surface_gap + extra_gap))
			var cand_pos: Vector3 = cur_pos + exact_delta
			if not _body_overlaps_world_at(Transform3D(cur_basis, cand_pos)):
				_has_snap = true
				_snap_blocked = false
				_snap_target_body = cand.target_body
				_snap_held_part = cand.held_part
				_snap_target_part = cand.target_part
				_snap_marker_a = cand.marker_a
				_snap_marker_b = cand.marker_b
				_snap_resolved_basis = cur_basis
				_snap_resolved_pos = cand_pos
				_show_snap_preview(cand.marker_a.global_position, cand.marker_b.global_position, false)
				return

	var fallback: SnapCandidate = first_compat if first_compat != null else candidates[0]
	_has_snap = true
	_snap_blocked = true
	_snap_target_body = fallback.target_body
	_snap_held_part = fallback.held_part
	_snap_target_part = fallback.target_part
	_snap_marker_a = fallback.marker_a
	_snap_marker_b = fallback.marker_b
	_show_snap_preview(_snap_marker_a.global_position, _snap_marker_b.global_position, true)


func _collect_snap_candidates() -> Array[SnapCandidate]:
	var list: Array[SnapCandidate] = []
	var all_bodies: Array[Node] = get_tree().get_nodes_in_group(&"contraptions")
	for node: Node in all_bodies:
		if not (node is ContraptionBody) or node == _held_body:
			continue
		var other_body: ContraptionBody = node as ContraptionBody
		if other_body.global_position.distance_to(_held_body.global_position) > 8.0:
			continue

		for held_part: PartUnit in _held_body.get_parts():
			for marker_a: Marker3D in held_part.get_snap_points():
				var pos_a: Vector3 = marker_a.global_position
				for other_part: PartUnit in other_body.get_parts():
					for marker_b: Marker3D in other_part.get_snap_points():
						var dist: float = pos_a.distance_to(marker_b.global_position)
						if dist < snap_radius:
							list.append(SnapCandidate.new(dist, marker_a, marker_b, held_part, other_part, other_body))

	list.sort_custom(func(a: SnapCandidate, b: SnapCandidate) -> bool:
		return a.dist < b.dist
	)
	return list


func _try_find_non_overlapping_pose(marker_a: Marker3D, held_part: PartUnit, marker_b: Marker3D, target_part: PartUnit) -> bool:
	var out_b: Vector3 = target_part.get_marker_outward_normal(marker_b)
	var out_a_world: Vector3 = held_part.get_marker_outward_normal(marker_a)
	if out_b.length_squared() < 0.001 or out_a_world.length_squared() < 0.001:
		return false

	var q_align: Quaternion = _shortest_arc_quat(out_a_world, -out_b)
	var base_basis: Basis = (Basis(q_align) * _held_body.global_basis).orthonormalized()
	var local_a_in_body: Vector3 = _held_body.to_local(marker_a.global_position)

	var twists: Array[float] = [0.0, PI * 0.5, -PI * 0.5, PI]
	for twist: float in twists:
		var cand_basis: Basis = (Basis(out_b, twist) * base_basis).orthonormalized()
		var cand_pos: Vector3 = marker_b.global_position - (cand_basis * local_a_in_body) + (out_b * snap_surface_gap)
		var cand_xform: Transform3D = Transform3D(cand_basis, cand_pos)
		if not _body_overlaps_world_at(cand_xform):
			_snap_resolved_basis = cand_basis
			_snap_resolved_pos = cand_pos
			return true

	return false


func _body_overlaps_world_at(cand_xform: Transform3D) -> bool:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var exclude_rids: Array[RID] = [_held_body.get_rid()]
	_shape_query.exclude = exclude_rids

	for part: PartUnit in _held_body.get_parts():
		for shape_node: CollisionShape3D in part.get_collision_shapes():
			if shape_node.shape == null:
				continue
			_shape_query.shape = shape_node.shape
			_shape_query.transform = cand_xform * shape_node.transform
			if space.intersect_shape_into(_shape_query, _shape_hit):
				return true
	return false


func _shortest_arc_quat(from_dir: Vector3, to_dir: Vector3) -> Quaternion:
	var f: Vector3 = from_dir.normalized()
	var t: Vector3 = to_dir.normalized()
	var dot_val: float = f.dot(t)
	if dot_val > 0.9999:
		return Quaternion.IDENTITY
	if dot_val < -0.9999:
		var perp: Vector3 = Vector3.UP if absf(f.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
		var ortho_axis: Vector3 = f.cross(perp).normalized()
		return Quaternion(ortho_axis, PI)
	return Quaternion(f, t)


func _show_snap_preview(pos_a: Vector3, pos_b: Vector3, blocked: bool) -> void:
	if _snap_mat != null:
		_snap_mat.albedo_color = SNAP_BLOCKED_COLOR if blocked else SNAP_VALID_COLOR
	if snap_dot_a != null:
		snap_dot_a.visible = true
		snap_dot_a.global_position = pos_a
	if snap_dot_b != null:
		snap_dot_b.visible = true
		snap_dot_b.global_position = pos_b
	if snap_link != null:
		var delta_vec: Vector3 = pos_b - pos_a
		var dist: float = delta_vec.length()
		if dist > 0.02:
			var dir: Vector3 = delta_vec / dist
			var up_ref: Vector3 = Vector3.FORWARD if absf(dir.dot(Vector3.UP)) > 0.98 else Vector3.UP
			snap_link.visible = true
			snap_link.global_position = (pos_a + pos_b) * 0.5
			snap_link.look_at(pos_b, up_ref)
			snap_link.scale = Vector3(1.0, 1.0, dist)
		else:
			snap_link.visible = false


func _hide_snap_preview() -> void:
	if snap_dot_a != null:
		snap_dot_a.visible = false
	if snap_dot_b != null:
		snap_dot_b.visible = false
	if snap_link != null:
		snap_link.visible = false


func _try_attach_held() -> void:
	if _has_snap and _snap_blocked:
		return

	var target_body: ContraptionBody = null
	var target_part: PartUnit = null
	var held_part: PartUnit = null

	if _has_snap and _snap_target_body != null and is_instance_valid(_snap_target_body) and _snap_marker_a != null and _snap_marker_b != null:
		target_body = _snap_target_body
		target_part = _snap_target_part
		held_part = _snap_held_part
		var snap_xform: Transform3D = Transform3D(_snap_resolved_basis, _snap_resolved_pos)
		if _body_overlaps_world_at(snap_xform):
			_snap_blocked = true
			return
		_held_body.global_transform = snap_xform
		_held_body.linear_velocity = Vector3.ZERO
		_held_body.angular_velocity = Vector3.ZERO
	else:
		for col_node: Node3D in _held_body.get_colliding_bodies():
			if col_node is ContraptionBody and col_node != _held_body:
				target_body = col_node as ContraptionBody
				break
		if target_body == null and _hovered_body != null and _hovered_body != _held_body:
			if _ray_hit.get_position().distance_to(_held_body.global_position) < 2.2:
				target_body = _hovered_body
				target_part = _hovered_part

		if target_body != null and target_part == null:
			target_part = _find_closest_part(target_body, _held_body.global_position)
		if target_body != null and held_part == null:
			held_part = _find_closest_part(_held_body, target_body.global_position)

	if target_body == null:
		return

	var body_to_merge: ContraptionBody = _held_body
	_mark_body_parts_recent(body_to_merge)
	_clear_held_state()
	body_to_merge.set_held_physics_override(false)
	target_body.merge_from(body_to_merge, target_part, held_part, &"glue")
	_update_standing_state()


func _find_closest_part(body: ContraptionBody, world_pos: Vector3) -> PartUnit:
	var best: PartUnit = null
	var best_d: float = INF
	for part: PartUnit in body.get_parts():
		var d: float = part.global_position.distance_squared_to(world_pos)
		if d < best_d:
			best_d = d
			best = part
	return best


func _update_beam_visual() -> void:
	if grab_beam == null:
		return
	var muzzle: Node3D = claw_muzzle_fp if (camera_rig != null and camera_rig.is_first_person()) else claw_muzzle_tp
	if muzzle == null:
		grab_beam.visible = false
		return

	if _beam_mat != null:
		_beam_mat.albedo_color = BEAM_IMMOBILE_COLOR if _held_immovable else BEAM_ACTIVE_COLOR

	var start_pos: Vector3 = muzzle.global_position
	var end_pos: Vector3 = _held_part.global_position if (_held_immovable and _held_part != null and is_instance_valid(_held_part)) else _held_body.global_position
	var delta_vec: Vector3 = end_pos - start_pos
	var dist: float = delta_vec.length()
	if dist < 0.05:
		grab_beam.visible = false
		return

	var dir: Vector3 = delta_vec / dist
	var up_ref: Vector3 = Vector3.FORWARD if absf(dir.dot(Vector3.UP)) > 0.98 else Vector3.UP
	grab_beam.global_position = (start_pos + end_pos) * 0.5
	grab_beam.look_at(end_pos, up_ref)
	grab_beam.scale = Vector3(1.0, 1.0, dist)
	grab_beam.visible = true


func _refresh_prompt() -> void:
	var prompt: String = ""
	if _held_body != null:
		if _held_immovable:
			var reason_txt: String = "Troppo pesante (%.0f kg)" % _held_body.mass if _immovable_reason == &"too_heavy" else "Ci sei sopra (%.0f kg)" % _held_body.mass
			if _immovable_reason == &"stood_on" and _stood_on_clear_timer > 0.05:
				reason_txt = "Sceso da (%.0f kg) — riattiva tra %.1fs" % [_held_body.mass, maxf(stood_on_recover_delay_sec - _stood_on_clear_timer, 0.0)]
			prompt = "%s — [Click Sx/E] Lascia | Non spostabile, puoi solo incollarci altro | Salto bloccato | [G] Ancora" % reason_txt
		else:
			var snap_note: String = ""
			if _has_snap:
				snap_note = " | BLOCCATO (compenetra!)" if _snap_blocked else " | [Click Dx/F] INCOLLA (Snap!)"
			else:
				snap_note = " | [Click Dx/F] Incolla"
			var held_jump_txt: String = " | [Salto bloccato]" if _standing_on_held else ""
			prompt = "(%.0f kg) [Click Sx/E] Lascia%s%s | [R] Ruota 45° | [Alt] Libero | [T] Auto-Orienta | [G] Ancora" % [_held_body.mass, snap_note, held_jump_txt]
	elif _hovered_body != null:
		var p_name: String = _hovered_part.part_name if _hovered_part != null else "Oggetto"
		var count: int = _hovered_body.get_part_count()
		var group_txt: String = " (%d pezzi)" % count if count > 1 else ""
		var anchor_txt: String = " [ANCORATO]" if _hovered_body.is_anchored() else ""
		var grab_txt: String = "" if _hovered_body.is_anchored() else "[Click Sx/E] Afferra | "
		var detach_txt: String = "[Click Dx/F] Stacca pezzo | " if count > 1 else ""
		var recent_txt: String = " | [Salto bloccato]" if _standing_on_recent else ""
		prompt = "%s%s%s — %s%s[G] Chiodo%s" % [p_name, group_txt, anchor_txt, grab_txt, detach_txt, recent_txt]
	elif _standing_on_recent:
		prompt = "Superficie appena rilasciata — salto bloccato (scendi o attendi)"

	if prompt != _last_prompt:
		_last_prompt = prompt
		prompt_changed.emit(prompt)