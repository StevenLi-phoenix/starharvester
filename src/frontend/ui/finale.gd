class_name Finale
extends Control
## The last panel closes: the whole system goes dark for a breath, then the
## captured star answers with a beam to every world.

signal finished

const DARK := 2.2
const HOLD := 1.8
## The camera stays close while the beams leave, then draws back.
const RETREAT := 1.6
const TITLE := 4.6
const DONE := 7.0

var session: GameSession
var space: SpaceView
## Everything that should leave the stage meanwhile.
var curtain: Array[CanvasItem] = []

var _age: float = 0.0
var _struck: bool = false
var _retreated: bool = false
## Additive layer for the light, drawn below the title.
var _light: Control


func setup(p_session: GameSession, p_space: SpaceView) -> void:
	session = p_session
	space = p_space
	theme = UiTheme.shared()
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_light = Control.new()
	_light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_light.show_behind_parent = true
	_light.material = Art.additive()
	_light.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_light.draw.connect(_draw_light)
	add_child(_light)
	visible = false


func play() -> void:
	visible = true
	_age = 0.0
	_struck = false
	_retreated = false
	space.show_system()
	space.rig.system_zoom = 0.95
	space.knobs.hushed = true
	space.lanes.visible = false
	space.boosts.visible = false
	space.beam.visible = false
	space.sky.quiet = true
	Sfx.play("dark")


func cancel() -> void:
	if not visible:
		return
	visible = false
	space.sun.dim = 0.0
	space.rig.star_boost = 1.0
	space.knobs.hushed = false
	space.lanes.visible = true
	space.boosts.visible = true
	space.beam.visible = true
	space.sky.quiet = false
	for item in curtain:
		item.modulate.a = 1.0


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and _since() > DONE:
		cancel()
		finished.emit()
	accept_event()


## Seconds since the star answered.
func _since() -> float:
	return _age - DARK - HOLD


func _process(delta: float) -> void:
	if not visible:
		return
	_age += delta
	for item in curtain:
		item.modulate.a = 1.0 - smoothstep(0.0, 0.8, _age)
	space.sun.dim = smoothstep(0.0, DARK, _age) if not _struck else 1.0 - smoothstep(0.0, 0.4, _since())
	if _since() >= 0.0 and not _struck:
		_struck = true
		Sfx.play("finale")
		space.rig.shake(0.9)
		for i in session.sim.dyson.total_panels():
			space.sun.flash_panel(i)
	if _since() >= RETREAT and not _retreated:
		_retreated = true
		space.rig.frame_settled(Vector2(0.86, 0.60))
	if _retreated:
		# As large as it can be without swallowing the innermost world.
		var plain := Orrery.STAR_RADIUS * SunView.SHELL * space.rig.star_scale() / space.rig.star_boost
		space.rig.star_boost = lerpf(space.rig.star_boost, clampf(390.0 / plain, 1.0, 2.2), 1.0 - exp(-delta * 1.6))
	queue_redraw()
	_light.queue_redraw()


func _draw_light() -> void:
	if not _struck:
		return
	var since := _since()
	var star := space.rig.to_screen(Vector2.ZERO)
	var ball := Orrery.STAR_RADIUS * SunView.SHELL * space.rig.star_scale() * space.rig.current_zoom()
	var calm := 1.0 - 0.35 * smoothstep(DONE - 2.0, DONE, since)
	var order := 0
	for world in session.sim.worlds:
		if not world.colonized:
			continue
		var reach := 1.0 - pow(1.0 - clampf((since - 0.15 - order * 0.16) / 0.9, 0.0, 1.0), 3.0)
		order += 1
		if reach <= 0.0:
			continue
		var at := space.worlds[world.index].center_on_screen()
		var pulse := 0.88 + 0.12 * sin(_age * 7.0 + order * 1.7)
		_draw_beam(star, star.lerp(at, reach), ball, pulse * calm)
		if reach >= 1.0:
			var r := maxf(26.0, world.def.radius * space.rig.world_scale() * space.rig.current_zoom())
			_draw_glow(at, r * (3.2 + 0.2 * pulse), Color(1.0, 0.78, 0.42, 0.55 * calm))
			_draw_ring(at, r, since - 1.05 - order * 0.16)
	_draw_glow(star, ball * 4.6, Color(1.0, 0.66, 0.26, 0.55 * calm))
	var flash := clampf(1.0 - since / 0.9, 0.0, 1.0)
	_draw_glow(star, 2600.0, Color(1.0, 0.72, 0.36, flash))


