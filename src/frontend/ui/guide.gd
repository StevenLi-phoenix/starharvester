class_name Guide
extends Control
## Teaches without words: a pointing hand shows how to carry out the next
## sensible order, and only when the player has hesitated for a while or asked
## by clicking the goal.

const THINK_EVERY := 0.25
## A hint stays put this long unless the player gives an order.
const HOLD := 14.0
## Whoever follows the hand is led on for so long after every step.
const LED := 5.0
## But no hint outlives this, however busily somebody clicks.
const LONGEST := 40.0
const SUMMONED := 10.0

var session: GameSession
var space: SpaceView
var dial: Dial
var hud: Hud
var chart: TechChart
var lanes: LanePanel

var _advisor: Advisor
var _intention: Dictionary = {}
var _since_thought: float = 0.0
## Seconds since the hint was given or last followed; INF: an order used it up.
var _held: float = INF
var _adopted: float = 0.0
var _still: float = 0.0
var _alpha: float = 0.0
var _progress_key: String = ""
## {} or {at, [to: drag there], [fast: keep clicking]}
var _target: Dictionary = {}
var _shown_at: Vector2 = Vector2.ZERO
var _summoned: float = 0.0
## Where the player stands on the way to what the hand asks for.
var _step: String = ""


func setup(p_session: GameSession, p_space: SpaceView, p_dial: Dial, p_hud: Hud, p_chart: TechChart, p_lanes: LanePanel) -> void:
	session = p_session
	space = p_space
	dial = p_dial
	hud = p_hud
	chart = p_chart
	lanes = p_lanes
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.guide_to_goal.connect(func() -> void:
		_summoned = SUMMONED
		_since_thought = INF
		_reconsider(_advisor.advise())
		if _intention.is_empty():
			# Nothing to order: say what is being waited for.
			_awaited().celebrate())
	session.sim_changed.connect(func(sim: Sim) -> void:
		_advisor = Advisor.new(sim)
		for order: Signal in [sim.building_changed, sim.blueprint_added, sim.blueprint_removed, sim.links_changed, sim.ship_added,
				sim.research_changed, sim.doctrine_chosen, sim.goal_completed, sim.seed_launched, sim.colony_launched, sim.colony_landed]:
			order.connect(func(_a: Variant = null, _b: Variant = null, _c: Variant = null) -> void: _held = INF)
		_intention = {}
		_target = {}
		_summoned = 0.0
		_still = 0.0)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_since_thought = INF
		if _alpha > 0.5 and not _target.has("wait") and event.position.distance_to(_shown_at) < 70.0:
			_summoned = maxf(_summoned, LED)
		if _summoned <= 0.0:
			_still = 0.0


## Newcomers get help sooner; later the hand waits until nothing happens at all.
func _patience() -> float:
	var step := session.sim.goals.current
	if chart.visible and _intention.get("do", "") != "research":
		return 9.0
	return 2.0 if step < 2 else 7.0 if step < 10 else 18.0 if step < 24 else 45.0


func _process(delta: float) -> void:
	if session.sim == null or not session.is_running():
		_alpha = move_toward(_alpha, 0.0, delta * 5.0)
		queue_redraw()
		return
	var key := "%d|%d" % [session.sim.goals.current, session.sim.queue.entries.size()]
	if key != _progress_key:
		_progress_key = key
		_still = 0.0
	_still += delta
	_summoned = maxf(0.0, _summoned - delta)
	_held += delta
	_adopted += delta
	_follow()
	_since_thought += delta
	if _still > minf(_patience(), 9.0) or _summoned > 0.0:
		if _since_thought > THINK_EVERY:
			_since_thought = 0.0
			_reconsider(_advisor.advise())
	if _still > _patience() or _summoned > 0.0:
		_target = _show(_intention)
		if _summoned > 0.0 and _intention.is_empty() and not chart.visible:
			_target = _control(_awaited())
			_target["wait"] = true
	else:
		_target = {}
	_alpha = move_toward(_alpha, 1.0 if not _target.is_empty() else 0.0, delta * 4.0)
	if not _target.is_empty():
		_shown_at = _target["at"] if _alpha < 0.2 else _shown_at.lerp(_target["at"], 1.0 - exp(-delta * 9.0))
	queue_redraw()


## Bottlenecks shift every moment; a hand that follows them all points nowhere.
func _reconsider(advice: Dictionary) -> void:
	if _held < HOLD and not _intention.is_empty() and _intention["do"] != "tap":
		return
	if advice != _intention:
		_held = 0.0
		_adopted = 0.0
	_intention = advice


## A player on the way to what the hand showed is not sent back half way there.
func _follow() -> void:
	var step := "%d|%s|%d|%s" % [space.rig.focus, "%d %d %d" % [dial.world, dial.slot, dial.page] if dial.is_open() else "", lanes.link, chart.visible]
	if step == _step:
		return
	_step = step
	if _alpha > 0.0 and not _intention.is_empty() and _held < HOLD and _adopted < LONGEST:
		_held = 0.0
		if _summoned > 0.0:
			_summoned = maxf(_summoned, LED)


