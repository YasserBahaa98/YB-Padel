class_name Hud extends Control
## Everything drawn over a match: scoreboard, callouts, shot pop-ups, speech, connection, replay frame.

const LINES := {
	MatchSim.Why.OUT: ["That one has its own passport.", "Security has been informed.", "Landed in next week.", "Ambitious. Wrong, but ambitious.", "The postcode was close."],
	MatchSim.Why.NET: ["The net sends its regards.", "Tennis elbow? Try padel brain.", "It's 88 centimetres. Eighty-eight.", "Straight to voicemail."],
	MatchSim.Why.DOUBLE: ["Two bounces. A classic.", "Lovely view of it, though.", "Feet are also allowed to move.", "Mind was already at the bar."],
	MatchSim.Why.FAULTS: ["Two tries. Zero serves.", "Underhand. It's underhand.", "Generous. Very generous."],
	MatchSim.Why.MESH: ["Hit your own fence. Bold.", "The fence didn't do anything to you."],
	MatchSim.Why.OUTPLAYED: ["Clean. Filthy, but clean.", "No notes.", "Somebody screenshot that.", "Charge them rent.", "That's going on the fridge."],
	MatchSim.Why.X3: ["Over the side fence and out of your life.", "Go fetch.", "The bar gets a souvenir."],
	MatchSim.Why.X4: ["Off the glass and out the back. Disgusting.", "Ball's in the Nile.", "Call it a flight, not a shot."],
	MatchSim.Why.BACK: ["Physics called. It took your side.", "It came back over. Rude."],
	MatchSim.Why.OWN: ["Wrong direction, chief.", "Own side. Own problem."],
}

static func line(why: int, tick: int) -> String:
	var p: Array = LINES.get(why, [""])
	return p[posmod(tick / 3, p.size())]

var view: MatchView
var _call: Label
var _sub: Label
var _call_t := 0.0
var _pops: Array[Label] = []
var _pop_i := 0
var _says: Array[PanelContainer] = [null, null, null, null]
var _say_t := [0.0, 0.0, 0.0, 0.0]
var _impact: ColorRect
var _hint: Label
var _ask: Label                  # who wants a seat
var _net: Label
var _keys: PanelContainer
var _keys_pad := -1               # shown for: 0 keyboard, 1 gamepad
var _keys_rev := -1
var _toast: Label
var _toast_t := 0.0
var _board: Control
var _arc: Control                # how well prepared you are, beside you
var _arc_a := 0.0
var _arc_p := 0.0
var _rally: Label
var _rep := 0.0
var _hint_t := 0.0
var _names := ["", ""]

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_impact = ColorRect.new()
	_impact.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_impact.mouse_filter = MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/impact.gdshader")
	_impact.material = m
	_impact.visible = false
	add_child(_impact)
	_arc = Control.new()
	_arc.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_arc.mouse_filter = MOUSE_FILTER_IGNORE
	_arc.draw.connect(_draw_arc)
	add_child(_arc)
	_board = Control.new()
	_board.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_board.mouse_filter = MOUSE_FILTER_IGNORE
	_board.draw.connect(_draw_board)
	add_child(_board)
	_call = _big(104, 0.055)
	_sub = _big(34, 0.055)
	_sub.position.y += 112
	_sub.add_theme_font_override("font", UI.font(500, 90))
	_sub.add_theme_stylebox_override("normal", UI.box(Color(UI.INK, 0.88), 0.0, 10, 18))      # the neon sign is right behind it
	for i in 10:
		var l := UI.label("", 32, UI.CREAM, 800, 80)
		l.add_theme_constant_override("outline_size", 10)
		l.add_theme_color_override("font_outline_color", Color(UI.INK, 0.85))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.visible = false
		add_child(l)
		_pops.append(l)
	for i in 4:
		var p := PanelContainer.new()
		var s := UI.box(UI.CREAM, 0.06, 12, 12)
		p.add_theme_stylebox_override("panel", s)
		var t := UI.label("", 26, UI.INK, 700, 90)
		p.add_child(t)
		p.visible = false
		p.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(p)
		_says[i] = p
	_net = UI.label("", 22, UI.CREAM, 600, 90)
	_net.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	_net.grow_horizontal = GROW_DIRECTION_BEGIN
	_net.offset_right = -28; _net.offset_top = 22
	_net.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_shade(_net)
	add_child(_net)
	_keys = UI.panel(0.90, 18)
	_keys.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	_keys.grow_horizontal = GROW_DIRECTION_BEGIN
	_keys.mouse_filter = MOUSE_FILTER_IGNORE
	_keys.visible = false
	add_child(_keys)
	_rally = UI.label("", 24, UI.CREAM, 700, 85)
	_rally.position = Vector2(36, 164)
	_shade(_rally)
	add_child(_rally)
	_hint = UI.label("", 25, UI.CREAM, 500, 90)
	_hint.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	_hint.grow_horizontal = GROW_DIRECTION_BOTH
	_hint.grow_vertical = GROW_DIRECTION_BEGIN
	_hint.offset_bottom = -26
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_shade(_hint)
	add_child(_hint)
	_ask = UI.label("", 32, UI.LEMON, 700, 90)
	_ask.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	_ask.grow_horizontal = GROW_DIRECTION_BOTH
	_ask.grow_vertical = GROW_DIRECTION_BEGIN
	_ask.offset_bottom = -62
	_ask.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_shade(_ask)
	add_child(_ask)
	_toast = UI.label("", 24, UI.LEMON, 600, 90)
	_toast.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	_toast.grow_vertical = GROW_DIRECTION_BEGIN
	_toast.offset_left = 32; _toast.offset_bottom = -26
	_shade(_toast)
	add_child(_toast)