## Wide and soft at the star, a thread at the world.
func _draw_beam(from: Vector2, to: Vector2, ball: float, strength: float) -> void:
	var length := from.distance_to(to)
	if length < 1.0:
		return
	# It leaves the shell where that faces the world.
	from += from.direction_to(to) * minf(ball * 0.9, length)
	length = maxf(1.0, length - ball * 0.9)
	_light.draw_set_transform(from, from.angle_to_point(to))
	var texture := Art.beam()
	for layer: Array in [[ball * 0.95, 18.0, Color(1.0, 0.55, 0.20, 0.34)], [ball * 0.40, 9.0, Color(1.0, 0.78, 0.42, 0.55)], [ball * 0.15, 4.5, Color(1.0, 0.95, 0.80, 0.95)]]:
		var near: float = layer[0] * 0.5
		var far: float = layer[1]
		var tint: Color = layer[2]
		tint.a *= strength
		# Strips keep the soft edge straight; one stretched quad would shear it.
		var steps := 12
		for i in steps:
			var a := float(i) / steps
			var b := float(i + 1) / steps
			var wa := lerpf(near, far, sqrt(a))
			var wb := lerpf(near, far, sqrt(b))
			_light.draw_polygon(
				PackedVector2Array([Vector2(a * length, -wa), Vector2(b * length, -wb), Vector2(b * length, wb), Vector2(a * length, wa)]),
				PackedColorArray([tint, tint, tint, tint]),
				PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]), texture)
	_light.draw_set_transform(Vector2.ZERO)


func _draw_ring(at: Vector2, radius: float, age: float) -> void:
	if age <= 0.0 or age >= 1.0:
		return
	_light.draw_arc(at, radius * (1.0 + 2.4 * age), 0, TAU, 64, Color(Art.GOLD_LIGHT, (1.0 - age) * 0.8), 5.0 * (1.0 - age) + 1.0, true)


func _draw_glow(at: Vector2, radius: float, tint: Color) -> void:
	_light.draw_texture_rect(Art.glow(), Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, tint)


func _draw() -> void:
	if not _struck:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.012, 0.04, smoothstep(0.0, DARK, _age) * 0.72))
		return
	var show := smoothstep(TITLE - 1.2, TITLE + 0.4, _since())
	if show <= 0.0:
		return
	_draw_shade(Rect2(0, 0, size.x, size.y * 0.26), show, true)
	_draw_shade(Rect2(0, size.y * 0.76, size.x, size.y * 0.24), show, false)
	var title := tr("FINALE_TITLE")
	var line := size.y * 0.135
	draw_string_outline(UiTheme.display, Vector2(0, line), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, 104, 18, Color(Art.INK, 0.7 * show))
	draw_string(UiTheme.display, Vector2(0, line), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, 104, Color(Art.GOLD_LIGHT, show))
	_draw_stats(show)


func _draw_shade(area: Rect2, strength: float, from_top: bool) -> void:
	var dark := Color(Art.INK, 0.85 * strength)
	var clear := Color(Art.INK, 0.0)
	var top := dark if from_top else clear
	var bottom := clear if from_top else dark
	draw_polygon(PackedVector2Array([area.position, area.position + Vector2(area.size.x, 0), area.end, area.position + Vector2(0, area.size.y)]),
		PackedColorArray([top, top, bottom, bottom]))


func _draw_stats(show: float) -> void:
	var sim := session.sim
	var entries := [["ui/clock", "FINALE_TIME", Art.time_text(sim.won_tick * Sim.STEP)], ["buildings/assembler_2", "FINALE_MACHINES", str(sim.economy.machine_slots.size())],
		["ships/shuttle", "FINALE_SHIPS", str(sim.fleet.ships.size())], ["items/sail", "FINALE_SAILS", Art.short_number(float(sim.stats.get("sails", 0)))]]
	var step := 268.0
	var y := size.y * 0.90
	for i in entries.size():
		var x := size.x * 0.5 + (i - entries.size() * 0.5) * step + 84.0
		draw_style_box(UiTheme.panel(Color(Art.INK_PANEL, 0.88 * show), Color(Art.GOLD, 0.5 * show), 24), Rect2(x - 122, y - 46, 244, 92))
		var icon := Art.tex(entries[i][0])
		var source := icon.get_size()
		var fit := Vector2(58, 58) * (source / maxf(source.x, source.y))
		draw_texture_rect(icon, Rect2(Vector2(x - 78, y) - fit * 0.5, fit), false, Color(1, 1, 1, show))
		draw_string(UiTheme.numbers, Vector2(x - 34, y - 10), tr(entries[i][1]), HORIZONTAL_ALIGNMENT_LEFT, 150, 21, Color(Art.MUTED, show))
		draw_string(UiTheme.numbers, Vector2(x - 34, y + 26), entries[i][2], HORIZONTAL_ALIGNMENT_LEFT, 150, 35, Color(Art.CREAM, show))
	if _since() > DONE:
		var beat := 0.5 + 0.5 * sin(_age * 4.0)
		var at := Vector2(size.x * 0.5 + (entries.size() * 0.5) * step + 26.0, y)
		draw_circle(at, 46.0 + 5.0 * beat, Color(Art.GOLD, 0.22), true, -1.0, true)
		draw_circle(at, 42.0, Art.INK_PANEL, true, -1.0, true)
		draw_arc(at, 42.0, 0, TAU, 64, Art.GOLD, 3.0, true)
		draw_texture_rect(Art.tex("ui/infinity"), Rect2(at - Vector2(29, 29), Vector2(58, 58)), false, Art.GOLD_LIGHT.lerp(Art.CREAM, beat))
		draw_string(UiTheme.numbers, at + Vector2(-80, 68), tr("TITLE_CONTINUE"), HORIZONTAL_ALIGNMENT_CENTER, 160, 20, Art.CREAM)
