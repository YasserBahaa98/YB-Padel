class_name Lab extends Tutor
## A court to try out the numbers of the kick smash and the lob: sliders, a machine that hits one of any quality, and what
## the ball did in figures. The kick smash is all machine: click where it is struck and where it lands, then hit it as often as you like. Nothing here reaches a match; "Copy numbers" is how a good set gets into T.TUNE.

static var file := "user://lab.cfg"
const SAVED := 1                 # one more whenever T.MIXED_TUNE changes
const NOT_IN := {T.Idea.A: ["kick_aim", "kick_h0", "kick_h1", "kick_jump"], T.Idea.MIXED: ["kick_aim"]}      # sliders a version has no use for
const IDEAS := [[T.Idea.OLD, "2.0", "86% goes over the side from anywhere."],
	[T.Idea.A, "Idea A", "Quality and the length of the flight decide."],
	[T.Idea.B, "Idea B", "In matches now. Deeper or further back needs more."],
	[T.Idea.MIXED, "Mixed", "Your zones. Outside them it loses quality."]]
const TABS := [["Kick smash", "KICK SMASH", "kick_"], ["Lob", "THE LOB", "lob_"]]

var _tab := 0
var _side: PanelContainer
var _box: VBoxContainer
var _quality := 0.8
var _aim := Vector2(0.1, 0.6)
var _from := Vector3(0.4, T.Y_OVER, 3.0)      # the kick smash: struck here ...
var _to := Vector3(0.4, 0, -5.7)              # ... and landing here
var _mine := false
var _to_mark: MeshInstance3D
var _held := false                # a press that began on the panel stays off the racket

func _init(v: MatchView, h: Hud) -> void:
	super(v, h, 0)

func _ready() -> void:
	var c := ConfigFile.new()
	if c.load(file) == OK:
		for k: String in T.TUNE:
			T.tune[k] = clampf(float(c.get_value("tune", k, T.TUNE[k][1])), T.TUNE[k][2], T.TUNE[k][3])
	if c.get_value("lab", "saved", 0) != SAVED:      # by an older build: take the new normals
		T.pick_idea(roundi(T.tune.kick_idea))
	_side = UI.panel(0.88, 20)
	_side.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	_side.grow_horizontal = GROW_DIRECTION_BEGIN
	_side.offset_right = -24
	_side.offset_top = 24
	add_child(_side)
	hud.quiet = true
	_to_mark = view.fx._quad(1.0, "land")
	(_to_mark.material_override as ShaderMaterial).set_shader_parameter("col", UI.MINT)
	super()
	_open(0)

func _exit_tree() -> void:
	super()
	hud.quiet = false
	if is_instance_valid(_to_mark):
		_to_mark.queue_free()
	T.tune = T.defaults()

func _save() -> void:
	var c := ConfigFile.new()
	for k: String in T.tune:
		c.set_value("tune", k, T.tune[k])
	c.set_value("lab", "saved", SAVED)
	c.save(file)

func _open(i: int) -> void:
	_tab = i
	for j in LESSONS.size():
		if LESSONS[j].t == TABS[i][1]:
			_go(j)
	_build()

## No focus here: Space and the arrows belong to the player on court.
func _button(text: String, cb: Callable, col: Color) -> Button:
	var b := Button.new()
	b.text = text
	UI.style(b, col, 24)
	b.focus_mode = FOCUS_NONE
	b.pressed.connect(cb)
	return b

func _row(title: String, a: float, b: float, at_: float, show: Callable, cb: Callable) -> void:
	var r := UI.slider(title, 0.0, func(_x: float) -> void: pass)
	(r.get_child(0) as Label).add_theme_font_size_override("font_size", 20)
	(r.get_child(0) as Label).custom_minimum_size.x = 268
	var s: HSlider = r.get_child(1)
	s.min_value = a; s.max_value = b; s.step = (b - a) / 200.0
	s.value = at_
	s.custom_minimum_size.x = 130
	s.focus_mode = FOCUS_NONE
	var v := UI.label(show.call(at_), 20, UI.CREAM, 700, 90)
	v.custom_minimum_size.x = 48
	r.add_child(v)
	s.value_changed.connect(func(x: float) -> void:
		v.text = show.call(x)
		cb.call(x))
	_box.add_child(r)

