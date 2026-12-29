class_name Menu extends Control
## Title, lobby, settings, how-to, pause and results. All built in code from the UI kit.

signal quit_game
signal options_changed
signal lab
signal tutorial(lesson: int)      # -1: how to hit, in order; -2: the tactics, in order
var teaching := false             # a tutorial is running behind the menu
var lesson := -1                  # the one being practised, for "keep going" and "next"

## The pages of "How to play": short enough to read at a glance, the tutorial has the rest.
const HOW := {
	"Basics": [
		["Swing", "Hold a shot button, let go when the ball turns white in green light. Press once: mashing spoils it."],
		["Prepare", "Hold early. The arc beside you fills, all green is your best shot. Dashing while you hold empties a fifth of it."],
		["Feet", "Stand one step beside the ball. A small step off costs a fifth of the shot. Get there first, then hold."],
		["Serve", "Let go when the line is in the green. Flat is fast, {top} bends away, slice is slow and barely hops."],
	],
	"Attack": [
		["High balls", "Stand on the footprints until they are green. Flat is hardest, slice keeps you at the net."],
		["Kick smash", "{top}. Straight it comes back over everyone, at an angle it leaves over the side (x3). Wide and short is a rulo into the fence."],
		["x4", "Right at the net, tap a high ball down under you with flat or kick smash: out over the back."],
		["Jump", "Their kick smash flies home? Wait within 1.5 m of the net, let go as the ring closes. A low ball goes out over their back wall, a high one over the side. From further back it is only a save."],
	],
	"Defend": [
		["Glass", "Let it bounce, let it come off the glass, then play it."],
		["Smashes", "At the net tap exactly when the ball lights up, or let it go by and play it off the glass. Only a poor one can be hit back hard."],
		["Lob", "After a hard attack your drives from the back are slower, a lob is not. Prepare it well, then run to the net."],
		["Touch", "{touch} with {flat} is a chiquita, with slice a drop shot. Answer both with slice, or you lift them."],
		["Exit save", "The ball left the cage? Run out of the side door and play it before it bounces twice."],
		["Golden point", "At 40-40 the next point takes the game."],
	],
	"Controls": [],
}
var _tab := "Basics"
const TRAILS := [["Blue", "soft", "Blue: slow"], ["White", "plain", "White: normal"], ["Red", "power", "Red: power"], ["Green", "kick", "Green: kick smash"]]
const FIXED := [["Emotes", "1 - 7", "D-pad"], ["Ask for / give a seat", "H", "In the menu"], ["Menu", "Esc", "Start"]]      # the rest is in Binds

var page := ""
var _root: Control
var _prev := ""
var _note: Label
const REPORT := "user://YB Padel connection report.txt"
var _note_t := 0.0
var results := {}                # filled when a match ends

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_note = UI.label("", 26, UI.LEMON, 600, 90)
	_note.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	_note.grow_horizontal = GROW_DIRECTION_BOTH
	_note.offset_bottom = -30; _note.offset_top = -70
	_note.add_theme_constant_override("outline_size", 8)
	_note.add_theme_color_override("font_outline_color", UI.INK)
	add_child(_note)
	Net.changed.connect(func() -> void:
		if Net.mode in ["host", "client"] and Net.roll == null and page in ["main", "join", "wait", "lobby"]:
			_on_net())
	Net.changed.connect(func() -> void:
		if page == "pause" and _asked != str([Net.seats, Net.hands, Net.swaps]):
			show_page("pause"))
	Net.closed.connect(func(why: String) -> void:
		note(why)
		_why = why
		show_page("main" if why in ["The host left.", "That room is full."] else "trouble"))
	Net.note.connect(note)

func note(s: String) -> void:
	_note.text = s
	_note_t = 6.0

func _process(dt: float) -> void:
	_note_t -= dt
	_note.modulate.a = clampf(_note_t * 2.0, 0, 1)

var _key := ""
var _live: Array[Callable] = []  # text that changes (names, pings) without rebuilding the page

## The room talks every two seconds; only a real change rebuilds the page, and focus and half-typed names survive it.
func _on_net() -> void:
	var p := "wait" if Net.status != "" else "lobby"
	var key := str([Net.status, Net.code, Net.players.keys(), Net.seats, Net.queue, Net.cfg, Net.conn_kind(), _pick])
	if p == page and key == _key:
		for c in _live:
			c.call()
		return
	_key = key
	var f := get_viewport().gui_get_focus_owner()
	var tag := _tag(f)
	var typed: String = f.text if f is LineEdit else ""
	var caret: int = f.caret_column if f is LineEdit else 0
	var same := p == page
	show_page(p)
	if not same or tag == "":
		return
	for c: Control in _root.find_children("*", "Control", true, false):
		if _tag(c) == tag:
			if c is LineEdit:
				c.text = typed
				c.grab_focus.call_deferred()
				c.set.call_deferred("caret_column", caret)
			else:
				c.grab_focus.call_deferred()
			return

