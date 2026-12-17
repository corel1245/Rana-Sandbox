class_name AssemblyGraph
extends RefCounted

class Bond:
	var part_a: PartUnit
	var part_b: PartUnit
	var bond_type: StringName
	var max_force: float
	var max_temp: float

	func _init(a: PartUnit, b: PartUnit, p_type: StringName, p_force: float, p_temp: float) -> void:
		part_a = a
		part_b = b
		bond_type = p_type
		max_force = p_force
		max_temp = p_temp

	func connects(a: PartUnit, b: PartUnit) -> bool:
		return (part_a == a and part_b == b) or (part_a == b and part_b == a)

	func other(p: PartUnit) -> PartUnit:
		return part_b if part_a == p else part_a


var _bonds: Array[Bond] = []


func clear() -> void:
	_bonds.clear()


func add_bond(a: PartUnit, b: PartUnit, bond_type: StringName = &"glue", max_force: float = 120.0, max_temp: float = 85.0) -> void:
	if a == null or b == null or a == b:
		return
	for bond: Bond in _bonds:
		if bond.connects(a, b):
			return
	_bonds.append(Bond.new(a, b, bond_type, max_force, max_temp))


func get_all_bonds() -> Array[Bond]:
	return _bonds


func remove_bonds_for(part: PartUnit) -> void:
	for i: int in range(_bonds.size() - 1, -1, -1):
		var bond: Bond = _bonds[i]
		if bond.part_a == part or bond.part_b == part:
			_bonds.remove_at(i)


func find_islands(parts: Array[PartUnit]) -> Array[Array]:
	var islands: Array[Array] = []
	var visited: Dictionary = {}
	for start_part: PartUnit in parts:
		if visited.has(start_part):
			continue
		var island: Array[PartUnit] = []
		var queue: Array[PartUnit] = [start_part]
		visited[start_part] = true
		while not queue.is_empty():
			var current: PartUnit = queue.pop_front()
			island.append(current)
			for neighbor: PartUnit in _get_neighbors(current):
				if not visited.has(neighbor) and parts.has(neighbor):
					visited[neighbor] = true
					queue.append(neighbor)
		islands.append(island)
	return islands


func _get_neighbors(part: PartUnit) -> Array[PartUnit]:
	var neighbors: Array[PartUnit] = []
	for bond: Bond in _bonds:
		if bond.part_a == part or bond.part_b == part:
			neighbors.append(bond.other(part))
	return neighbors