func _shade(l: Label) -> void:
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color(UI.INK, 0.75))
	l.mouse_filter = MOUSE_FILTER_IGNORE

func _big(size_: int, y: float) -> Label:
	var l := UI.label("", size_, UI.CREAM, 800, 75)
	l.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	l.anchor_top = y; l.anchor_bottom = y
	l.grow_horizontal = GROW_DIRECTION_BOTH
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_constant_override("outline_size", size_ / 5)
	l.add_theme_color_override("font_outline_color", Color(UI.INK, 0.9))
	l.modulate.a = 0.0
	add_child(l)
	return l

var _lost := false           # the match waits for someone
var hush := false            # a menu is open on top
var lesson := false          # the tutorial has its own panel in the scoreboard's place

func bind(v: MatchView) -> void:
	view = v
	v.called.connect(call_out)
	v.popped.connect(pop)
	v.said.connect(say)

func reset() -> void:
	_call_t = 0.0
	_hint_t = 26.0
	for l in _pops: l.visible = false
	for p in _says: p.visible = false
	_impact.visible = false

func toast(s: String) -> void:
	_toast.text = s
	_toast_t = 5.0

var quiet := false            # the shot lab: its sliders are where the big words go

func call_out(text: String, sub: String, col: Color) -> void:
	if quiet:
		return
	_call.text = text
	_sub.text = sub
	_sub.visible = sub != ""
	_call.add_theme_color_override("font_color", col)
	_call_t = 2.1
	_call.pivot_offset = _call.get_combined_minimum_size() * 0.5
	var tw := create_tween()
	_call.scale = Vector2(1.7, 0.6)
	_call.rotation = -0.05
	tw.tween_property(_call, "scale", Vector2(0.94, 1.08), 0.10).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_call, "rotation", -0.022, 0.10)
	tw.tween_property(_call, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func pop(text: String, at: Vector3, col: Color, size_: int) -> void:
	if view == null or view.cam.is_position_behind(at):
		return
	var l := _pops[_pop_i]
	_pop_i = (_pop_i + 1) % _pops.size()
	l.text = text
	l.add_theme_font_size_override("font_size", size_)
	l.add_theme_color_override("font_color", col)
	l.reset_size()
	var sz := l.get_combined_minimum_size()
	var p := _to_ui(at) - sz * 0.5
	p.x = clampf(p.x, 20, size.x - sz.x - 20)
	p.y = clampf(p.y, 290, size.y - 90)          # below the call-out
	l.position = p
	l.pivot_offset = sz * 0.5
	l.visible = true
	l.modulate.a = 1.0
	l.scale = Vector2(1.5, 1.5)
	var tw := create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "position:y", p.y - 46, 0.95).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.35).set_delay(0.6)
	tw.tween_callback(l.hide)