func _tag(c: Control) -> String:
	if c is LineEdit:
		return "edit"
	return c.text + "|" + c.tooltip_text if c is Button else ""

func show_page(p: String) -> void:
	var had := page
	if p in ["settings", "how", "lessons", "report"] and had not in ["settings", "keys", "how", "lessons", "report"]:
		_prev = had
	page = p
	if p != "keys":
		_grab = []
	_live.clear()
	if _root:
		_root.queue_free()
		_root = null
	if p == "":
		visible = false
		return
	visible = true
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_root.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_root)
	call("_" + p)
	if had != p:
		_root.modulate.a = 0.0
		_root.position.x = -46
		var tw := create_tween().set_parallel()
		tw.tween_property(_root, "modulate:a", 1.0, 0.18)
		tw.tween_property(_root, "position:x", 0.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	move_child(_note, -1)

func back() -> void:
	Sfx.ui("ui_back")
	match page:
		"lessons" when _prev == "":      # out of a picked lesson
			Net.leave()
			show_page("main")
		"trouble": show_page("main")
		"keys": show_page("settings")
		"settings", "how", "lessons", "report": show_page(_prev if _prev != "" else "main")
		"join", "wait":
			Net.leave()
			show_page("main")
		"pause": show_page("")
		"lobby":
			Net.leave()
			show_page("main")

func _focus(c: Control) -> void:
	c.grab_focus.call_deferred()

func _shade(w := 860.0) -> void:
	var g := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.colors = PackedColorArray([Color(UI.INK, 0.94), Color(UI.INK, 0.80), Color(UI.INK, 0.0)])
	gr.offsets = PackedFloat32Array([0.0, 0.74, 1.0])
	gt.gradient = gr
	g.texture = gt
	g.stretch_mode = TextureRect.STRETCH_SCALE
	g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	g.set_anchors_preset(PRESET_LEFT_WIDE)
	g.offset_left = -60
	g.offset_right = w
	g.mouse_filter = MOUSE_FILTER_IGNORE
	_root.add_child(g)

func _column(w := 560, x := 90, y := 70) -> VBoxContainer:
	var v := UI.vbox(12)
	v.position = Vector2(x, y)
	v.custom_minimum_size.x = w
	_root.add_child(v)
	return v

func _title(v: VBoxContainer, text: String, size_ := 76) -> void:
	v.add_child(UI.label(text, size_, UI.CREAM, 800, 75))

func _gap(v: Container, h := 14.0) -> void:
	var c := Control.new()
	c.custom_minimum_size.y = h
	v.add_child(c)

# ------------------------------------------------------------------ title

func _main() -> void:
	_shade()
	var v := _column(520, 90, 70)
	var t := UI.label("YB PADEL", 148, UI.CREAM, 800, 75)
	t.add_theme_constant_override("line_spacing", -20)
	v.add_child(t)
	v.add_child(UI.label("Fresh fruit. Old grudges.", 32, UI.LEMON, 500, 90))
	_gap(v, 22)
	var h := UI.btn("Open the club", func() -> void:
		_save_name()
		Net.host(), UI.CORAL)
	h.tooltip_text = "Host a room and get a code for your friends"
	v.add_child(h)
	v.add_child(UI.btn("Join with a code", func() -> void:
		_save_name()
		show_page("join"), UI.MINT))
	v.add_child(UI.btn("Warm up, doubles", func() -> void: _solo(false), UI.LEMON))
	v.add_child(UI.btn("Warm up, singles", func() -> void: _solo(true), UI.LEMON))
	v.add_child(UI.btn("Warm up, singles court", func() -> void: _solo(true, true), UI.LEMON))
	_bots(v)
	v.add_child(UI.btn("Tutorial", func() -> void:
		_save_name()
		lesson = -1
		show_page("lessons"), UI.LEMON))
	v.add_child(UI.btn("Shot lab", func() -> void:
		_save_name()
		lab.emit(), UI.LEMON))
	v.add_child(UI.btn("How to play", show_page.bind("how"), UI.LEMON))
	v.add_child(UI.btn("Settings", show_page.bind("settings"), UI.LEMON))
	v.add_child(UI.btn("Leave", func() -> void: quit_game.emit(), UI.CORAL))
	_picker()
	_focus(h)

var _name_edit: LineEdit
var _pick_name: Label
var _pick_tag: Label

func _picker() -> void:
	var p := UI.panel(0.80, 22)
	p.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	p.grow_horizontal = GROW_DIRECTION_BEGIN
	p.grow_vertical = GROW_DIRECTION_BEGIN
	p.offset_right = -70; p.offset_bottom = -92
	_root.add_child(p)
	var v := UI.vbox(8)
	v.custom_minimum_size.x = 560
	p.add_child(v)
	var row := UI.hbox(14)
	v.add_child(row)
	var a := UI.btn("<", _char.bind(-1), UI.LEMON)
	var b := UI.btn(">", _char.bind(1), UI.LEMON)
	a.tooltip_text = "Previous fruit"
	b.tooltip_text = "Next fruit"
	_pick_name = UI.label("", 44, UI.CREAM, 800, 80)
	_pick_name.size_flags_horizontal = SIZE_EXPAND_FILL
	_pick_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(a); row.add_child(_pick_name); row.add_child(b)
	a.focus_neighbor_right = a.get_path_to(b)      # by itself the pad jumps to the name box, which is nearer
	b.focus_neighbor_left = b.get_path_to(a)
	_pick_tag = UI.label("", 24, UI.DIM, 500, 90)
	_pick_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_pick_tag)
	_name_edit = UI.edit(Opt.name, "Your name", 14, 28)
	_name_edit.text_submitted.connect(func(_s: String) -> void: _save_name())
	_name_edit.focus_exited.connect(_save_name)
	v.add_child(_name_edit)
	_char(0)

