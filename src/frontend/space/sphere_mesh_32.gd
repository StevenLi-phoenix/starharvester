class_name SphereMesh32
extends RefCounted
## A truncated icosahedron: 12 pentagons and 20 hexagons on the unit sphere,
## ordered from the equator outwards so the sphere closes as a growing band.

static var _faces: Array[PackedVector3Array] = []


static func faces() -> Array[PackedVector3Array]:
	if _faces.is_empty():
		_build()
	return _faces


static func _build() -> void:
	var golden := (1.0 + sqrt(5.0)) / 2.0
	var tips: Array[Vector3] = []
	for a: float in [-1.0, 1.0]:
		for b: float in [-golden, golden]:
			tips.append(Vector3(0, a, b).normalized())
			tips.append(Vector3(a, b, 0).normalized())
			tips.append(Vector3(b, 0, a).normalized())
	var edge := INF
	for i in tips.size():
		for j in range(i + 1, tips.size()):
			edge = minf(edge, tips[i].distance_to(tips[j]))
	var near := func(a: Vector3, b: Vector3) -> bool: return absf(a.distance_to(b) - edge) < 0.01

	var result: Array[PackedVector3Array] = []
	for i in tips.size():
		var ring: Array[Vector3] = []
		for j in tips.size():
			if i != j and near.call(tips[i], tips[j]):
				ring.append((tips[i] * 2.0 + tips[j]) / 3.0)
		result.append(_ordered(ring, tips[i]))
	for i in tips.size():
		for j in range(i + 1, tips.size()):
			for k in range(j + 1, tips.size()):
				if near.call(tips[i], tips[j]) and near.call(tips[j], tips[k]) and near.call(tips[i], tips[k]):
					var ring: Array[Vector3] = []
					for pair: Array in [[i, j], [j, k], [k, i]]:
						ring.append((tips[pair[0]] * 2.0 + tips[pair[1]]) / 3.0)
						ring.append((tips[pair[0]] + tips[pair[1]] * 2.0) / 3.0)
					result.append(_ordered(ring, (tips[i] + tips[j] + tips[k]).normalized()))
	result.sort_custom(func(a: PackedVector3Array, b: PackedVector3Array) -> bool:
		var ca := _center(a)
		var cb := _center(b)
		if absf(absf(ca.y) - absf(cb.y)) > 0.02:
			return absf(ca.y) < absf(cb.y)
		return atan2(ca.z, ca.x) < atan2(cb.z, cb.x))
	_faces = result


static func _center(face: PackedVector3Array) -> Vector3:
	var sum := Vector3.ZERO
	for corner in face:
		sum += corner
	return sum / face.size()


static func _ordered(corners: Array[Vector3], axis: Vector3) -> PackedVector3Array:
	var side := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var other := axis.cross(side)
	corners.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return atan2(a.dot(other), a.dot(side)) < atan2(b.dot(other), b.dot(side)))
	var result := PackedVector3Array()
	for corner in corners:
		result.append(corner.normalized())
	return result