func _to_ui(at: Vector3) -> Vector2:
	return view.cam.unproject_position(at) * (size / Vector2(view.get_viewport().get_visible_rect().size))

func say(slot: int, text: String) -> void:
	var p := _says[slot]
	(p.get_child(0) as Label).text = text
	p.reset_size()
	p.visible = true
	_say_t[slot] = 2.2
	p.scale = Vector2(0.3, 0.3)
	create_tween().tween_property(p, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _process(dt: float) -> void:
	if view == null or view.roll == null or hush:
		visible = false
		return
	visible = true
	var r := view.roll
	var m := r.sim
	_board.queue_redraw()
	_arc.queue_redraw()
	_call_t -= dt
	var lost: bool = Net.cut_off() or not Net.away.is_empty()
	if lost:
		_call.text = "CONNECTION LOST"
		_call.add_theme_color_override("font_color", UI.CORAL)
		_sub.text = "The host is gone, moving the match" if Net.moving else "Trying to get back to the host" if Net.cut_off() else "Waiting for " + " and ".join(Net.away)
		_sub.visible = true
		_call_t = 0.5
	elif _lost:
		call_out("BACK ON", "Same score, the point starts again", UI.LEMON)
	_lost = lost
	var a := clampf(_call_t * 4.0, 0.0, 1.0)
	_call.modulate.a = a
	_sub.modulate.a = a
	_rep = move_toward(_rep, 1.0 if view.in_replay else 0.0, dt * 5.0)
	for i in 4:
		var p := _says[i]
		_say_t[i] -= dt
		if p.visible:
			var f := view.fruits[i]
			if _say_t[i] <= 0.0 or f == null:
				p.visible = false
				continue
			var at := f.global_position + Vector3(0, 2.3, 0)
			var s := _to_ui(at)
			p.pivot_offset = Vector2(p.size.x * 0.5, p.size.y)
			p.position = Vector2(clampf(s.x - p.size.x * 0.5, 16, size.x - p.size.x - 16), clampf(s.y - p.size.y - 6, 150, size.y - 120))
			p.modulate.a = clampf(_say_t[i] * 5.0, 0, 1)
	# impact lines
	var amt := maxf(0.0, view._smash_glow)
	_impact.visible = amt > 0.02
	if _impact.visible:
		var mt := _impact.material as ShaderMaterial
		mt.set_shader_parameter("amount", amt)
		mt.set_shader_parameter("dark", amt * 0.35)
		if not view.cam.is_position_behind(view.ball.global_position):
			mt.set_shader_parameter("centre", (_to_ui(view.ball.global_position) / size).clamp(Vector2(0.2, 0.2), Vector2(0.8, 0.8)))
	# connection
	var parts := []
	match Net.conn_kind() if Opt.show_ping else "":
		"direct", "relay": parts.append("%s  %d ms" % ["Direct" if Net.conn_kind() == "direct" else "Relay", roundi(r.rtt)])
		"host":
			for id: int in Net.players:
				if id != 0:
					var p: Dictionary = Net.players[id]
					parts.append("%s  %s %d ms" % [p.name, "direct" if p.kind == "direct" else "relay", int(p.ping)])
	if Net.code != "" and Net.mode != "solo":
		parts.append("Room " + Net.code)
	if Opt.show_fps:
		parts.append("%d fps" % Engine.get_frames_per_second())
	_net.text = "\n".join(parts)
	_keys.visible = Opt.show_keys and r.seat >= 0 and _rep < 0.01
	if _keys.visible:
		if _keys_pad != int(view.controls.pad) or _keys_rev != Binds.rev:
			_keys_pad = int(view.controls.pad)
			_keys_rev = Binds.rev
			_fill_keys()
		_keys.offset_right = -24
		_keys.offset_top = 22.0 + (_net.get_minimum_size().y + 12.0 if _net.text != "" else 0.0)
	_rally.text = "Rally %d" % m.rally if m.rally >= 6 and m.ph == MatchSim.Ph.RALLY else ""
	_toast_t -= dt
	_toast.modulate.a = clampf(_toast_t * 2.0, 0, 1)
	_hint_t -= dt
	_hint.text = _hint_text(m, r.seat)
	_ask.text = _seat_text(r.seat)
	_ask.modulate.a = 1.0 - _rep
	_hint.modulate.a = 1.0 - _rep
	for t in 2:
		_names[t] = view.team_name(t)

## Spectators asking for a seat, and those on court giving one.
func _seat_text(s: int) -> String:
	var pad := view.controls.pad
	if Net.mode == "solo":
		return ""
	if s < 0:
		if Net.swaps.values().has(Net.my_id):
			return "You're in after this point"
		if Net.hands.has(Net.my_id):
			return "Your hand is up, waiting for someone to say yes"
		return "Spectating  ·  %s to ask for a seat" % ("Start" if pad else "H")
	if Net.swaps.has(s) and Net.players.has(Net.swaps[s]):
		return "%s takes your seat after this point  ·  %s to keep it" % [Net.players[Net.swaps[s]].name, "Start" if pad else "H"]
	var o := Net.offer()
	if o.is_empty():
		return ""
	return "%s wants to play  ·  %s to %s" % [Net.players[o.to].name, "Start" if pad else "H", "give them your seat" if o.slot == s else "swap them in for a bot"]

func _hint_text(m: MatchSim, s: int) -> String:
	var pad := view.controls.pad
	if lesson:
		return ""
	if s < 0:
		return ""
	if m.ph == MatchSim.Ph.SERVE and m.server() == s:
		return "%s   hold, let go %s" % ["%s flat   %s spin   %s slice" % [Binds.text("flat", pad), Binds.text("top", pad), Binds.text("slice", pad)], "in the green" if Opt.timing == 0 else "in the middle of the toss"]
	if m.ph == MatchSim.Ph.SERVE and m.golden() and MatchSim.team(s) != m.srv_team:
		return "Golden point: %s to change the receiving side" % Binds.text("lob", pad)
	if m.ph == MatchSim.Ph.RALLY and m.exited == 1 and MatchSim.team(s) != m.last_team:
		return "It's outside! Run through the side door and hit it back"
	if _hint_t > 0.0 and not Opt.show_keys and m.games[0] + m.games[1] == 0 and m.sets[0] + m.sets[1] == 0:
		var k := func(id: String) -> String: return Binds.text(id, pad)
		var how := "" if pad else Binds.move_text().replace("W A S D", "WASD") + " move   mouse aim   "
		return (how + "%s flat   %s slice   %s kick smash   %s lob   %s touch   %s dash   %s camera     let go when %s" % [k.call("flat"), k.call("slice"), k.call("top"), k.call("lob"), k.call("touch"), k.call("dash"), k.call("cam"), Opt.cue()]).replace("Left click", "LMB").replace("Right click", "RMB")
	return ""

## The buttons to press (see Binds), then what that does with a low and with a high ball: [shot, its trail (MatchView.TRAIL), a variation of it, its trail].
const SHOTS := [
	[["flat"], ["Flat", "plain"], ["Smash", "power"]],
	[["slice"], ["Slice", "soft"], ["Bandeja", "soft", "arc over 60%: Vibora", "power"]],
	[["top"], ["Flat", "plain"], ["Kick smash", "kick", "aim wide: Rulo", "power"]],
	[["lob"], ["Lob", "plain"], ["Lob", "plain"]],
	[["touch", "flat"], ["Chiquita", "soft"], ["Drop shot", "soft"]],
	[["touch", "slice"], ["Drop shot", "soft"], ["Drop shot", "soft"]]]

func _chips(keys: Array) -> HBoxContainer:
	var h := UI.hbox(5)
	h.size_flags_vertical = SIZE_SHRINK_BEGIN
	for i in keys.size():
		if i > 0:
			h.add_child(UI.label("+", 18, UI.DIM, 600, 90))
		var c := PanelContainer.new()
		var b := UI.box(Color(UI.CREAM, 0.94), 0.0, 6, 3)
		b.content_margin_top = 1.0
		b.content_margin_bottom = 1.0
		c.add_theme_stylebox_override("panel", b)
		c.add_child(UI.label(keys[i], 18, UI.INK, 700, 90))
		h.add_child(c)
	return h

func _shot(s: Array) -> VBoxContainer:
	var v := UI.vbox(-2)
	for i in range(0, s.size(), 2):
		var h := UI.hbox(8)
		v.add_child(h)
		var dot := UI.label("●", 13, MatchView.TRAIL[s[i + 1]], 600, 100)
		dot.size_flags_vertical = SIZE_SHRINK_CENTER
		h.add_child(dot)
		h.add_child(UI.label(s[i], 21 if i == 0 else 17, UI.CREAM if i == 0 else Color(UI.CREAM, 0.72), 600 if i == 0 else 500, 92))
	return v

func _fill_keys() -> void:
	for c in _keys.get_children():
		c.free()
	var v := UI.vbox(12)
	_keys.add_child(v)
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 22)
	g.add_theme_constant_override("v_separation", 9)
	v.add_child(g)
	for t in ["", "LOW BALL", "HIGH BALL"]:
		g.add_child(UI.label(t, 16, UI.DIM, 700, 95))
	for x: Array in SHOTS:
		g.add_child(_chips(x[0].map(func(id: String) -> String: return Binds.text(id, _keys_pad == 1))))
		g.add_child(_shot(x[1]))
		g.add_child(_shot(x[2]))
	v.add_child(HSeparator.new())
	var foot := UI.hbox(9)
	v.add_child(foot)
	for x: Array in [["Tap", "Block"], [Binds.text("dash", _keys_pad == 1), "Dash"], [Binds.text("cam", _keys_pad == 1), "Camera"]]:
		foot.add_child(_chips([x[0]]))
		foot.add_child(UI.label(x[1] + "   ", 19, UI.CREAM, 600, 92))

