class_name Lab extends Tutor
## A court to try out the numbers of the kick smash and the lob: sliders, a machine that hits one of any quality, and what
## the ball did in figures. Nothing here reaches a match; "Copy numbers" is how a good set gets into T.TUNE.

const TABS := [["Kick smash", "KICK SMASH", "kick_"], ["Lob", "THE LOB", "lob_"]]

var _tab := 0
var _quality := 0.8

func _init(v: MatchView, h: Hud) -> void:
	super(v, h, 0)

func _ready() -> void:
	super()
	hud.quiet = true
	_open(0)

func _mine(_k: String) -> bool:
	return true

func _open(i: int) -> void:
	_tab = i
	for j in LESSONS.size():
		if LESSONS[j].t == TABS[i][1]:
			_go(j)

func _build() -> void:
	_new_box()
	var top := UI.hbox(10)
	for i in TABS.size():
		top.add_child(_button(TABS[i][0], _open.bind(i), UI.MINT if i == _tab else UI.LEMON))
		(top.get_child(i) as Button).modulate.a = 1.0 if i == _tab else 0.6
	_box.add_child(top)
	_sliders(TABS[_tab][2])
	_box.add_child(UI.label("Machine", 25, UI.LEMON, 700, 85))
	_row("Quality of its shot", 0.0, 1.0, _quality, func(x: float) -> String: return "%d%%" % roundi(x * 100.0), func(x: float) -> void: _quality = x)
	_box.add_child(_button("Hit one", fire, UI.MINT))

## The machine plays the shot from where the lobs come down, aimed where the pupil last pointed.
func fire() -> void:
	hit = {}
	_landed = false
	_passed = false
	var q := m.pl[0]
	var p := Vector3(0.4, 0.9, 8.2) if _tab == 1 else (Vector3(drop.x, T.Y_OVER, clampf(drop.z - 1.4, 1.5, 8.0)) if placed else Vector3(0.4, T.Y_OVER, 3.0))
	_put(0, Vector3(p.x - (T.LAT if _tab == 1 else 0.28), 0, p.z + 0.3))
	_put(2, Vector3(-2.9, 0, -8.2))
	m.ph = MatchSim.Ph.RALLY
	m.pt = 0
	m.last_team = 1
	m.last_slot = 2
	m.is_serve = false
	m.must_bounce = false
	m.exited = 0
	m.crossed = true
	m.bounces = 1
	m.walled = false
	m.dip = false
	m.rally = 3
	m.ball.p = p
	m.ball.v = Vector3(0, 0, 4)
	roll.prev_ball = p
	q.st = Pl.RECOVER
	q.t = 0
	q.rec = T.RECOVER_BIG
	q.over = _tab == 0
	q.side = 1
	q.charge = 1.0
	q.err = 0
	q.last_q = 1.0
	q.ax = clampf(_aim.x, -0.75, 0.75)             # a rulo has nothing to tune here
	q.az = _aim.y
	q.hx = p.x; q.hy = p.y; q.hz = p.z
	q.b = Inp.LOB if _tab == 1 else Inp.TOP
	m.machine = _quality
	_phase("live")
	m._hit(0)
	m.machine = -1.0
	for e in m.events:
		roll.events.append(e)
	m.events.clear()

func _on(e: Dictionary) -> void:
	super(e)
	if e.type == "hit" and e.slot == 0 and e.kind in [T.K.KICK, T.K.LOB]:
		_say.add_theme_color_override("font_color", UI.LEMON)
		_say.text = report(m.ball, e.kind, e.grade)

## What this ball is about to do, in figures.
static func report(ball: Ball, kind: int, grade: float) -> String:
	var b := Ball.new()
	b.copy_from(ball)
	var out := "%d%%, %d m/s. " % [roundi(grade * 100.0), roundi(b.v.length())]
	var sg := signf(b.p.z)
	var bn := 0
	var top := 0.0
	for k in 1200:
		var e := b.step(T.DT / T.SUB)
		if bn > 0:
			top = maxf(top, b.p.y)
		if e == Ball.EXIT and bn == 1:
			return out + "Leaves the court over the %s." % ("side" if absf(b.p.x) >= T.HALF_W else "back")
		if e == Ball.NET:
			return out + ("Jumps to %.1f m and comes back into the net." % top if bn > 0 else "Into the net.")
		if bn == 1 and b.p.z * sg > 0.0:
			return out + "Jumps to %.1f m, back over the net at %.1f m." % [top, b.p.y]
		if e == Ball.FLOOR:
			bn += 1
			if bn == 1:
				if not Ball.inside(b.p):
					return out + "Out."
				out += "In the air %.1f s. " % (k / 120.0) if kind == T.K.LOB else ""
				out += "Lands %.1f m deep. " % absf(b.p.z) if kind == T.K.LOB else ""
			elif bn == 2:
				return out + "Jumps to %.1f m, lands again %.1f m from the glass." % [top, T.HALF_L - absf(b.p.z)]
	return out

func _pass() -> void:
	_passed = true
	_later()

func _miss(why: String) -> void:
	_passed = false
	if hit.is_empty() or hit.kind not in LESSONS[at].kind:
		_say.add_theme_color_override("font_color", UI.CORAL)
		_say.text = why
	_later()

func _draw_text(_l: Dictionary) -> void:
	_head.text = "SHOT LAB"
	_title.text = TABS[_tab][0].to_upper()
	_text.text = "Move the sliders on the right, then hit it with [b][color=#ffd43d]%s[/color][/b] or let the machine do it. Your changes are kept, but only for the lab and the tutorial's kick smash." % _key(LESSONS[at].key)
	_dots.text = ""
	_foot.text = "%s%s menu" % [_key("place") + " move the lob     " if _tab == 0 else "", "Start" if view.controls.pad else "Esc"]
	if phase == "place":
		_say.add_theme_color_override("font_color", UI.LEMON)
		_say.text = "Where should the lobs come down? Click on your half of the court."

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.physical_keycode in [KEY_N, KEY_P] or e is InputEventJoypadButton and e.button_index == JOY_BUTTON_BACK:
		return                          # no lessons to skip here
	super(e)