func _char(d: int) -> void:
	Opt.char = posmod(Opt.char + d, Looks.CHARS.size())
	var c := Looks.ch(Opt.char)
	_pick_name.text = c.name
	_pick_tag.text = c.tag
	if d != 0:
		_save_name()

func _save_name() -> void:
	if is_instance_valid(_name_edit):
		Opt.name = _name_edit.text.strip_edges()
	Opt.save_all()
	Net.set_me(Opt.name if Opt.name != "" else str(Looks.ch(Opt.char).name), Opt.char)

const FORMATS: Array[String] = ["Doubles", "Singles", "Singles court"]

func _format() -> int:
	return int(Net.cfg.duel) + int(Net.cfg.duel and Net.cfg.narrow)

func _bots(v: Control) -> void:
	v.add_child(UI.pick("Bots", Bot.LEVELS, Opt.bots, func(i: int) -> void:
		Opt.bots = i
		Opt.save_all()))

func _solo(duel: bool, narrow := false) -> void:
	_save_name()
	Net.solo(duel, narrow)
	Net.start_match()

# ------------------------------------------------------------------ join / waiting

func _join() -> void:
	_shade()
	var v := _column()
	_title(v, "WHAT'S THE CODE?")
	v.add_child(UI.label("Four letters. The host has them.", 26, UI.DIM, 500, 90))
	_gap(v)
	var e := UI.edit(Opt.last_code.left(4), "ABCD", 0, 96)
	e.alignment = HORIZONTAL_ALIGNMENT_CENTER
	e.text_changed.connect(func(s: String) -> void:      # codes get pasted from chats, spaces and all
		var c := e.caret_column
		e.text = "".join(Array(s.to_upper().split("")).filter(func(x: String) -> bool: return x >= "A" and x <= "Z")).left(4)
		e.caret_column = c)
	var go := func() -> void:
		if e.text.strip_edges().length() == 4:
			Opt.last_code = e.text.strip_edges()
			Opt.save_all()
			Net.join(e.text)
		else:
			note("The code has four letters.")
	e.text_submitted.connect(func(_s: String) -> void: go.call())
	v.add_child(e)
	v.add_child(UI.btn("Walk in", go, UI.MINT))
	v.add_child(UI.btn("It does not work", show_page.bind("report"), UI.LEMON))
	v.add_child(UI.btn("Back", back, UI.CORAL))
	_focus(e)

func _wait() -> void:
	_shade()
	var v := _column()
	_title(v, Net.status if Net.status != "" else "One second...", 56)
	v.add_child(UI.label("Direct lines are tried first. If a network blocks them, the relay takes over.", 24, UI.DIM, 500, 90))
	_gap(v)
	var b := UI.btn("Cancel", back, UI.CORAL)
	v.add_child(b)
	_focus(b)

var _why := ""

func _trouble() -> void:
	_shade()
	var v := _column(720)
	_title(v, "THAT DIDN'T WORK")
	_text(v, _why, UI.CREAM)
	_gap(v)
	var b := UI.btn("Find out why", show_page.bind("report"), UI.MINT)
	v.add_child(b)
	v.add_child(UI.btn("Back", back, UI.CORAL))
	_focus(b)

func _text(v: VBoxContainer, s: String, c: Color) -> Label:
	var l := UI.label(s, 28, c, 500, 90)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 700
	v.add_child(l)
	return l

## Tests the connection, and puts everything on the clipboard to paste into the chat.
func _report() -> void:
	_shade()
	var v := _column(720)
	_title(v, "CONNECTION REPORT")
	var said := _text(v, "Trying every step, up to ten seconds...", UI.CREAM)
	var how := _text(v, "", UI.LEMON)
	_gap(v)
	var root := _root
	var full := [""]
	var copy := UI.btn("Copy it again", func() -> void:
		DisplayServer.clipboard_set(full[0])
		note("Copied. Paste it in the group chat."), UI.MINT)
	var file := UI.btn("Show it as a file", func() -> void: OS.shell_show_in_file_manager(ProjectSettings.globalize_path(REPORT)), UI.LEMON)
	for b: Button in [copy, file]:
		b.disabled = true
		v.add_child(b)
	var out := UI.btn("Back", back, UI.CORAL)
	v.add_child(out)
	_focus(out)
	var check := NetCheck.new()
	root.add_child(check)
	var got: Array = await check.run()
	full[0] = got[1]
	var f := FileAccess.open(REPORT, FileAccess.WRITE)
	if f:
		f.store_string(got[1])
		f.close()
	DisplayServer.clipboard_set(got[1])
	said.text = got[0]
	how.text = "The report is copied. Paste it in the group chat with Ctrl + V. There is no name, address or password in it."
	copy.disabled = false
	file.disabled = f == null
	_focus(copy)

