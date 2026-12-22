class_name Finale
extends Control
## The last panel closes: the whole system goes dark for a breath, then the
## captured star answers with a beam to every world.

signal finished

const DARK := 2.2
const HOLD := 2.0
const BEAMS := 5.0

var session: GameSession
var space: SpaceView
var _age: float = 0.0
var _struck: bool = false
## Everything that should leave the stage meanwhile.
var curtain: Array[CanvasItem] = []


func setup(p_session: GameSession, p_space: SpaceView) -> void:
	session = p_session
	space = p_space
	theme = UiTheme.shared()
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


func play() -> void:
	visible = true
	_age = 0.0
	_struck = false
	space.show_system()
	space.rig.system_zoom = 0.95
	Sfx.play("dark")


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and _age > DARK + HOLD + BEAMS:
		visible = false
		space.sun.dim = 0.0
		for item in curtain:
			item.modulate.a = 1.0
		finished.emit()
	accept_event()


func _process(delta: float) -> void:
	if not visible:
		return
	_age += delta
	for item in curtain:
		item.modulate.a = 1.0 - smoothstep(0.0, 0.8, _age)
	space.sun.dim = smoothstep(0.0, DARK, _age) if _age < DARK + HOLD else 1.0 - smoothstep(0.0, 0.5, _age - DARK - HOLD)
	if _age >= DARK + HOLD and not _struck:
		_struck = true
		Sfx.play("finale")
		space.rig.shake(0.9)
		space.rig.system_zoom = space.rig.fit_radius(space.known_radius() * 1.12)
		for i in session.sim.dyson.total_panels():
			space.sun.flash_panel(i)
	queue_redraw()


func _draw() -> void:
	UiTheme.shared()
	var dark := smoothstep(0.0, DARK, _age)
	if _struck:
		dark = 0.30 * smoothstep(1.2, 3.0, _age - DARK - HOLD)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.012, 0.04, dark * 0.86))
	if not _struck:
		return
	var since := _age - DARK - HOLD
	var star := space.rig.to_screen(Vector2.ZERO)
	var zoom_now := space.rig.current_zoom()
	var order := 0
	for world in session.sim.worlds:
		if not world.colonized:
			continue
		var reach := 1.0 - pow(1.0 - clampf((since - order * 0.22) / 0.55, 0.0, 1.0), 3.0)
		order += 1
		if reach <= 0.0:
			continue
		var at := space.worlds[world.index].center_on_screen()
		var tip := star.lerp(at, reach)
		var pulse := 0.85 + 0.15 * sin(_age * 9.0 + order)
		for layer: Array in [[34.0, 0.08], [14.0, 0.20], [4.5, 0.95]]:
			draw_line(star, tip, Color(Art.GOLD_LIGHT, layer[1] * pulse), layer[0], true)
		if reach >= 1.0:
			var r := maxf(18.0, world.def.radius * zoom_now) * (1.5 + 0.1 * pulse)
			draw_texture_rect(Art.glow(), Rect2(at - Vector2.ONE * r * 2.4, Vector2.ONE * r * 4.8), false, Color(Art.GOLD_LIGHT, 0.7))
	var flash := clampf(1.0 - since / 0.8, 0.0, 1.0)
	var halo := lerpf(420.0, 1500.0, flash)
	draw_texture_rect(Art.glow(), Rect2(star - Vector2.ONE * halo, Vector2.ONE * halo * 2.0), false, Color(1.0, 0.86, 0.55, 0.45 + 0.55 * flash))
	draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.96, 0.86, pow(flash, 1.5)))
	var show := smoothstep(2.4, 4.0, since)
	if show <= 0.0:
		return
	var title := tr("FINALE_TITLE")
	draw_string_outline(UiTheme.display, Vector2(0, size.y * 0.20), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, 104, 18, Color(Art.INK, 0.7 * show))
	draw_string(UiTheme.display, Vector2(0, size.y * 0.20), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, 104, Color(Art.GOLD_LIGHT, show))
	_draw_stats(show)
	if _age > DARK + HOLD + BEAMS:
		var beat := 0.5 + 0.5 * sin(_age * 4.0)
		draw_texture_rect(Art.tex("ui/infinity"), Rect2(size.x * 0.5 - 40, size.y - 110, 80, 80), false, Art.GOLD_LIGHT.lerp(Art.CREAM, beat))


func _draw_stats(show: float) -> void:
	var sim := session.sim
	var entries := [["ui/clock", Art.time_text(sim.time())], ["buildings/assembler_2", str(int(sim.stats.get("built", 0)))],
		["ships/shuttle", str(sim.fleet.ships.size())], ["items/sail", Art.short_number(float(sim.stats.get("sails", 0)))]]
	var step := 230.0
	for i in entries.size():
		var x := size.x * 0.5 + (i - (entries.size() - 1) * 0.5) * step
		var y := size.y * 0.80
		draw_style_box(UiTheme.panel(Color(Art.INK_PANEL, 0.85 * show), Color(Art.GOLD, 0.5 * show), 32), Rect2(x - 104, y - 34, 208, 68))
		var icon := Art.tex(entries[i][0])
		var source := icon.get_size()
		var fit := Vector2(46, 46) * (source / maxf(source.x, source.y))
		draw_texture_rect(icon, Rect2(Vector2(x - 64, y) - fit * 0.5, fit), false, Color(1, 1, 1, show))
		draw_string(UiTheme.numbers, Vector2(x - 28, y + 10), entries[i][1], HORIZONTAL_ALIGNMENT_LEFT, 124, 28, Color(Art.CREAM, show))
