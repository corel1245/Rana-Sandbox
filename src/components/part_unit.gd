class_name PartUnit
extends Node3D

@export var part_name: String = "Pezzo"
@export var part_mass: float = 10.0
@export var physics_material: PhysicsMaterial
@export var collision_shape: CollisionShape3D
@export var snap_points_root: Node3D

var _snap_points: Array[Marker3D] = []


func _ready() -> void:
	_collect_snap_points()


func get_collision_shapes() -> Array[CollisionShape3D]:
	var result: Array[CollisionShape3D] = []
	if collision_shape != null:
		result.append(collision_shape)
	return result


func get_snap_points() -> Array[Marker3D]:
	if _snap_points.is_empty() and snap_points_root != null:
		_collect_snap_points()
	return _snap_points


func get_marker_outward_normal(marker: Marker3D) -> Vector3:
	return (-marker.global_basis.z).normalized()


func _collect_snap_points() -> void:
	_snap_points.clear()
	if snap_points_root == null:
		return
	for child: Node in snap_points_root.get_children():
		if child is Marker3D:
			var marker: Marker3D = child as Marker3D
			_snap_points.append(marker)