func _build() -> void:
	if _box:
		_side.remove_child(_box)
		_box.queue_free()
	_box = UI.vbox(7)
	_box.custom_minimum_size.x = 470        # narrow: their whole half has to stay in sight
	_side.add_child(_box)
	var top := UI.hbox(10)
	for i in TABS.size():
		top.add_child(_button(TABS[i][0], _open.bind(i), UI.MINT if i == _tab else UI.LEMON))
		(top.get_child(i) as Button).modulate.a = 1.0 if i == _tab else 0.6
	_box.add_child(top)
	if _tab == 0:
		var about := ""
		var row := UI.hbox(8)
		for one: Array in IDEAS:
			var on: bool = roundi(T.tune.kick_idea) == one[0]
			var b := _button(one[1], func() -> void:
				T.pick_idea(one[0])
				_save()
				_build(), UI.MINT if on else UI.LEMON)
			b.modulate.a = 1.0 if on else 0.6
			row.add_child(b)
			if on: about = one[2]
		_box.add_child(row)
		_box.add_child(UI.label(about, 19, UI.CREAM, 500, 90))
	for k: String in T.TUNE:
		if k.begins_with(TABS[_tab][2]) and k != "kick_idea" and k not in NOT_IN.get(roundi(T.tune.kick_idea), []):
			var e: Array = T.TUNE[k]
			_row(e[0], e[2], e[3], T.tune[k], func(x: float) -> String: return "%.2f" % x if e[3] < 10.0 else "%.1f" % x, func(x: float) -> void:
				T.tune[k] = x
				_save())
	var low := UI.hbox(10)
	low.add_child(_button("Back to normal", func() -> void:      # the numbers, not the version
		for k: String in T.TUNE:
			if k.begins_with(TABS[_tab][2]) and k != "kick_idea":
				T.tune[k] = T.normal(k, roundi(T.tune.kick_idea))
		_save()
		_build(), UI.CORAL))
	low.add_child(_button("Copy numbers", func() -> void:
		var s := "YB Padel shot lab"
		for k: String in T.TUNE:
			s += "\n%s = %.3f   (%s, normal %.2f)" % [k, T.tune[k], T.TUNE[k][0], T.normal(k, roundi(T.tune.kick_idea))]
		DisplayServer.clipboard_set(s)
		hud.toast("Copied. Paste it anywhere."), UI.MINT))
	_box.add_child(low)
	_box.add_child(UI.label("Machine", 25, UI.LEMON, 700, 85))
	_row("Quality of its shot", 0.0, 1.0, _quality, func(x: float) -> String: return "%d%%" % roundi(x * 100.0), func(x: float) -> void: _quality = x)
	_box.add_child(_button("Hit one" if _tab == 1 else "Hit it", fire, UI.MINT))
	_side.reset_size.call_deferred()

## The machine plays the shot: a kick smash from and to where the pupil clicked, a lob aimed where they last pointed.
func fire() -> void:
	hit = {}
	_landed = false
	_passed = false
	var q := m.pl[0]
	var p := Vector3(0.4, 0.9, 8.2) if _tab == 1 else _from
	_put(0, _feet())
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
	m.sure = false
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
	q.ax = _aim.x if _tab == 1 else _to.x / (T.half_w * 0.93)
	q.az = _aim.y if _tab == 1 else -_to.z / T.HALF_L
	q.hx = p.x; q.hy = p.y; q.hz = p.z
	q.b = Inp.LOB if _tab == 1 else Inp.TOP
	m.machine = _quality
	_phase("live")
	m._hit(0)
	m.machine = -1.0
	for e in m.events:
		roll.events.append(e)
	m.events.clear()

## Where the player stands for the machine's shot.
func _feet() -> Vector3:
	return Vector3(0.4 - T.LAT, 0, 8.5) if _tab == 1 else Vector3(_from.x - 0.28, 0, _from.z + 0.3)

