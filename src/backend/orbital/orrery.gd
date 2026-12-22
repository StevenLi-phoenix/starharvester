class_name Orrery
extends RefCounted
## Analytic positions of every world. Planets obey Kepler's third law on circular
## orbits, so distances and alignments can be predicted exactly at any time.

const STAR_RADIUS := 130.0
## Ships keep at least this far from the star.
const STAR_CLEARANCE := 260.0

var _defs: Array[WorldDef] = []
var _parents: PackedInt32Array = []
var _speeds: PackedFloat64Array = []


func _init(db: GameDB) -> void:
	_defs = db.worlds
	for def in _defs:
		_parents.append(db.world(def.parent).index if def.parent != "" else -1)
		_speeds.append(TAU / _period_of(def, db.balance))


static func _period_of(def: WorldDef, balance: BalanceDef) -> float:
	if def.period > 0.0:
		return def.period
	return balance.home_period * pow(def.orbit_radius / balance.home_orbit, 1.5)


func period(world: int) -> float:
	return TAU / _speeds[world]


func parent(world: int) -> int:
	return _parents[world]


## Angle around the parent body.
func angle(world: int, time: float) -> float:
	return _defs[world].phase + _speeds[world] * time


func position(world: int, time: float) -> Vector2:
	var local := Vector2.from_angle(angle(world, time)) * _defs[world].orbit_radius
	var above := _parents[world]
	return local if above < 0 else position(above, time) + local


func distance(a: int, b: int, time: float) -> float:
	return position(a, time).distance_to(position(b, time))


## Closest and farthest the two worlds can ever be.
func distance_range(a: int, b: int) -> Vector2:
	var ra := _star_orbit(a)
	var rb := _star_orbit(b)
	if ra == rb and _star_body(a) == _star_body(b):
		var la := 0.0 if _parents[a] < 0 else _defs[a].orbit_radius
		var lb := 0.0 if _parents[b] < 0 else _defs[b].orbit_radius
		return Vector2(absf(la - lb), la + lb)
	return Vector2(absf(ra - rb), ra + rb)


func _star_body(world: int) -> int:
	return world if _parents[world] < 0 else _parents[world]


func _star_orbit(world: int) -> float:
	return _defs[_star_body(world)].orbit_radius


## The largest group of star-orbiting worlds lying on one line through the star
## (either side counts), within `width` degrees. Empty when fewer than three.
func alignment(candidates: PackedInt32Array, time: float, width: float) -> PackedInt32Array:
	var best := PackedInt32Array()
	if candidates.size() < 3:
		return best
	var limit := deg_to_rad(width)
	var angles := PackedFloat64Array()
	for world in candidates:
		angles.append(fposmod(angle(world, time), PI))
	for i in candidates.size():
		var group := PackedInt32Array()
		for j in candidates.size():
			if fposmod(angles[j] - angles[i], PI) <= limit:
				group.append(candidates[j])
		if group.size() >= 3 and group.size() > best.size():
			best = group
	return best


## Seconds until the next alignment starts, or -1 within the horizon.
func next_alignment(candidates: PackedInt32Array, time: float, width: float, horizon: float) -> float:
	var step := 2.0
	var ahead := 0.0
	while ahead <= horizon:
		if not alignment(candidates, time + ahead, width).is_empty():
			while ahead > 0.0 and not alignment(candidates, time + ahead - 0.25, width).is_empty():
				ahead -= 0.25
			return maxf(ahead, 0.0)
		ahead += step
	return -1.0