# --- from intention to a place on the screen ------------------------------------

## The button that shows how far along the thing is that everything waits for.
func _awaited() -> Medallion:
	var wait := _advisor.waiting_for()
	var button: Medallion = hud._goal
	match wait["for"]:
		"blueprint":
			button = hud.blueprint_button(wait["id"])
		"research":
			button = hud._research
		"world":
			button = hud._world_buttons[wait["world"]]
		"sphere":
			button = hud._dyson
	return button if button.is_visible_in_tree() else hud._goal


func _show(intention: Dictionary) -> Dictionary:
	if chart.visible:
		if intention.get("do", "") != "research":
			return _control(chart._close_button)
		# From above, or the hand would lie on the name of what it points at.
		var spot := _control(chart._nodes[intention["tech"]])
		if not spot.is_empty():
			spot["above"] = true
		return spot
	if intention.is_empty():
		return {}
	match intention["do"]:
		"research":
			return _control(hud._research)
		"doctrine":
			return _control(hud._doctrine)
		"cancel":
			return _control(hud.cancel_button(intention["id"]))
		"launch":
			return _control(hud._goal)
		"colonize":
			var world: int = intention["world"]
			if space.rig.focus != world:
				return _way_to(world)
			return _control(hud.colony_card._button) if hud.colony_card._root != null else {}
		"lane":
			if space.rig.focus >= 0:
				return _control(hud._system)
			return {"at": space.worlds[intention["from"]].center_on_screen(), "to": space.worlds[intention["to"]].center_on_screen()}
		"ship", "recall":
			if space.rig.focus >= 0:
				return _control(hud._system)
			if lanes.link == intention["link"]:
				return _control(lanes._plus if intention["do"] == "ship" else lanes._minus)
			return {"at": space.rig.to_screen(space.lanes.knob(intention["link"]))}
	return _show_on_world(intention)


func _show_on_world(intention: Dictionary) -> Dictionary:
	var world: int = intention["world"]
	if space.rig.focus != world:
		return _way_to(world)
	var view := space.worlds[world]
	match intention["do"]:
		"tap":
			return _slot(view, intention["slot"], true)
		"move":
			return {"at": _slot(view, intention["from"])["at"], "to": _slot(view, intention["to"])["at"]}
		"build":
			return _show_build(view, intention)
	# Upgrade, retool and clear all start with the machine's own menu.
	if not dial.is_open() or dial.world != world or dial.slot != intention["slot"]:
		return _slot(view, intention["slot"])
	if dial.page == Dial.Page.RECIPE:
		return _recipe_button(session.sim.slot_at(world, dial.slot).building, intention.get("recipe", ""))
	match intention["do"]:
		"upgrade":
			return _control(dial._buttons[0])
		"recipe":
			return _control(dial._buttons[1]) if dial._buttons.size() > 2 else {}
		"clear":
			return _control(dial._buttons[-1])
	return {}


func _show_build(view: WorldView, intention: Dictionary) -> Dictionary:
	var building: String = intention["building"]
	var open: bool = dial.is_open() and dial.world == view.index
	if building == "miner":
		var on_vein: bool = open and dial.page == Dial.Page.BUILD and view.state.slots[dial.slot].deposit == intention["item"]
		if _covered(building) and on_vein:
			return _control(dial._buttons[0])
		return _slot(view, intention["slot"], not _covered(building))
	if not open or view.state.slots[dial.slot].deposit >= 0 or dial.page == Dial.Page.INSPECT:
		return _slot(view, intention["slot"])
	if dial.page == Dial.Page.RECIPE:
		return _recipe_button(building, intention["recipe"])
	var options := session.sim.buildable(dial.world, dial.slot)
	for i in options.size():
		if options[i].id == building:
			return _control(dial._buttons[i])
	return {}


func _recipe_button(building: String, recipe: String) -> Dictionary:
	var options := session.sim.recipes_for(building)
	for i in options.size():
		if options[i].id == recipe and i < dial._buttons.size():
			return _control(dial._buttons[i])
	return {}


func _covered(building: String) -> bool:
	var cost := session.sim.build_cost(building)
	for item: int in cost:
		if session.sim.economy.home_stock(item) < cost[item]:
			return false
	return true


func _way_to(world: int) -> Dictionary:
	var button := hud._world_buttons[world]
	if hud._worlds.visible and button.visible:
		return _control(button)
	return {"at": space.worlds[world].center_on_screen()}


func _control(control: Control) -> Dictionary:
	return {"at": control.global_position + control.size * 0.5, "radius": control.size.x * 0.5} if control.is_visible_in_tree() else {}