# ------------------------------------------------------------------ lobby

var _pick := -1                   # host: the player who goes to the next place clicked

## Host: the first click picks a player, the second says where they go.
func _place(slot: int, id: int) -> void:
	if _pick < 0:
		if id >= 0:
			_pick = id
		else:
			Net.take_seat(slot)
	elif slot >= 0:
		var p := _pick
		_pick = -1
		if p != id:
			Net.move(p, slot)
	else:
		var from: int = Net.seats.find(_pick)
		_pick = -1 if from >= 0 or _pick == id else id
		if from >= 0:
			Net.move(id, from)
	_on_net()

func _lobby() -> void:
	if not Net.players.has(_pick):
		_pick = -1
	_shade(1000)
	var host := Net.mode == "host"
	var v := _column(700, 90, 50)
	var top := UI.hbox(24)
	v.add_child(top)
	var cv := UI.vbox(0)
	top.add_child(cv)
	cv.add_child(UI.label("ROOM CODE", 24, UI.DIM, 600, 90))
	cv.add_child(UI.label(Net.code, 112, UI.LEMON, 800, 85))
	if not results.is_empty():
		var rv := UI.vbox(2)
		rv.size_flags_vertical = SIZE_SHRINK_CENTER
		rv.size_flags_horizontal = SIZE_EXPAND_FILL
		top.add_child(rv)
		for l: Label in [UI.label("LAST MATCH", 22, UI.DIM, 600, 90), UI.label(results.title, 30, UI.CREAM, 700, 80), UI.label(results.best, 22, UI.DIM, 500, 90)]:
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			rv.add_child(l)
	var copy := UI.btn("Copy code", func() -> void:
		DisplayServer.clipboard_set(Net.code)
		note("Copied. Send it to the group chat."), UI.LEMON, 24)
	var code_row := UI.hbox(12)
	v.add_child(code_row)
	code_row.add_child(copy)
	code_row.add_child(UI.btn("Somebody can't join", show_page.bind("report"), UI.LEMON, 24))
	var teams := UI.hbox(16)
	v.add_child(teams)
	for t in 2:
		var p := UI.panel(0.72, 16)
		p.size_flags_horizontal = SIZE_EXPAND_FILL
		teams.add_child(p)
		var tv := UI.vbox(8)
		p.add_child(tv)
		tv.add_child(UI.label(["CORAL SIDE", "MINT SIDE"][t], 24, UI.TEAM[t], 700, 85))
		for k in 2:
			var s := t * 2 + k
			if Net.cfg.duel and k == 1:
				continue
			var id: int = Net.seats[s]
			var txt := "Bot  (take seat)"
			if id >= 0 and Net.players.has(id):
				txt = _who(id)
			var b := UI.btn(txt, func() -> void: _place(s, id) if host else Net.take_seat(s), UI.TEAM[t], 26)
			if id >= 0 and id == _pick:
				b.add_theme_color_override("font_color", UI.LEMON)
			if id >= 0:
				_live.append(func() -> void: if Net.players.has(id): b.text = _who(id))
			b.disabled = id >= 0 and not host
			if b.disabled:
				b.add_theme_color_override("font_disabled_color", UI.LEMON if id == Net.my_id else UI.CREAM)
			b.focus_mode = FOCUS_NONE if b.disabled else FOCUS_ALL
			b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			tv.add_child(b)
	var bench := UI.hbox(12)
	v.add_child(bench)
	bench.add_child(UI.label("Bench", 26, UI.DIM))
	var names := func() -> String: return ",  ".join(Net.queue.filter(func(id: int) -> bool: return Net.players.has(id)).map(_who))
	var ql: String = names.call()
	var bl := UI.label(ql if ql else "empty", 26, UI.CREAM if ql else UI.DIM, 600)
	if ql:
		_live.append(func() -> void: bl.text = names.call())
	bl.size_flags_horizontal = SIZE_EXPAND_FILL
	bl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if host and ql:
		bl.free()
		_live.pop_back()
		var row := HFlowContainer.new()
		row.size_flags_horizontal = SIZE_EXPAND_FILL
		bench.add_child(row)
		for id: int in Net.queue:
			var b := UI.btn(Net.players[id].name, _place.bind(-1, id), UI.MINT, 24)
			if id == _pick:
				b.add_theme_color_override("font_color", UI.LEMON)
			row.add_child(b)
	else:
		bench.add_child(bl)
	if _pick >= 0 and Net.seats.has(_pick):
		var p := _pick
		bench.add_child(UI.btn("To the bench", func() -> void:
			_pick = -1
			Net.move(p, -1), UI.LEMON, 24))
	elif not Net.queue.has(Net.my_id):
		bench.add_child(UI.btn("Sit out", func() -> void: Net.take_seat(-1), UI.LEMON, 24))
	var help := "Everyone keeps their seat after a match. The host decides who plays."
	if host:
		help = "Now click where %s should go." % Net.players[_pick].name if _pick >= 0 else "Click a player, then the seat they should have. Nobody moves by themselves."
	v.add_child(UI.label(help, 22, UI.LEMON if _pick >= 0 else UI.DIM, 500, 90))
	if host:
		v.add_child(UI.pick("Format", FORMATS, _format(), func(i: int) -> void:
			Net.cfg.narrow = i == 2
			Net.set_cfg("duel", i > 0)))
		v.add_child(UI.pick("Games per set", ["2", "3", "4", "6"], [2, 3, 4, 6].find(Net.cfg.games), func(i: int) -> void: Net.set_cfg("games", [2, 3, 4, 6][i])))
		v.add_child(UI.pick("Sets to win", ["1", "2"], int(Net.cfg.sets) - 1, func(i: int) -> void: Net.set_cfg("sets", i + 1)))
		_bots(v)
		var st := UI.btn("Start match", func() -> void: Net.start_match(), UI.MINT, 40)
		v.add_child(st)
		_focus(st)
	else:
		v.add_child(UI.label("%s, %d game%s per set, %d set%s to win. The host starts the match." % [FORMATS[_format()], Net.cfg.games, "" if Net.cfg.games == 1 else "s", Net.cfg.sets, "" if Net.cfg.sets == 1 else "s"], 24, UI.CREAM, 500, 90))
		var cl := UI.label("", 24, UI.MINT if Net.conn_kind() == "direct" else UI.LEMON, 600, 90)
		var tick := func() -> void: cl.text = "Connection: %s, %d ms" % [{"direct": "direct", "relay": "relay"}.get(Net.conn_kind(), "..."), roundi(Net.lobby_ping)]
		tick.call()
		_live.append(tick)
		v.add_child(cl)
	var foot := UI.hbox(12)
	v.add_child(foot)
	var first := UI.btn("Settings", show_page.bind("settings"), UI.LEMON, 26)
	foot.add_child(first)
	if not host:
		_focus(first)
	foot.add_child(UI.btn("How to play", show_page.bind("how"), UI.LEMON, 26))
	foot.add_child(UI.btn("Leave", back, UI.CORAL, 26))
	for i in 2:                      # by itself the pad sometimes jumps past one of them
		var l: Control = foot.get_child(i)
		var r: Control = foot.get_child(i + 1)
		l.focus_neighbor_right = l.get_path_to(r)
		r.focus_neighbor_left = r.get_path_to(l)
	_picker()

