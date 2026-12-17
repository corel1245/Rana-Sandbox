class_name ContraptionBody
extends RigidBody3D

var _parts: Array[PartUnit] = []
var _shape_to_part: Dictionary = {}
var _graph: AssemblyGraph = AssemblyGraph.new()
var _is_anchored: bool = false
var _base_physics_material: PhysicsMaterial
var _held_zero_bounce_mat: PhysicsMaterial
var _restore_bounce_timer: float = 0.0
var _applied_friction: float = -999.0
var _applied_bounce: float = -999.0


func _ready() -> void:
	collision_layer = 4
	collision_mask = 5
	continuous_cd = true
	linear_damp = 0.04
	angular_damp = 0.06
	contact_monitor = true
	max_contacts_reported = 6
	_held_zero_bounce_mat = PhysicsMaterial.new()
	_held_zero_bounce_mat.friction = 0.2
	_held_zero_bounce_mat.bounce = 0.0
	add_to_group(&"contraptions")
	_register_initial_parts()


func get_parts() -> Array[PartUnit]:
	return _parts


func get_part_count() -> int:
	return _parts.size()


func is_anchored() -> bool:
	return _is_anchored


func set_anchored(anchored: bool) -> void:
	_is_anchored = anchored
	freeze = anchored
	if anchored:
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO


func _physics_process(delta: float) -> void:
	if _restore_bounce_timer > 0.0:
		_restore_bounce_timer -= delta
		if _restore_bounce_timer <= 0.0:
			physics_material_override = _base_physics_material


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if collision_mask != 5 or freeze:
		return

	var count: int = state.get_contact_count()
	var contact_bounce: float = _base_physics_material.bounce if _base_physics_material != null else 0.0

	if _parts.size() > 1 and count > 0:
		var sum_f: float = 0.0
		var sum_b: float = 0.0
		var n_hits: int = 0
		var rough_hit: bool = false
		var abs_hit: bool = false
		for i: int in range(count):
			var local_shape_idx: int = state.get_contact_local_shape(i)
			var owner_id: int = shape_find_owner(local_shape_idx)
			var part: PartUnit = null
			if owner_id >= 0:
				var shape_obj: Object = shape_owner_get_owner(owner_id)
				if shape_obj is CollisionShape3D:
					part = get_part_for_shape(shape_obj as CollisionShape3D)
			if part == null:
				continue
			var mat: PhysicsMaterial = part.physics_material
			n_hits += 1
			if mat != null:
				sum_f += mat.friction
				sum_b += mat.bounce
				if mat.rough:
					rough_hit = true
				if mat.absorbent:
					abs_hit = true
			else:
				sum_f += 0.8
		if n_hits > 0:
			var avg_f: float = clampf(sum_f / float(n_hits), 0.0, 1.0)
			var avg_b: float = clampf(sum_b / float(n_hits), 0.0, 1.0)
			var comp_f: float = -avg_f if rough_hit else avg_f
			var comp_b: float = -avg_b if abs_hit else avg_b
			if absf(comp_f - _applied_friction) > 0.005:
				_applied_friction = comp_f
				PhysicsServer3D.body_set_param(get_rid(), PhysicsServer3D.BODY_PARAM_FRICTION, comp_f)
			if absf(comp_b - _applied_bounce) > 0.005:
				_applied_bounce = comp_b
				PhysicsServer3D.body_set_param(get_rid(), PhysicsServer3D.BODY_PARAM_BOUNCE, comp_b)
			contact_bounce = avg_b

	if contact_bounce >= 0.5 and count > 0:
		state.angular_velocity *= 0.60
		if state.linear_velocity.y > 0.6:
			state.linear_velocity.x *= 0.80
			state.linear_velocity.z *= 0.80


func set_held_physics_override(held: bool) -> void:
	if held:
		_restore_bounce_timer = 0.0
		gravity_scale = 1.0
		linear_damp = 1.2
		angular_damp = 2.0
		if _base_physics_material != null:
			_held_zero_bounce_mat.friction = _base_physics_material.friction
		physics_material_override = _held_zero_bounce_mat
		collision_layer = 4
		collision_mask = 7
		sleeping = false
	else:
		_restore_bounce_timer = 0.0
		gravity_scale = 1.0
		linear_damp = 0.04
		angular_damp = 0.06
		collision_layer = 4
		collision_mask = 5
		_applied_friction = -999.0
		_applied_bounce = -999.0
		physics_material_override = _base_physics_material


func get_part_for_shape(shape: CollisionShape3D) -> PartUnit:
	if shape != null and _shape_to_part.has(shape):
		return _shape_to_part[shape] as PartUnit
	return _parts[0] if not _parts.is_empty() else null


func get_assembly_graph() -> AssemblyGraph:
	return _graph