const PT := ["0", "15", "30", "40"]

const ARC := 4.0                  # half its width
const ARC_A := 0.84               # half its length, as an angle
const ARC_COL := Color(1.0, 0.70, 0.16)

const GREEN := Color(0.20, 0.90, 0.42)
var _arc_serve := false

## The arc beside you fills while you prepare: full, it is green, is the best shot you can hit. When to let go is the ball's business.
## For a serve it is a scale instead: let go when the line is in the green.
func _draw_arc() -> void:
	_draw_ring()
	var s := view.roll.seat if view and view.roll else -1
	var f: Fruit = view.fruits[s] if s >= 0 else null
	var on := f != null and not view.in_replay and (view.power >= 0.0 or view.sweep >= 0.0) and (Opt.timing == 0 or view.teach)
	if on:
		_arc_serve = view.sweep >= 0.0
		_arc_p = view.sweep if _arc_serve else view.power
	_arc_a = move_toward(_arc_a, float(on), get_process_delta_time() * (12.0 if on else 4.0))
	if f == null or view.in_replay or _arc_a <= 0.0 or view.cam.is_position_behind(f.global_position):
		_arc_a = 0.0
		return
	var feet := _to_ui(f.global_position * Vector3(1, 0, 1))
	var head := _to_ui(f.global_position * Vector3(1, 0, 1) + Vector3.UP * 1.6)
	var r := clampf(feet.distance_to(head) * 0.6, 56.0, 120.0)
	var o := feet.lerp(head, 0.5).clamp(Vector2(20, 160), size - Vector2(r + 20, r + 20))
	var bar := func(a: float, b: float, c: Color, w := ARC * 2.0 - 1.0) -> void:
		_arc.draw_arc(o, r, lerpf(ARC_A, -ARC_A, a), lerpf(ARC_A, -ARC_A, b), 32, Color(c, c.a * _arc_a), w, true)
	bar.call(0.0, 1.0, Color(UI.INK, 0.5), ARC * 2.0 + 2.0)
	if _arc_serve:
		var at := func(t: int) -> float: return float(t) / T.SERVE_SWEEP
		var z := [0.0, at.call(T.SERVE_AT - T.SERVE_GOOD), at.call(T.SERVE_AT - T.SERVE_OK), at.call(T.SERVE_AT + T.SERVE_OK + 1), at.call(T.SERVE_AT + T.SERVE_GOOD + 1), 1.0]
		var cols := [Color(ARC_COL, 0.42), Color(ARC_COL, 0.95), GREEN, Color(ARC_COL, 0.95), Color(UI.CORAL, 0.5)]
		for i in 5:
			bar.call(z[i], z[i + 1], cols[i])
		var n := Vector2.from_angle(lerpf(ARC_A, -ARC_A, _arc_p))
		_arc.draw_line(o + n * (r - 10.0), o + n * (r + 10.0), Color(1, 1, 1, _arc_a), 4.0, true)
	elif _arc_p > 0.02:
		bar.call(0.0, minf(_arc_p, 1.0), GREEN if _arc_p >= 0.99 else Color(ARC_COL, 0.95))
		bar.call(0.492, 0.508, Color(UI.INK, 0.85))      # half way