func _who(id: int) -> String:
	var p: Dictionary = Net.players[id]
	var s := str(p.name)
	if id == 0:
		return s + "  (host)"
	if int(p.ping) > 0:
		s += "  %d ms" % int(p.ping)
	return s

# ------------------------------------------------------------------ pause, settings, how-to

var _asked := ""                  # who wanted which seat when the pause page was built

func _seat_btns(v: Control) -> void:
	_asked = str([Net.seats, Net.hands, Net.swaps])
	if Net.mode == "solo":
		return
	var mine := Net.seats.find(Net.my_id)
	if mine < 0:
		var up := Net.hands.has(Net.my_id)
		v.add_child(UI.btn("Take my hand down" if up else "Ask for a seat", func() -> void:
			Net.raise_hand(not up)
			back(), UI.MINT))
	elif Net.swaps.has(mine):
		v.add_child(UI.btn("Keep my seat", func() -> void:
			Net.give_seat(mine, -1)
			back(), UI.MINT))
	var bots: Array = Net.bot_slots().filter(func(s: int) -> bool: return not Net.swaps.has(s)) if Net.mode == "host" else []
	for id: int in Net.hands:
		if Net.swaps.values().has(id) or not Net.players.has(id):
			continue
		var who: String = Net.players[id].name
		if bots:
			v.add_child(UI.btn("%s in, a bot out" % who, func() -> void:
				Net.give_seat(bots[0], id)
				back(), UI.MINT))
		if mine >= 0 and not Net.swaps.has(mine):
			v.add_child(UI.btn("Give my seat to %s" % who, func() -> void:
				Net.give_seat(mine, id)
				back(), UI.MINT))

