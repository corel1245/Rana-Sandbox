class_name PlayerController
extends CharacterBody3D

signal jump_charge_changed(ratio: float)

@export var walk_speed: float = 6.5
@export var charge_speed_factor: float = 0.55
@export var ground_accel: float = 44.0
@export var ground_decel: float = 38.0
@export var air_accel: float = 24.0
@export var air_decel: float = 6.0
@export var min_jump_velocity: float = 6.4
@export var max_jump_velocity: float = 13.0
@export var charge_duration: float = 0.45
@export var forward_hop_boost: float = 2.0
@export var coyote_time: float = 0.14
@export var gravity: float = 19.0
@export var frog_mass_kg: float = 25.0
@export var min_micro_hop_velocity: float = 2.4
@export var push_strength: float = 6.0

@export var visual_rig: Node3D
@export var foot_left: Node3D
@export var foot_right: Node3D
@export var first_person_claw: Node3D
@export var camera_rig: CameraRig
@export var grabber: Grabber

var _coyote_timer: float = 0.0
var _is_charging_jump: bool = false
var _jump_charge: float = 0.0
var _walk_phase: float = 0.0
var _foot_left_base: Vector3 = Vector3.ZERO
var _foot_right_base: Vector3 = Vector3.ZERO
var _fp_claw_base: Vector3 = Vector3.ZERO
var _floor_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _floor_hit: PhysicsIntersectRayResult3D = PhysicsIntersectRayResult3D.new()


func _ready() -> void:
	platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_DO_NOTHING
	_floor_query.collision_mask = 5
	_floor_query.exclude = [get_rid()]
	if grabber != null:
		grabber.configure_player_physics(frog_mass_kg, gravity)
	if foot_left != null:
		_foot_left_base = foot_left.position
	if foot_right != null:
		_foot_right_base = foot_right.position
	if first_person_claw != null:
		_fp_claw_base = first_person_claw.position