## A ring that closes on the ball, for the balls that want the exact moment.
func _draw_ring() -> void:
	if view == null or view.ring > 1.0 or view.in_replay or not view.ball.visible or view.cam.is_position_behind(view.ball.global_position):
		return
	var p := _to_ui(view.ball.global_position)
	var r := maxf(15.0, p.distance_to(_to_ui(view.ball.global_position + view.cam.global_basis.y * 0.17)))
	if view.green > 0.0:
		_arc.draw_circle(p, r + 5.0, Color(UI.MINT, 0.35), false, 8.0, true)
	_arc.draw_circle(p, r, Color(UI.INK, 0.45), false, 6.0, true)
	_arc.draw_circle(p, r, Color(UI.MINT, 0.95), false, 3.0, true)
	var out := maxf(2.0, r * lerpf(1.0, 4.6, view.ring))      # outside it is early, on the inner one it is time, inside it is late
	var a := smoothstep(1.0, 0.85, view.ring)
	_arc.draw_circle(p, out, Color(UI.INK, 0.4 * a), false, 6.5, true)
	_arc.draw_circle(p, out, Color(UI.CORAL if view.ring < 0.0 and view.green <= 0.0 else UI.CREAM, 0.95 * a), false, 3.5, true)

func _draw_board() -> void:
	if view == null or view.roll == null:
		return
	if _rep < 0.5 and not lesson:
		_draw_score()
	if _rep > 0.0:
		var h := 92.0 * _rep
		_board.draw_rect(Rect2(0, 0, size.x, h), Color(0.02, 0.01, 0.03))
		_board.draw_rect(Rect2(0, size.y - h, size.x, h), Color(0.02, 0.01, 0.03))
		if _rep > 0.6:
			_board.draw_circle(Vector2(54, 47), 9, UI.CORAL if fmod(Time.get_ticks_msec() / 1000.0, 1.0) < 0.6 else Color(UI.CORAL, 0.25))
			_board.draw_string(UI.font(800, 80), Vector2(76, 60), "REPLAY", HORIZONTAL_ALIGNMENT_LEFT, -1, 38, UI.CREAM)