func _pause() -> void:
	_shade()
	var v := _column()
	_title(v, "TIME OUT")
	if Net.mode != "solo":
		v.add_child(UI.label("The match goes on without you.", 26, UI.DIM, 500, 90))
	_gap(v)
	var r := UI.btn("Back to it", back, UI.MINT)
	v.add_child(r)
	if Net.mode in ["solo", "host"]:
		_bots(v)
	_seat_btns(v)
	if teaching:
		v.add_child(UI.btn("Choose a lesson", show_page.bind("lessons"), UI.LEMON))
	v.add_child(UI.btn("Settings", show_page.bind("settings"), UI.LEMON))
	v.add_child(UI.btn("How to play", show_page.bind("how"), UI.LEMON))
	if Net.mode == "host":
		v.add_child(UI.btn("End match, back to lobby", func() -> void: Net.end_match(), UI.CORAL))
	v.add_child(UI.btn("Walk off", func() -> void:
		Net.leave()
		show_page("main"), UI.CORAL))
	_focus(r)

func _opt(k: String, v: Variant) -> void:
	(Opt as Script).set(k, v)
	Opt.save_all()
	options_changed.emit()

func _settings() -> void:
	_shade(1000)
	var v := _column(720, 90, 40)
	v.add_theme_constant_override("separation", 8)
	_title(v, "SETTINGS", 64)
	v.add_child(UI.pick("Graphics", Opt.QUALITY, Opt.quality, func(i: int) -> void: _opt("quality", i)))
	v.add_child(UI.pick("Window", ["Windowed", "Fullscreen"], int(Opt.fullscreen), func(i: int) -> void: _opt("fullscreen", i == 1)))
	v.add_child(UI.pick("V-sync", ["Off", "On"], int(Opt.vsync), func(i: int) -> void: _opt("vsync", i == 1)))
	v.add_child(UI.pick("Show FPS", ["Off", "On"], int(Opt.show_fps), func(i: int) -> void: _opt("show_fps", i == 1)))
	v.add_child(UI.pick("Show latency (online)", ["Off", "On"], int(Opt.show_ping), func(i: int) -> void: _opt("show_ping", i == 1)))
	v.add_child(UI.pick("Show controls in play", ["Off", "On"], int(Opt.show_keys), func(i: int) -> void: _opt("show_keys", i == 1)))
	v.add_child(UI.pick("Time of day", Opt.TIMES, Opt.time, func(i: int) -> void: _opt("time", i)))
	v.add_child(UI.pick("Court", Opt.COURTS, Opt.court, func(i: int) -> void: _opt("court", i)))
	v.add_child(UI.pick("Camera", MatchView.VIEWS.map(func(x: Array) -> String: return x[0]), Opt.view, func(i: int) -> void: _opt("view", i)))
	v.add_child(UI.pick("Camera looks up at lobs", ["Off", "On"], int(Opt.tilt), func(i: int) -> void: _opt("tilt", i == 1)))
	v.add_child(UI.pick("Faces", Opt.FACES, Opt.face, func(i: int) -> void: _opt("face", i)))
	v.add_child(UI.pick("When to let go", Opt.TIMINGS, Opt.timing, func(i: int) -> void: _opt("timing", i)))
	v.add_child(UI.slider("Screen shake", Opt.shake, func(x: float) -> void: _opt("shake", x)))
	v.add_child(UI.slider("Master volume", Opt.master, func(x: float) -> void: _opt("master", x)))
	v.add_child(UI.slider("Music", Opt.music, func(x: float) -> void: _opt("music", x)))
	v.add_child(UI.slider("Game effects", Opt.sfx, func(x: float) -> void: _opt("sfx", x)))
	v.add_child(UI.slider("Crowd", Opt.crowd, func(x: float) -> void: _opt("crowd", x)))
	_gap(v, 6)
	var foot := UI.hbox(16)
	v.add_child(foot)
	var b := UI.btn("Back", back, UI.CORAL)
	foot.add_child(b)
	foot.add_child(UI.btn("Change controls", show_page.bind("keys"), UI.LEMON))
	_focus(b)

# ------------------------------------------------------------------ controls

var _grab := []                  # waiting for the new button: [action, which of its two, gamepad]

func _keys() -> void:
	var p := UI.panel(0.93, 34)
	p.set_anchors_and_offsets_preset(PRESET_CENTER)
	p.grow_horizontal = GROW_DIRECTION_BOTH
	p.grow_vertical = GROW_DIRECTION_BOTH
	_root.add_child(p)
	var v := UI.vbox(14)
	p.add_child(v)
	_title(v, "CONTROLS", 50)
	var g := GridContainer.new()
	g.columns = 5
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 6)
	v.add_child(g)
	for s: String in ["", "Key or mouse", "Also", "Gamepad", "Also"]:
		g.add_child(UI.label(s, 22, UI.MINT, 700, 85))
	var first: Button
	for id: String in Binds.ACTIONS:
		g.add_child(UI.label(Binds.ACTIONS[id][0], 24, UI.DIM, 500, 90))
		for pad: bool in [false, true]:
			var codes := Binds.of(id, pad)
			for slot in 2:
				if codes.is_empty():          # moving is the stick's job
					g.add_child(UI.label("Left stick" if slot == 0 else "", 22, UI.DIM, 500, 90))
					continue
				var me := [id, slot, pad]
				var b := UI.btn(("press..." if _grab == me else Binds.name_of(codes[slot], pad)), _grab_for.bind(me), UI.LEMON, 24)
				b.name = "%s_%d_%s" % [id, slot, "pad" if pad else "key"]
				b.custom_minimum_size.x = 190
				g.add_child(b)
				if _grab == me or first == null:
					first = b
	v.add_child(UI.label("Press the new button. Esc leaves it as it was." if not _grab.is_empty() else "Click one, then press the new button. A button already in use changes places.", 22, UI.LEMON if not _grab.is_empty() else UI.DIM, 500, 90))
	var foot := UI.hbox(16)
	v.add_child(foot)
	foot.add_child(UI.btn("Back", back, UI.CORAL, 30))
	foot.add_child(UI.btn("Reset to default", func() -> void:
		Binds.reset()
		Opt.save_all()
		show_page("keys"), UI.LEMON, 30))
	_focus(first)