## Their half: where it lands. The own half: where it is struck.
func _point(at_: Vector2, first: bool) -> void:
	var o := view.cam.project_ray_origin(at_)
	var d := view.cam.project_ray_normal(at_)
	if d.y > -0.001:
		return
	var g := o - d * (o.y / d.y)
	if first:                        # a drag stays with the spot it began on
		_mine = g.z > 0.0
	if _mine:
		_from = Vector3(clampf(g.x, 0.5 - T.half_w, T.half_w - 0.5), T.Y_OVER, clampf(g.z, 1.0, 8.5))
	else:
		_to = Vector3(clampf(g.x, -T.half_w * 0.93, T.half_w * 0.93), 0, g.z)
	_to.z = -clampf(-_to.z, MatchSim.kick_min(_from.z, _feet().z), T.SHOT[T.K.KICK][6])      # the shortest one that clears the net

func _process(dt: float) -> void:
	if _tab == 0 and phase in ["home", "place", "feed"]:      # nobody feeds here: it waits for the button
		_phase("idle")
	super(dt)
	_to_mark.visible = _tab == 0
	if _tab == 1 or Net.roll != roll:
		return
	if phase == "idle":
		_hold()
		_put(0, _feet())
	_to_mark.position = Vector3(_to.x, 0.018, _to.z)
	_to_mark.scale = Vector3.ONE * 1.1

func _input_now() -> int:
	if _tab == 0:
		view.controls.sample()
		return Inp.pack(Vector2.ZERO, view.controls.aim, 0)
	if phase == "home":
		return super()
	var i := view.controls.sample()
	if view.controls.pad:
		return i
	var on := _side.get_global_rect().has_point(get_global_mouse_position())
	var down := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)      # on the sliders that is no shot
	if not down:
		_held = false
	elif on and m.pl[0].st != Pl.CHARGE:
		_held = true
	if not on and not _held:
		_aim = view.controls.aim
		return i
	return Inp.pack(Inp.move(i), _aim, Inp.btn(i) & ~(Inp.FLAT | Inp.SLICE) if down else Inp.btn(i))

func _on(e: Dictionary) -> void:
	super(e)
	if e.type == "hit" and e.slot == 0 and e.kind in [T.K.KICK, T.K.LOB]:
		_say.add_theme_color_override("font_color", UI.LEMON)
		_say.text = report(m.ball, e.kind, e.grade)
		if e.kind == T.K.KICK and e.cost > 0.005:
			_say.text += " This spot cost %d%%." % roundi(e.cost * 100.0)
		if e.kind == T.K.KICK and MatchSim.is_x4(e.stand, e.aimed):
			_say.text += " An x4 needs %d%%." % roundi(T.X4_NEED * 100.0)
		elif e.kind == T.K.KICK:
			_say.text += " Over the side needs " + ("%d%%." % ceili(e.need * 100.0 - 0.001) if e.need <= 1.0 else "a shorter one from here.")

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
			if absf(b.p.z) <= T.DOOR:
				return out + "Jumps to %.1f m and rolls out of the open door." % top
			return out + "Leaves the court over the %s." % ("side" if absf(b.p.x) >= T.half_w else "back")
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
	var key := "[b][color=#ffd43d]%s[/color][/b]" % _key(LESSONS[at].key)
	_text.text = ("Move the sliders on the right, then hit it with %s or let the machine do it. Your changes are kept, but only in here." if _tab == 1 else "Click on their half: it lands there. Click on your half: it is hit from there. Pick the quality on the right and press Hit it, or %s.") % key
	_dots.text = ""
	_foot.text = "%s menu" % ("Start" if view.controls.pad else "Esc")

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.physical_keycode in [KEY_N, KEY_P] or e is InputEventJoypadButton and e.button_index == JOY_BUTTON_BACK:
		return                          # no lessons to skip here
	if _tab == 0:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_point(e.position, true)
		elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_point(e.position, false)
		elif Binds.pressed(e, "top") and not e is InputEventMouseButton:
			fire()
		return
	super(e)