func _draw_score() -> void:
	var m := view.roll.sim
	var f := UI.font(700, 80)
	var fb := UI.font(800, 80)
	var x := 32.0
	var y := 28.0
	var nw := 0.0
	for t in 2:
		nw = maxf(nw, f.get_string_size(_names[t], HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x)
	nw = clampf(nw, 190, 460)
	var sets := m.sets_to > 1
	var w := nw + 46 + (46 if sets else 0) + 52 + 74
	_board.draw_style_box(UI.box(Color(UI.INK, 0.88), 0.0, 10, 0), Rect2(x, y, w, 100))
	for t in 2:
		var ry := y + t * 50.0
		_board.draw_rect(Rect2(x, ry + 9, 6, 32), UI.TEAM[t])
		if m.srv_team == t:
			_board.draw_circle(Vector2(x + 24, ry + 25), 6.5, Color(0.85, 1.0, 0.25))
		_board.draw_string(f, Vector2(x + 40, ry + 35), _names[t], HORIZONTAL_ALIGNMENT_LEFT, nw, 27, UI.CREAM)
		var cx := x + 46 + nw
		if sets:
			_board.draw_string(f, Vector2(cx, ry + 36), str(m.sets[t]), HORIZONTAL_ALIGNMENT_CENTER, 46, 29, UI.DIM)
			cx += 46
		_board.draw_string(f, Vector2(cx, ry + 36), str(m.games[t]), HORIZONTAL_ALIGNMENT_CENTER, 52, 30, UI.CREAM)
		cx += 52
		_board.draw_rect(Rect2(cx, ry + (4 if t == 0 else 2), 70, 44), UI.LEMON if m.golden() else UI.CREAM)
		var pt: String = str(m.pts[t]) if m.tb else PT[mini(m.pts[t], 3)]
		_board.draw_string(fb, Vector2(cx, ry + 37), pt, HORIZONTAL_ALIGNMENT_CENTER, 70, 33, UI.INK)
