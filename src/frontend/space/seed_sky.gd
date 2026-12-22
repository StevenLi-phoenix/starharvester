class_name SeedSky
extends Node2D
## The other stars. Every seed ship lights one; lit stars join into a sickle, a
## ship, an ear of grain and the harvester in the corners of the sky. A figure
## that closes sings, the last one makes all of them sing. Later ships come back
## to the same stars and make them brighter.

signal arrived(number: int)
## One star of a singing figure, counted from its first.
signal sang(note: int)

const FLIGHT := 2.8
const FLARE := 1.6
## Seconds from one singing star to the next, and how long each glows.
const NOTE := 0.13
## When the whole sky sings it takes its time.
const SLOW_NOTE := 0.24
const GLOW := 1.1
## Per constellation: where it hangs (share of the screen, beside a planet seen up
## close), its size in pixels, its stars inside that box and the lines between them.
const FIGURES := [
	{"at": Vector2(0.085, 0.135), "size": Vector2(330, 260),
		"stars": [Vector2(0.98, 0.98), Vector2(0.72, 0.70), Vector2(0.86, 0.30), Vector2(0.50, 0.04), Vector2(0.05, 0.22)],
		"lines": [[0, 1], [1, 2], [2, 3], [3, 4]]},
	{"at": Vector2(0.718, 0.130), "size": Vector2(300, 260),
		"stars": [Vector2(0.08, 0.92), Vector2(0.22, 0.44), Vector2(0.62, 0.05), Vector2(0.98, 0.22), Vector2(0.84, 0.64), Vector2(0.46, 0.80)],
		"lines": [[0, 1], [1, 2], [2, 3], [3, 4], [4, 5], [5, 0], [1, 5]]},
	{"at": Vector2(0.085, 0.600), "size": Vector2(300, 270),
		"stars": [Vector2(0.02, 0.98), Vector2(0.24, 0.72), Vector2(0.18, 0.36), Vector2(0.52, 0.66), Vector2(0.50, 0.28), Vector2(0.80, 0.42), Vector2(0.94, 0.04)],
		"lines": [[0, 1], [1, 2], [1, 3], [1, 4], [4, 5], [4, 6], [5, 6]]},
	{"at": Vector2(0.735, 0.585), "size": Vector2(270, 300),
		"stars": [Vector2(0.16, 0.98), Vector2(0.38, 0.66), Vector2(0.66, 0.96), Vector2(0.42, 0.34), Vector2(0.40, 0.06), Vector2(0.10, 0.44), Vector2(0.74, 0.22), Vector2(0.98, 0.50)],
		"lines": [[0, 1], [1, 2], [1, 3], [3, 4], [3, 5], [3, 6], [6, 7]]},
]

var session: GameSession
var rig: CameraRig
## 0..1 of the ship on its way, and of the flash after it arrives.
var _flight: float = -1.0
var _flare: float = -1.0
## First and last star that sing, and for how long they have.
var _choir: Vector2i = Vector2i.ZERO
var _song: float = -1.0
var _note: float = NOTE
var _number: int = 0
var _from: Vector2 = Vector2.ZERO
var _shown: float = 0.0


func reset() -> void:
	_flight = -1.0
	_flare = -1.0
	_song = -1.0


func launch(number: int, from: Vector2) -> void:
	_number = number
	_from = from
	_flight = 0.0
	_flare = -1.0


func update(p_rig: CameraRig, delta: float) -> void:
	rig = p_rig
	if session == null or session.sim == null:
		return
	_shown = move_toward(_shown, 1.0 if session.sim.voyages.is_open() else 0.0, delta * 0.4)
	if _flight >= 0.0:
		_flight += delta / FLIGHT
		if _flight >= 1.0:
			_flight = -1.0
			_flare = 0.0
			if Voyages.closes_constellation(_number):
				var last := posmod(_number - 1, Voyages.total_stars()) + 1
				var figure := seat(_number).x
				_choir = Vector2i(1 if last == Voyages.total_stars() else last - Voyages.CONSTELLATIONS[figure] + 1, last)
				_song = 0.0
				_note = SLOW_NOTE if last == Voyages.total_stars() else NOTE
			arrived.emit(_number)
	if _flare >= 0.0:
		_flare += delta / FLARE
		if _flare >= 1.0:
			_flare = -1.0
	if _song >= 0.0:
		var before := floori(_song / _note)
		_song += delta
		for note in range(before, floori(_song / _note)):
			if note <= _choir.y - _choir.x:
				sang.emit(note)
		if _song > _note * (_choir.y - _choir.x) + GLOW:
			_song = -1.0
	visible = _shown > 0.0
	if visible:
		queue_redraw()


## Figure and star of the how-many-th ship, counted from 1.
static func seat(number: int) -> Vector2i:
	var star := posmod(number - 1, Voyages.total_stars())
	for figure in FIGURES.size():
		var stars: int = FIGURES[figure]["stars"].size()
		if star < stars:
			return Vector2i(figure, star)
		star -= stars
	return Vector2i.ZERO


func place(number: int) -> Vector2:
	var spot := seat(number)
	return _at(spot.x, spot.y)


