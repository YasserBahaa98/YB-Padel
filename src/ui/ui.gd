class_name UI
## Small kit: colours, fonts and slanted sporty widgets.

const INK := Color(0.075, 0.045, 0.115)
const PLUM := Color(0.16, 0.09, 0.22)
const CREAM := Color(1.0, 0.965, 0.89)
const DIM := Color(1.0, 0.965, 0.89, 0.62)
const CORAL := Color(1.0, 0.36, 0.30)
const LEMON := Color(1.0, 0.83, 0.24)
const MINT := Color(0.30, 0.90, 0.68)
const TEAM: Array[Color] = [Color(1.0, 0.42, 0.33), Color(0.26, 0.82, 0.86)]

static var _f := {}

static func font(weight := 700, stretch := 75) -> SystemFont:
	var k := weight * 1000 + stretch
	if not _f.has(k):
		_f[k] = Arena.font(weight, stretch)
	return _f[k]

static func box(c: Color, skew := 0.0, radius := 6, pad := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.skew = Vector2(skew, 0)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad + 6
	s.content_margin_right = pad + 6
	s.content_margin_top = pad * 0.55
	s.content_margin_bottom = pad * 0.55
	s.anti_aliasing_size = 1.2
	return s

## Vertical fov that keeps the 16:9 framing on narrower windows (16:10 laptops, 4:3).
static func fov(f: float, on: Vector2) -> float:
	var a := on.x / maxf(on.y, 1.0)
	return f if a >= 16.0 / 9.0 else rad_to_deg(2.0 * atan(tan(deg_to_rad(f) * 0.5) * 16.0 / 9.0 / a))

static func label(text: String, size := 26, c := CREAM, weight := 600, stretch := 85) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(weight, stretch))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	return l

static func style(b: Button, accent: Color, size := 34) -> void:
	b.add_theme_font_override("font", font(700, 80))
	b.add_theme_font_size_override("font_size", size)
	var n := box(Color(0.27, 0.16, 0.36, 0.92), 0.16)
	var h := box(accent, 0.16)
	h.expand_margin_left = 8
	h.expand_margin_right = 8
	var p := box(accent.darkened(0.18), 0.16)
	var d := box(Color(PLUM, 0.45), 0.16)
	for e: Array in [["normal", n], ["hover", h], ["pressed", p], ["focus", h], ["hover_pressed", p], ["disabled", d]]:
		b.add_theme_stylebox_override(e[0], e[1])
	b.add_theme_color_override("font_color", CREAM)
	for k: String in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, INK)
	b.add_theme_color_override("font_disabled_color", Color(CREAM, 0.3))

static func btn(text: String, cb: Callable, accent := CORAL, size := 34) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	style(b, accent, size)
	b.pressed.connect(func() -> void:
		Sfx.ui("ui_ok")
		cb.call())
	b.mouse_entered.connect(func() -> void: if not b.disabled: b.grab_focus())
	b.focus_entered.connect(func() -> void: Sfx.ui("ui_move"))
	return b

static func panel(alpha := 0.86, pad := 26) -> PanelContainer:
	var p := PanelContainer.new()
	var s := box(Color(INK, alpha), 0.0, 14, pad)
	s.content_margin_top = pad
	s.content_margin_bottom = pad
	p.add_theme_stylebox_override("panel", s)
	return p

static func vbox(gap := 12) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	return v

static func hbox(gap := 12) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	return h

static func edit(text: String, hint: String, max_len: int, size := 34) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.placeholder_text = hint
	e.max_length = max_len
	e.add_theme_font_override("font", font(700, 85))
	e.add_theme_font_size_override("font_size", size)
	e.add_theme_color_override("font_color", CREAM)
	e.add_theme_color_override("font_placeholder_color", Color(CREAM, 0.35))
	e.add_theme_color_override("caret_color", LEMON)
	var n := box(Color(0, 0, 0, 0.45), 0.0, 6)
	n.border_width_bottom = 3
	n.border_color = Color(CREAM, 0.25)
	var f: StyleBoxFlat = n.duplicate()
	f.border_color = LEMON
	e.add_theme_stylebox_override("normal", n)
	e.add_theme_stylebox_override("focus", f)
	return e

## "< value >" picker; cb(index) is called on change.
static func pick(title: String, items: Array, at: int, cb: Callable, wide := 190) -> HBoxContainer:
	var h := hbox(8)
	var t := label(title, 26, DIM)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	var v := label(str(items[at]), 28, CREAM, 700)
	v.custom_minimum_size.x = wide
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var st := {"i": at}
	var go := func(d: int) -> void:
		st.i = posmod(st.i + d, items.size())
		v.text = str(items[st.i])
		cb.call(st.i)
	var a := btn("<", go.bind(-1), LEMON, 26)
	var b := btn(">", go.bind(1), LEMON, 26)
	a.tooltip_text = title + ": previous"
	b.tooltip_text = title + ": next"
	h.add_child(a); h.add_child(v); h.add_child(b)
	a.focus_neighbor_right = a.get_path_to(b)      # by its own search a gamepad may jump to a nearer button above or below
	b.focus_neighbor_left = b.get_path_to(a)
	return h

static func slider(title: String, at: float, cb: Callable) -> HBoxContainer:
	var h := hbox(14)
	var t := label(title, 26, DIM)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	var s := HSlider.new()
	s.min_value = 0; s.max_value = 1; s.step = 0.05; s.value = at
	s.custom_minimum_size = Vector2(290, 34)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bg := box(Color(0, 0, 0, 0.5), 0, 5, 0); bg.content_margin_top = 5; bg.content_margin_bottom = 5
	var fg := box(LEMON, 0, 5, 0); fg.content_margin_top = 5; fg.content_margin_bottom = 5
	s.add_theme_stylebox_override("slider", bg)
	s.add_theme_stylebox_override("grabber_area", fg)
	s.add_theme_stylebox_override("grabber_area_highlight", fg)
	s.tooltip_text = title
	s.value_changed.connect(cb)
	h.add_child(s)
	return h