func _grab_for(what: Array) -> void:
	_grab = what
	show_page("keys")

## Takes the next press for the button being changed, before the menu or the game can act on it.
func _input(e: InputEvent) -> void:
	if page != "keys" or _grab.is_empty():
		return
	var key := Binds.code_of(e)
	var button := Binds.button_of(e)
	if key == 0 and button < 0:
		return
	get_viewport().set_input_as_handled()
	var pad: bool = _grab[2]
	if key != KEY_ESCAPE and button != JOY_BUTTON_START:
		var code := button if pad else key
		if code == (-1 if pad else 0):       # the other kind of device: that is a way out too
			pass
		elif code in (Binds.TAKEN_BUTTONS if pad else Binds.TAKEN_KEYS):
			note("That one is taken by the game. Pick another.")
			return
		else:
			Binds.put(_grab[0], _grab[1], pad, code)
			Opt.save_all()
			for id: String in Binds.ACTIONS:
				var has := Binds.of(id, pad)
				if not has.is_empty() and Binds.all(id, pad) == "-":
					note("%s has no button now." % Binds.ACTIONS[id][0])
	_grab = []
	show_page("keys")

## Every tutorial lesson, playable on its own and as often as you like.
func _lessons() -> void:
	var p := UI.panel(0.93, 34)
	p.set_anchors_and_offsets_preset(PRESET_CENTER)
	p.grow_horizontal = GROW_DIRECTION_BOTH
	p.grow_vertical = GROW_DIRECTION_BOTH
	_root.add_child(p)
	var v := UI.vbox(18)
	p.add_child(v)
	_title(v, "TUTORIAL", 58)
	var top := UI.hbox(16)
	v.add_child(top)
	var first: Button
	if lesson >= 0:
		first = UI.btn("Keep going: " + str(Tutor.LESSONS[lesson].t).capitalize().replace("X 4", "X4").replace("X 3", "X3"), show_page.bind(""), UI.MINT)
		top.add_child(first)
		if lesson + 1 < Tutor.LESSONS.size():
			top.add_child(UI.btn("Next: " + str(Tutor.LESSONS[lesson + 1].t).capitalize().replace("X 4", "X4").replace("X 3", "X3"), tutorial.emit.bind(lesson + 1), UI.MINT))
	else:
		first = UI.btn("Start from the beginning", tutorial.emit.bind(-1), UI.MINT)
		top.add_child(first)
		top.add_child(UI.btn("Start the tactics", tutorial.emit.bind(-2), UI.MINT))
	v.add_child(UI.label("Or pick one. It keeps going until you leave with %s:" % "Esc / Start", 24, UI.DIM, 500, 90))
	var t0 := Tutor.first_tac()
	for part: Array in [["HOW TO HIT", 0, t0], ["TACTICS: WHAT TO PLAY, AND WHEN", t0, Tutor.LESSONS.size()]]:
		v.add_child(UI.label(part[0], 24, UI.MINT, 700, 90))
		var g := GridContainer.new()
		g.columns = 4
		g.add_theme_constant_override("h_separation", 12)
		g.add_theme_constant_override("v_separation", 8)
		v.add_child(g)
		for i in range(part[1], part[2]):
			var b := UI.btn("%d   %s" % [i + 1 - part[1], str(Tutor.LESSONS[i].t).capitalize().replace("X 4", "X4").replace("X 3", "X3")], tutorial.emit.bind(i), UI.LEMON, 24)
			b.custom_minimum_size.x = 340
			g.add_child(b)
	var out := UI.btn("Back", back, UI.CORAL)
	out.size_flags_horizontal = SIZE_SHRINK_BEGIN
	v.add_child(out)
	_focus(first)