func merge_from(other_body: ContraptionBody, local_part: PartUnit, other_part: PartUnit, bond_type: StringName = &"glue") -> void:
	if other_body == null or other_body == self:
		return

	var other_parts: Array[PartUnit] = other_body.get_parts().duplicate()
	var other_bonds: Array[AssemblyGraph.Bond] = other_body.get_assembly_graph().get_all_bonds().duplicate()

	for part: PartUnit in other_parts:
		_adopt_part_node(part)

	for bond: AssemblyGraph.Bond in other_bonds:
		_graph.add_bond(bond.part_a, bond.part_b, bond.bond_type, bond.max_force, bond.max_temp)

	if local_part != null and other_part != null:
		_graph.add_bond(local_part, other_part, bond_type)

	other_body.remove_from_group(&"contraptions")
	other_body.queue_free()
	_recompute_mass_properties()


func detach_part(part: PartUnit) -> ContraptionBody:
	if part == null or not _parts.has(part) or _parts.size() <= 1:
		return null

	_graph.remove_bonds_for(part)
	var detached_body: ContraptionBody = _spawn_body_for_parts([part], [])
	detached_body.linear_velocity = Vector3(0.0, 1.5, 0.0)

	var islands: Array[Array] = _graph.find_islands(_parts)
	if islands.size() > 1:
		var remaining_bonds: Array[AssemblyGraph.Bond] = _graph.get_all_bonds().duplicate()
		for i: int in range(1, islands.size()):
			var island_raw: Array = islands[i]
			var island_parts: Array[PartUnit] = []
			for item: Variant in island_raw:
				if item is PartUnit:
					island_parts.append(item as PartUnit)
			_spawn_body_for_parts(island_parts, remaining_bonds)

	_recompute_mass_properties()
	return detached_body


func _register_initial_parts() -> void:
	if not _parts.is_empty():
		return
	for child: Node in get_children():
		if child is PartUnit:
			var part: PartUnit = child as PartUnit
			_parts.append(part)
			for shape: CollisionShape3D in part.get_collision_shapes():
				_shape_to_part[shape] = part
	_recompute_mass_properties()


func _adopt_part_node(part: PartUnit) -> void:
	part.reparent(self, true)
	_parts.append(part)
	for shape: CollisionShape3D in part.get_collision_shapes():
		shape.reparent(self, true)
		_shape_to_part[shape] = part


func _spawn_body_for_parts(part_list: Array[PartUnit], source_bonds: Array[AssemblyGraph.Bond]) -> ContraptionBody:
	var new_body: ContraptionBody = ContraptionBody.new()
	var root_part: PartUnit = part_list[0]
	var parent_node: Node = get_parent()
	parent_node.add_child(new_body)
	new_body.global_transform = root_part.global_transform

	for part: PartUnit in part_list:
		_parts.erase(part)
		for shape: CollisionShape3D in part.get_collision_shapes():
			_shape_to_part.erase(shape)
		new_body._adopt_part_node(part)

	for bond: AssemblyGraph.Bond in source_bonds:
		if part_list.has(bond.part_a) and part_list.has(bond.part_b):
			_graph.remove_bonds_for(bond.part_a)
			new_body.get_assembly_graph().add_bond(bond.part_a, bond.part_b, bond.bond_type, bond.max_force, bond.max_temp)

	new_body._recompute_mass_properties()
	return new_body


func _recompute_mass_properties() -> void:
	if _parts.is_empty():
		return
	var total_mass: float = 0.0
	var weighted_pos: Vector3 = Vector3.ZERO
	var weighted_friction: float = 0.0
	var weighted_bounce: float = 0.0
	var any_rough: bool = false
	var any_absorbent: bool = false

	for part: PartUnit in _parts:
		var m: float = maxf(part.part_mass, 0.1)
		total_mass += m
		weighted_pos += part.position * m
		var mat: PhysicsMaterial = part.physics_material
		if mat != null:
			weighted_friction += mat.friction * m
			weighted_bounce += mat.bounce * m
			if mat.rough:
				any_rough = true
			if mat.absorbent:
				any_absorbent = true
		else:
			weighted_friction += 0.8 * m

	mass = maxf(total_mass, 0.5)
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = weighted_pos / mass

	if _parts.size() == 1 and _parts[0].physics_material != null:
		_base_physics_material = _parts[0].physics_material
	else:
		var combined: PhysicsMaterial = PhysicsMaterial.new()
		combined.friction = clampf(weighted_friction / total_mass, 0.0, 1.0)
		combined.bounce = clampf(weighted_bounce / total_mass, 0.0, 1.0)
		combined.rough = any_rough
		combined.absorbent = any_absorbent
		_base_physics_material = combined

	_applied_friction = -999.0
	_applied_bounce = -999.0
	physics_material_override = _base_physics_material