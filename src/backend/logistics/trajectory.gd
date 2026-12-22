class_name Trajectory
extends RefCounted
## Transfer curve between two moving worlds: a quadratic arc that bends around
## the star. The simulation and the renderer share it, so what you see is exact.

const BULGE := 0.12


static func control_point(from: Vector2, to: Vector2) -> Vector2:
	var chord := to - from
	var length := chord.length()
	if length < 1.0:
		return from
	var mid := (from + to) * 0.5
	var normal := chord.orthogonal() / length
	if normal.dot(mid) < 0.0:
		normal = -normal
	var bend := length * BULGE
	# Closest approach of the straight chord to the star at the origin.
	var closest := Geometry2D.get_closest_point_to_segment(Vector2.ZERO, from, to).length()
	if closest < Orrery.STAR_CLEARANCE:
		# A quadratic curve passes halfway between its chord and control point.
		bend = maxf(bend, 2.0 * (Orrery.STAR_CLEARANCE - closest) + length * BULGE)
	return mid + normal * bend


static func arc_length(from: Vector2, control: Vector2, to: Vector2) -> float:
	var chord := from.distance_to(to)
	var polygon := from.distance_to(control) + control.distance_to(to)
	return (2.0 * chord + polygon) / 3.0


static func point(from: Vector2, control: Vector2, to: Vector2, t: float) -> Vector2:
	var u := 1.0 - t
	return from * (u * u) + control * (2.0 * u * t) + to * (t * t)


static func tangent(from: Vector2, control: Vector2, to: Vector2, t: float) -> Vector2:
	return (control - from) * (1.0 - t) + (to - control) * t


## Travel time when both ends keep moving: iterate on the arrival position.
static func travel_time(orrery: Orrery, a: int, b: int, depart: float, speed: float) -> float:
	var from := orrery.position(a, depart)
	var duration := from.distance_to(orrery.position(b, depart)) / speed
	for i in 4:
		var to := orrery.position(b, depart + duration)
		duration = arc_length(from, control_point(from, to), to) / speed
	return duration