func _at(figure: int, star: int) -> Vector2:
	var shape: Dictionary = FIGURES[figure]
	# Far away, but not painted on the glass.
	var drift := (-rig.position * 0.012).limit_length(26.0)
	return shape["at"] * rig.view_size() + shape["stars"][star] * shape["size"] + drift


func _draw() -> void:
	var launched := session.sim.voyages.launched
	# A ship on its way has not lit anything yet.
	var lit := launched - (1 if _flight >= 0.0 else 0)
	var total := Voyages.total_stars()
	var rounds := lit / total
	var index := 0
	var time := Time.get_ticks_msec() * 0.001
	for figure in FIGURES.size():
		var stars: int = FIGURES[figure]["stars"].size()
		var known := lit >= index or rounds > 0
		var done := lit - index
		if known:
			for line: Array in FIGURES[figure]["lines"]:
				var both := rounds > 0 or maxi(line[0], line[1]) < done
				if both:
					var a := _at(figure, line[0])
					var b := _at(figure, line[1])
					var gap := (b - a).normalized() * 17.0
					draw_line(a + gap, b - gap, Color(Art.GOLD, (0.55 if done >= stars or rounds > 0 else 0.35) * _shown), 2.2, true)
			for star in stars:
				var passes := rounds + (1 if star < done - rounds * total else 0)
				var number := index + star + 1
				if passes == 0:
					var next := star == done
					var beat := 0.5 + 0.5 * sin(time * 2.2)
					_draw_dim_star(_at(figure, star), 8.0 + 3.0 * beat if next else 6.0, Color(Art.GOLD_LIGHT if next else Art.MUTED, (0.45 + 0.5 * beat if next else 0.65) * _shown))
				else:
					var flash := 1.0 - _flare if _flare >= 0.0 and seat(_number) == Vector2i(figure, star) else 0.0
					if _song >= 0.0 and number >= _choir.x and number <= _choir.y:
						var sung := _song - _note * (number - _choir.x)
						if sung >= 0.0:
							flash = maxf(flash, 0.7 * maxf(0.0, 1.0 - sung / GLOW))
					_draw_star(_at(figure, star), 1.55 + 0.25 * minf(passes - 1, 4.0), number, flash, time)
		index += stars
	if _flight >= 0.0:
		_draw_ship()


## A star nobody has reached: a faint spark, nothing that looks like a button.
func _draw_dim_star(at: Vector2, reach: float, color: Color) -> void:
	for k in 4:
		var out := Vector2.from_angle(TAU * k / 4.0) * reach
		var side := out.orthogonal().normalized() * 1.6
		draw_colored_polygon(PackedVector2Array([at + out, at + side, at - side]), color)


func _draw_star(at: Vector2, size: float, number: int, flash: float, time: float) -> void:
	var twinkle := 0.86 + 0.14 * sin(time * (1.3 + 0.17 * (number % 5)) + number * 1.7)
	var glow := 30.0 * size * (1.0 + 2.4 * flash)
	draw_texture_rect(Art.glow(), Rect2(at - Vector2.ONE * glow, Vector2.ONE * glow * 2.0), false, Color(Color("ffd27a"), (0.55 * twinkle + 0.45 * flash) * _shown))
	for k in 4:
		var out := Vector2.from_angle(TAU * k / 4.0) * 12.0 * size * twinkle * (1.0 + 1.6 * flash)
		var side := out.orthogonal().normalized() * 1.7 * size
		draw_colored_polygon(PackedVector2Array([at + out, at + side, at - side]), Color(Color("fff3cf"), _shown))
	draw_circle(at, 3.6 * size * (1.0 + 0.8 * flash), Color(1, 1, 1, _shown), true, -1.0, true)
	if flash > 0.0:
		draw_arc(at, 20.0 + 90.0 * (1.0 - flash), 0.0, TAU, 48, Color(Art.GOLD_LIGHT, 0.8 * flash), 2.5, true)


## A spark that leaves home, bends towards its star and shrinks on the way.
func _draw_ship() -> void:
	var goal := place(_number)
	var bend := (_from + goal) * 0.5 + (goal - _from).orthogonal() * 0.22
	var eased := _flight * _flight * (3.0 - 2.0 * _flight)
	var last := Vector2.INF
	for k in 26:
		var t := eased - 0.24 * k / 25.0
		if t <= 0.0:
			break
		var at := _from.bezier_interpolate(bend, bend, goal, t)
		if last != Vector2.INF:
			draw_line(last, at, Color(Art.GOLD_LIGHT, 0.85 * (1.0 - k / 25.0)), lerpf(7.0, 2.0, eased) * (1.0 - k / 26.0) + 0.6, true)
		last = at
	var head := _from.bezier_interpolate(bend, bend, goal, eased)
	var ahead := _from.bezier_interpolate(bend, bend, goal, minf(eased + 0.01, 1.0))
	draw_set_transform(head, (ahead - head).angle() + PI * 0.5, Vector2.ONE * lerpf(1.0, 0.25, eased))
	draw_texture_rect(Art.tex("ships/seed"), Rect2(-23, -30, 46, 60), false)
	draw_set_transform(Vector2.ZERO)