func _physics_process(delta: float) -> void:
	if is_on_floor():
		_coyote_timer = coyote_time
	else:
		_coyote_timer = maxf(_coyote_timer - delta, 0.0)
		velocity.y -= gravity * delta

	var input_dir: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	var wish_dir: Vector3 = (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()

	var held_mass: float = 0.0
	var jump_blocked: bool = false
	if grabber != null:
		jump_blocked = grabber.is_jump_blocked()
		if jump_blocked:
			_coyote_timer = 0.0
		held_mass = grabber.get_held_lift_mass()

	var total_mass: float = maxf(frog_mass_kg + held_mass, 1.0)
	var mass_ratio: float = clampf(frog_mass_kg / total_mass, 0.08, 1.0)
	var speed_mult: float = sqrt(mass_ratio)
	var eff_min_jump: float = maxf(min_jump_velocity * mass_ratio, min_micro_hop_velocity)
	var eff_max_jump: float = maxf(max_jump_velocity * mass_ratio, eff_min_jump)
	var max_charge_allowed: float = 0.0 if eff_max_jump <= eff_min_jump + 0.15 else 1.0

	_handle_jump_input(delta, wish_dir, jump_blocked, eff_min_jump, eff_max_jump, mass_ratio, max_charge_allowed)

	var floor_friction: float = 1.0
	if is_on_floor():
		var floor_mat: PhysicsMaterial = _sample_floor_material()
		if floor_mat != null:
			floor_friction = floor_mat.friction

	var max_spd: float = walk_speed * speed_mult * (charge_speed_factor if _is_charging_jump else 1.0)
	var target_vel: Vector3 = wish_dir * max_spd
	var accel: float = _pick_acceleration(wish_dir, floor_friction)
	velocity.x = move_toward(velocity.x, target_vel.x, accel * delta)
	velocity.z = move_toward(velocity.z, target_vel.z, accel * delta)

	var pre_move_vy: float = velocity.y
	move_and_slide()
	_push_away_rigid_bodies(delta, total_mass)

	if is_on_floor() and pre_move_vy < -1.8 and not _is_charging_jump:
		var land_mat: PhysicsMaterial = _sample_floor_material()
		if land_mat != null and land_mat.bounce >= 0.5:
			var bounce_vy: float = absf(pre_move_vy) * land_mat.bounce
			if bounce_vy >= 2.0:
				velocity.y = minf(bounce_vy, 16.0)
				_coyote_timer = 0.0

	_update_visuals(delta)


func _handle_jump_input(delta: float, wish_dir: Vector3, jump_blocked: bool, eff_min_jump: float, eff_max_jump: float, mass_ratio: float, max_charge_allowed: float) -> void:
	if jump_blocked:
		if _is_charging_jump:
			_is_charging_jump = false
			_jump_charge = 0.0
			jump_charge_changed.emit(0.0)
		return

	var can_jump: bool = is_on_floor() or _coyote_timer > 0.0

	if Input.is_action_just_pressed(&"jump") and can_jump:
		if max_charge_allowed <= 0.05:
			_jump_charge = 0.0
			_perform_jump(wish_dir, eff_min_jump, eff_max_jump, mass_ratio)
			return
		_is_charging_jump = true
		_jump_charge = 0.0

	if not _is_charging_jump:
		return

	if Input.is_action_pressed(&"jump") and can_jump:
		_jump_charge = minf(_jump_charge + delta / charge_duration, max_charge_allowed)
		jump_charge_changed.emit(_jump_charge)
		return

	if can_jump:
		_perform_jump(wish_dir, eff_min_jump, eff_max_jump, mass_ratio)

	_is_charging_jump = false
	_jump_charge = 0.0
	jump_charge_changed.emit(0.0)


func _perform_jump(wish_dir: Vector3, eff_min_jump: float, eff_max_jump: float, mass_ratio: float) -> void:
	var prev_vel: Vector3 = velocity
	velocity.y = lerpf(eff_min_jump, eff_max_jump, _jump_charge)
	if wish_dir != Vector3.ZERO:
		var hop: float = lerpf(0.0, forward_hop_boost * mass_ratio, _jump_charge)
		velocity.x += wish_dir.x * hop
		velocity.z += wish_dir.z * hop
	_coyote_timer = 0.0
	if grabber != null:
		grabber.notify_player_jump_impulse(velocity - prev_vel)
	if visual_rig != null:
		visual_rig.scale = Vector3(0.88, 1.18, 0.88)


func _pick_acceleration(wish_dir: Vector3, floor_friction: float) -> float:
	if is_on_floor():
		if wish_dir != Vector3.ZERO:
			var accel_grip: float = clampf(floor_friction * 2.0, 0.18, 1.0)
			return ground_accel * accel_grip
		var decel_grip: float = clampf(floor_friction * 1.5, 0.035, 1.0)
		return ground_decel * decel_grip
	return air_accel if wish_dir != Vector3.ZERO else air_decel


func _push_away_rigid_bodies(delta: float, effective_mass: float) -> void:
	for i: int in range(get_slide_collision_count()):
		var col: KinematicCollision3D = get_slide_collision(i)
		var collider: Object = col.get_collider()
		if collider is RigidBody3D:
			var rb: RigidBody3D = collider as RigidBody3D
			if rb.freeze:
				continue
			if grabber != null and grabber.is_body_held(rb):
				continue
			var normal: Vector3 = col.get_normal()
			if absf(normal.y) > 0.35:
				continue
			var push_dir: Vector3 = Vector3(-normal.x, 0.0, -normal.z).normalized()
			if push_dir.length_squared() < 0.01:
				continue
			var vel_diff: float = maxf(velocity.dot(push_dir) - rb.linear_velocity.dot(push_dir), 0.0)
			if vel_diff <= 0.02:
				continue
			var push_ratio: float = clampf(effective_mass / maxf(rb.mass, 0.1), 0.05, 1.2)
			if push_ratio < 0.15:
				continue
			var impulse_mag: float = vel_diff * rb.mass * push_ratio * push_strength * delta
			rb.apply_central_impulse(push_dir * impulse_mag)


func _sample_floor_material() -> PhysicsMaterial:
	for i: int in range(get_slide_collision_count()):
		var col: KinematicCollision3D = get_slide_collision(i)
		if col.get_normal().y > 0.65:
			var mat: PhysicsMaterial = _extract_physics_material(col.get_collider(), col.get_collider_shape())
			if mat != null:
				return mat
	_floor_query.from = global_position + Vector3(0.0, 0.25, 0.0)
	_floor_query.to = global_position + Vector3(0.0, -0.25, 0.0)
	if get_world_3d().direct_space_state.intersect_ray_into(_floor_query, _floor_hit):
		var col_obj: Object = _floor_hit.get_collider()
		var shape_obj: Object = null
		if col_obj is ContraptionBody:
			var body: ContraptionBody = col_obj as ContraptionBody
			var owner_id: int = body.shape_find_owner(_floor_hit.get_collider_shape())
			if owner_id >= 0:
				shape_obj = body.shape_owner_get_owner(owner_id)
		return _extract_physics_material(col_obj, shape_obj)
	return null


func _extract_physics_material(col_obj: Object, shape_obj: Object = null) -> PhysicsMaterial:
	if col_obj is ContraptionBody:
		var cb: ContraptionBody = col_obj as ContraptionBody
		if shape_obj is CollisionShape3D:
			var part: PartUnit = cb.get_part_for_shape(shape_obj as CollisionShape3D)
			if part != null and part.physics_material != null:
				return part.physics_material
		return cb.physics_material_override
	if col_obj is RigidBody3D:
		var rb: RigidBody3D = col_obj as RigidBody3D
		return rb.physics_material_override
	if col_obj is StaticBody3D:
		var sb: StaticBody3D = col_obj as StaticBody3D
		return sb.physics_material_override
	return null


func _update_visuals(delta: float) -> void:
	if visual_rig != null:
		var target_scale: Vector3 = Vector3.ONE
		if _is_charging_jump:
			target_scale = Vector3(1.0 + 0.16 * _jump_charge, 1.0 - 0.30 * _jump_charge, 1.0 + 0.16 * _jump_charge)
		visual_rig.scale = visual_rig.scale.lerp(target_scale, minf(delta * 14.0, 1.0))

	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	if foot_left == null or foot_right == null:
		return

	if is_on_floor() and horiz_speed > 0.2:
		_walk_phase += delta * horiz_speed * 2.4
		var lift_l: float = maxf(sin(_walk_phase), 0.0) * 0.1
		var lift_r: float = maxf(sin(_walk_phase + PI), 0.0) * 0.1
		var swing_l: float = cos(_walk_phase) * 0.12
		var swing_r: float = cos(_walk_phase + PI) * 0.12
		foot_left.position = _foot_left_base + Vector3(0.0, lift_l, swing_l)
		foot_right.position = _foot_right_base + Vector3(0.0, lift_r, swing_r)
	elif not is_on_floor():
		var tuck: Vector3 = Vector3(0.0, 0.08, 0.08)
		foot_left.position = foot_left.position.lerp(_foot_left_base + tuck, minf(delta * 10.0, 1.0))
		foot_right.position = foot_right.position.lerp(_foot_right_base + tuck, minf(delta * 10.0, 1.0))
	else:
		foot_left.position = foot_left.position.lerp(_foot_left_base, minf(delta * 14.0, 1.0))
		foot_right.position = foot_right.position.lerp(_foot_right_base, minf(delta * 14.0, 1.0))

	if first_person_claw != null:
		var claw_offset: Vector3 = Vector3.ZERO
		if _is_charging_jump:
			claw_offset.y = -0.09 * _jump_charge
			claw_offset.z = 0.04 * _jump_charge
		elif grabber != null and grabber.is_holding():
			claw_offset.z = -0.1
		if is_on_floor() and horiz_speed > 0.2:
			claw_offset.y += sin(_walk_phase * 2.0) * 0.015
			claw_offset.x += cos(_walk_phase) * 0.015
		first_person_claw.position = first_person_claw.position.lerp(_fp_claw_base + claw_offset, minf(delta * 14.0, 1.0))