func _how() -> void:
	var p := UI.panel(0.93, 34)
	p.set_anchors_and_offsets_preset(PRESET_CENTER)
	p.grow_horizontal = GROW_DIRECTION_BOTH
	p.grow_vertical = GROW_DIRECTION_BOTH
	_root.add_child(p)
	var v := UI.vbox(18)
	v.custom_minimum_size = Vector2(980, 660)      # the same for every page, so nothing jumps
	p.add_child(v)
	_title(v, "HOW TO PLAY", 50)
	var tabs := UI.hbox(12)
	v.add_child(tabs)
	var on: Button
	for t: String in HOW:
		var tb := UI.btn(t, func() -> void:
			_tab = t
			show_page("how"), UI.MINT if t == _tab else UI.LEMON, 28)
		if t == _tab:
			tb.add_theme_color_override("font_color", UI.MINT)
			on = tb
		tabs.add_child(tb)
	var body := UI.vbox(12)
	body.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(body)
	if _tab == "Controls":
		_how_keys(body)
	for e: Array in HOW[_tab]:
		var row := UI.hbox(24)
		body.add_child(row)
		var n := UI.label(e[0], 26, UI.LEMON, 700, 85)
		n.custom_minimum_size.x = 170
		n.size_flags_vertical = SIZE_SHRINK_BEGIN
		row.add_child(n)
		var said: String = e[1]
		for id: String in ["top", "touch"]:
			said = said.replace("{%s}" % id, "%s or %s" % [Binds.text(id, false), Binds.text(id, true)])
		var t := UI.label(said, 25, UI.CREAM, 450, 95)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(t)
	var b := UI.btn("Got it", back, UI.MINT)
	b.size_flags_horizontal = SIZE_SHRINK_BEGIN
	v.add_child(b)
	_focus(on)

func _how_keys(v: VBoxContainer) -> void:
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 40)
	g.add_theme_constant_override("v_separation", 3)
	v.add_child(g)
	for s: String in ["", "Keyboard + mouse", "Gamepad"]:
		g.add_child(UI.label(s, 21, UI.MINT, 700, 85))
	var rows := [["Move", Binds.move_text(), "Left stick"], ["Aim", "Mouse on their court", "Right stick (or left)"]]
	for id: String in ["flat", "slice", "top", "lob", "touch", "dash", "cam"]:
		rows.append([Binds.ACTIONS[id][0], Binds.all(id, false), Binds.all(id, true)])
	for r: Array in rows + FIXED:
		g.add_child(UI.label(r[0], 21, UI.DIM, 500, 90))
		g.add_child(UI.label(r[1], 21, UI.CREAM, 600, 90))
		g.add_child(UI.label(r[2], 21, UI.CREAM, 600, 90))
	var c := UI.hbox(26)
	v.add_child(c)
	c.add_child(UI.label("Ball trail", 21, UI.LEMON, 700, 85))
	for x: Array in TRAILS:
		c.add_child(UI.label(x[2], 21, MatchView.TRAIL[x[1]], 700, 90))

# ------------------------------------------------------------------ results card, shown over the end of a match

func card(m: MatchSim, view: MatchView) -> void:
	page = "card"
	if _root:
		_root.queue_free()
	visible = true
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_root.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_root)
	var p := UI.panel(0.90, 30)
	p.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	p.grow_horizontal = GROW_DIRECTION_BOTH
	p.grow_vertical = GROW_DIRECTION_BEGIN
	p.offset_bottom = -70
	_root.add_child(p)
	var v := UI.vbox(14)
	p.add_child(v)
	var g := GridContainer.new()
	g.columns = 7
	g.add_theme_constant_override("h_separation", 34)
	g.add_theme_constant_override("v_separation", 10)
	v.add_child(g)
	for s: String in ["", "Winners", "Errors", "Perfect hits", "Shots", "Out of the cage", "Exit saves"]:
		g.add_child(UI.label(s, 21, UI.DIM, 600, 88))
	var best := -1
	var bs := -999
	for i in 4:
		var q := m.pl[i]
		if not q.on or view.who[i].is_empty():
			continue
		var score := q.winners * 3 - q.errors * 2 + q.perfects + q.saves * 4 + q.outs * 2
		if score > bs:
			bs = score
			best = i
		g.add_child(UI.label(view.who[i].name, 27, UI.TEAM[MatchSim.team(i)], 700, 85))
		for n: int in [q.winners, q.errors, q.perfects, q.hits, q.outs, q.saves]:
			var c := UI.label(str(n), 27, UI.CREAM, 700, 85)
			c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			g.add_child(c)
	var bt := "Juiciest player: %s" % str(view.who[best].name) if best >= 0 else ""
	v.add_child(UI.label(bt, 28, UI.LEMON, 700, 85))
	results = {"title": view.team_name(m.winner) + " won", "best": bt}
	if Net.mode == "solo":
		var h := UI.hbox(12)
		v.add_child(h)
		var a := UI.btn("Again", func() -> void: Net.start_match(), UI.MINT, 30)
		h.add_child(a)
		h.add_child(UI.btn("Enough", func() -> void:
			Net.leave()
			show_page("main"), UI.CORAL, 30))
		_focus(a)
	elif Net.mode == "host":
		var a := UI.btn("Back to the lobby", func() -> void: Net.end_match(), UI.MINT, 30)
		a.size_flags_horizontal = SIZE_SHRINK_BEGIN
		v.add_child(a)
		_focus(a)