func _slot(view: WorldView, slot: int, tapping: bool = false) -> Dictionary:
	var local := Vector2.from_angle(view.slot_angle(slot)) * (view.def.radius + (13.0 if tapping else 6.0))
	return {"at": space.rig.to_screen(view.position + local), "fast": tapping}


# --- drawing --------------------------------------------------------------------

func _draw() -> void:
	if _alpha <= 0.0:
		return
	var time := Time.get_ticks_msec() * 0.001
	if _target.has("to"):
		_draw_drag(time)
		return
	if _target.has("wait"):
		_draw_wait(time)
		return
	var beat := fposmod(time * (2.6 if _target.get("fast", false) else 1.1), 1.0)
	var push := maxf(0.0, sin(beat * PI)) * 12.0
	draw_arc(_shown_at, 20.0 + beat * 34.0, 0, TAU, 48, Color(Art.GOLD_LIGHT, (1.0 - beat) * _alpha), 4.0, true)
	_draw_hand(_shown_at, _alpha, Vector2(6, 8) + Vector2(12, 14) * (1.0 - push / 12.0))


## No hand, for there is nothing to press: a clock beside what is on its way.
func _draw_wait(time: float) -> void:
	var radius: float = _target.get("radius", 40.0) + 9.0
	for i in 3:
		var from := time * 1.1 + TAU * i / 3.0
		draw_arc(_shown_at, radius, from, from + TAU / 5.0, 20, Color(Art.GOLD_LIGHT, 0.85 * _alpha), 3.0, true)
	# Names and prices stand below, so the clock goes above.
	var out := Vector2(-1.0 if _shown_at.x > size.x * 0.5 else 1.0, -0.8).normalized()
	var at := _shown_at + out * (radius + 12.0)
	draw_circle(at, 19.0, Color(Art.INK, 0.95 * _alpha), true, -1.0, true)
	draw_arc(at, 19.0, 0, TAU, 40, Color(Art.GOLD_LIGHT, _alpha), 2.6, true)
	draw_line(at, at + Vector2.from_angle(time * 3.4) * 12.0, Color(Art.CREAM, _alpha), 2.6, true)
	draw_line(at, at + Vector2.from_angle(time * 0.6) * 8.0, Color(Art.CREAM, _alpha), 3.2, true)
	draw_circle(at, 2.4, Color(Art.CREAM, _alpha), true, -1.0, true)


## Press, pull along a dotted path, let go; over and over.
func _draw_drag(time: float) -> void:
	var from: Vector2 = _target["at"]
	var to: Vector2 = _target["to"]
	var phase := fposmod(time * 0.55, 1.0)
	var pull := smoothstep(0.18, 0.78, phase)
	var steps := maxi(2, int(from.distance_to(to) / 26.0))
	for i in steps + 1:
		var t := float(i) / steps
		draw_circle(from.lerp(to, t), 5.0 if t <= pull else 3.0, Color(Art.GOLD_LIGHT, (0.95 if t <= pull else 0.35) * _alpha), true, -1.0, true)
	draw_arc(to, 34.0 + 5.0 * sin(time * 5.0), 0, TAU, 48, Color(Art.GOLD_LIGHT, 0.8 * _alpha), 4.0, true)
	var lifted := Vector2(12, 14) if phase < 0.12 or phase > 0.84 else Vector2.ZERO
	_draw_hand(from.lerp(to, pull), _alpha * smoothstep(0.0, 0.12, phase) * (1.0 - smoothstep(0.88, 1.0, phase)), Vector2(6, 8) + lifted)


func _from_above(tip: Vector2) -> bool:
	return tip.y > size.y - 90.0 or _target.get("above", false)


## How the hand reaches a spot without lying on its name, on its neighbour or
## outside the screen: turned by x, mirrored by (y, z).
func _pose(tip: Vector2) -> Vector3:
	if _from_above(tip):
		return Vector3(0.0, -1.0 if tip.x > size.x - 60.0 else 1.0, -1.0)
	if tip.x > size.x - 180.0:
		return Vector3(PI * 0.5, 1.0, 1.0)
	if tip.x < 90.0:
		return Vector3(-PI * 0.5, -1.0, 1.0)
	return Vector3(0.0, 1.0, 1.0)


## `spot` is what the finger is meant for, `off` how far the tip stays from it.
func _draw_hand(spot: Vector2, alpha: float, off: Vector2) -> void:
	var pose := _pose(spot)
	var flip := Vector2(pose.y, pose.z)
	var tip := spot + (off * flip).rotated(pose.x)
	var box := Rect2(Vector2(-29, -4), Vector2(68, 68))
	draw_set_transform(tip + Vector2(2, 4), pose.x, flip)
	draw_texture_rect(Art.tex("ui/hand"), box, false, Color(Art.INK, 0.6 * alpha))
	draw_set_transform(tip, pose.x, flip)
	draw_texture_rect(Art.tex("ui/hand"), box, false, Color(Art.CREAM, alpha))
	draw_set_transform(Vector2.ZERO)
