class_name LaneKnobs
extends Node2D
## A small button in the middle of every lane: how many ships it has, how full
## they fly (ring) and, in red, where goods pile up most for want of ships.

const RADIUS := 17.0

var session: GameSession
var rig: CameraRig
var lanes: LaneLayer
## Set while the sky should be free of instruments.
var hushed: bool = false


func setup(p_session: GameSession, p_rig: CameraRig) -> void:
	session = p_session
	rig = p_rig


## Index of the knob under a world position, or -1.
func at(point: Vector2) -> int:
	if rig.focus >= 0:
		return -1
	for i in session.sim.fleet.links.size():
		if lanes.knob(i).distance_to(point) < (RADIUS + 5.0) / rig.current_zoom():
			return i
	return -1


## The lane with the longest queue at its docks, if any is short of ships. One
## alarm at a time: it is where the next ship does most good.
func _worst() -> int:
	var best := -1
	var most := 1.5
	for i in session.sim.fleet.links.size():
		var link := session.sim.fleet.links[i]
		if link.fill > 0.6 and link.backlog > most:
			most = link.backlog
			best = i
	return best


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if session == null or session.sim == null or lanes == null or rig.focus >= 0 or session.scenery or hushed:
		return
	var zoom_now := rig.current_zoom()
	var font := UiTheme.numbers
	var worst := _worst()
	for i in session.sim.fleet.links.size():
		var link := session.sim.fleet.links[i]
		var ships := session.sim.fleet.ships_on(i)
		var short := i == worst or ships == 0
		var active := i == lanes.hovered or i == lanes.selected
		var color := Art.CORAL if short else Art.GOLD
		draw_set_transform(lanes.middle(i), 0.0, Vector2.ONE / zoom_now)
		var offset := (lanes.knob(i) - lanes.middle(i)) * zoom_now
		if offset.length() > RADIUS:
			draw_line(Vector2.ZERO, offset, Color(color, 0.7), 2.0, true)
		draw_set_transform(lanes.knob(i), 0.0, Vector2.ONE / zoom_now * (1.15 if active else 1.0))
		draw_circle(Vector2.ZERO, RADIUS, Color(Art.INK_PANEL, 0.96), true, -1.0, true)
		draw_arc(Vector2.ZERO, RADIUS, 0, TAU, 40, Color(color, 0.35), 2.5, true)
		if link.fill > 0.02:
			draw_arc(Vector2.ZERO, RADIUS, -PI * 0.5, -PI * 0.5 + TAU * clampf(link.fill, 0.0, 1.0), 40, color, 3.0, true)
		if short:
			var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.005 + i)
			draw_arc(Vector2.ZERO, RADIUS + 3.0 + 4.0 * beat, 0, TAU, 40, Color(Art.CORAL, 0.55 * (1.0 - beat)), 2.0, true)
		var text := str(ships)
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		draw_string(font, Vector2(-width * 0.5, 7), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Art.CREAM if ships > 0 else Art.CORAL)
	draw_set_transform(Vector2.ZERO)
