extends RefCounted
## The menus as a player meets them, without a renderer.
var h
var app: Node

func _boot() -> void:
	Opt.path = "user://test_settings.cfg"
	await h.process_frame
	app = load("res://src/main.tscn").instantiate()
	h.root.add_child(app)
	await _frames(3)

func _frames(n: int) -> void:
	for i in n:
		await h.process_frame

func _bye() -> void:
	Net.leave()
	app.queue_free()
	await _frames(2)

func _all_reachable(page: String) -> void:
	await _frames(3)
	var seen: Array = [h.root.gui_get_focus_owner()]
	h.ok(seen[0] != null, page + ": something has the focus")
	var i := 0
	while i < seen.size() and seen[i]:
		for side in 4:
			var c: Control = seen[i].find_valid_focus_neighbor(side)
			if c and not seen.has(c):
				seen.append(c)
		i += 1
	for c: Control in app.menu._root.find_children("*", "Control", true, false):
		if c.is_visible_in_tree() and c.focus_mode == Control.FOCUS_ALL and not (c is BaseButton and c.disabled):
			h.ok(seen.has(c), "%s: a gamepad cannot reach '%s' %s" % [page, c.get("text"), c.tooltip_text])

func test_gamepad_reaches_everything() -> void:
	await _boot()
	for p in ["main", "settings", "how", "join", "wait"]:
		app.menu.show_page(p)
		await _all_reachable(p)
	Net.solo(false)
	Net.start_match()
	app.menu.show_page("pause")
	await _all_reachable("pause")
	app.menu.card(Net.roll.sim, app.view)
	await _all_reachable("results")
	Net.leave()
	Net.mode = "host"
	Net.players = {0: {"name": "علي 🍉", "char": 0, "ping": 0, "kind": "host"}, 1: {"name": "WWWWWWWWWWWWWW", "char": 63, "ping": 22, "kind": "direct"}}
	Net.seats = [0, -1, 1, -1]
	app.menu.show_page("lobby")
	await _all_reachable("lobby")
	await _bye()

func test_alt_tab_lets_go_of_the_swing() -> void:
	await _boot()
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = true
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		h.ok(Inp.btn(app.view.controls.sample()) & Inp.FLAT, "held")
		h.root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		await _frames(1)
		h.ok(Inp.btn(app.view.controls.sample()) & Inp.FLAT == 0, "let go when the window loses focus")
	await _bye()

func test_code_box() -> void:
	await _boot()
	app.menu.show_page("join")
	await _frames(2)
	var e: LineEdit = app.menu._root.find_children("*", "LineEdit", true, false)[0]
	for c: Array in [[" xkwq\n", "XKWQ"], ["ab c", "ABC"], ["é1-Zq", "ZQ"], ["ABCDEFG", "ABCD"]]:
		e.text = ""
		e.insert_text_at_caret(c[0])
		e.text_changed.emit(e.text)
		h.ok(e.text == c[1], "'%s' becomes '%s'" % [c[0], e.text])
	await _bye()

func test_damaged_settings() -> void:
	Opt.path = "user://test_settings.cfg"
	var was := {}
	for k: String in Opt.KEYS:
		was[k] = (Opt as Script).get(k)
	for s: String in ["\u0001{{[[", "[o]\nname=\"Bob\"\nqual", "[o]\nname=5\nchar=\"x\"\nquality=[1]\nmaster=\"loud\"\n", "[o]\nchar=-7\nquality=99\nmaster=1e9\nmusic=-3.0\nsfx=nan\nshake=inf\ntime=-1\nface=8\ncourt=77\n"]:
		var f := FileAccess.open(Opt.path, FileAccess.WRITE)
		f.store_string(s)
		f.close()
		Opt.load_all()
		h.ok([Opt.master, Opt.music, Opt.sfx, Opt.crowd, Opt.shake].all(func(x: float) -> bool: return x >= 0.0 and x <= 1.0) and Opt.quality in range(3) and Opt.face in range(3) and Opt.court in range(Opt.COURTS.size()),
			"nothing out of range from %s: %s" % [s.c_escape(), [Opt.master, Opt.music, Opt.sfx, Opt.shake, Opt.quality, Opt.face, Opt.court]])
	for k: String in Opt.KEYS:
		(Opt as Script).set(k, was[k])
	DirAccess.remove_absolute(Opt.path)
