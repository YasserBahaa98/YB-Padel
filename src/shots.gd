extends Node3D
## Screenshots and animation strips.  Run with --fixed-fps 60 so every frame is one tick.
##   -- shot <name> ...      names: every function below without a leading underscore

const S := preload("res://tests/t_shots.gd")
var app: Node3D

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute("res://shots")
	get_window().size = Vector2i(1920, 1080)
	Opt.path = "user://settings_test.cfg"
	TimingLog.path = "user://timing_test.csv"
	NetLog.path = "user://connection_test.log"
	for n in a.slice(1):
		for c in get_children():
			c.free()
		seed(1)
		await call(n)
	get_tree().quit()

func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/%s.png" % n)
	print("SHOT ", n)

func studio() -> Node3D:
	var r := Node3D.new()
	add_child(r)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.32, 0.38, 0.50)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.62, 0.68, 0.85)
	e.ambient_light_energy = 0.75
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.ssao_enabled = true
	we.environment = e
	r.add_child(we)
	var l := DirectionalLight3D.new()
	l.rotation_degrees = Vector3(-42, 35, 0)
	l.light_energy = 1.7
	l.light_color = Color(1, 0.93, 0.82)
	l.shadow_enabled = true
	r.add_child(l)
	var f := MeshInstance3D.new()
	f.mesh = PlaneMesh.new()
	f.mesh.size = Vector2(30, 30)
	f.material_override = Looks.solid(Color(0.16, 0.36, 0.62), 0.9)
	r.add_child(f)
	return r

func cam(p: Vector3, t: Vector3, fov := 35.0) -> Camera3D:
	var c := Camera3D.new()
	add_child(c)
	c.fov = fov
	c.look_at_from_position(p, t)
	c.make_current()
	return c

func lineup() -> void:
	studio()
	cam(Vector3(0, 1.35, 7.6), Vector3(0, 0.95, 0), 38)
	var fs := []
	var all := Looks.CHARS.size()
	for i in all:
		fs.append(Fruit.make(i))
		add_child(fs[i])
	for k in 50:
		for i in all:
			var d := Fruit.still(Vector3((i - (all - 1) * 0.5) * 9.4 / all, 0, 0), 0.0)
			d.look = Vector3(0, 1.35, 7.6)
			fs[i].drive(d, 1.0 / 60)
		await get_tree().process_frame
	await snap("lineup")
	cam(Vector3(-2.4, 1.35, 3.4), Vector3(-2.4, 1.05, 0), 48)
	await get_tree().process_frame
	await snap("lineup_a")
	cam(Vector3(2.4, 1.35, 3.4), Vector3(2.4, 1.05, 0), 48)
	await get_tree().process_frame
	await snap("lineup_b")

func arena() -> void:
	var a := Arena.new()
	add_child(a)
	a.set_quality(2)
	a.hide_back(1)
	var fs := []
	var spots := [Vector3(2.2, 0, 8), Vector3(-2.2, 0, 3), Vector3(-2.5, 0, -7.5), Vector3(2.4, 0, -3)]
	for i in 4:
		fs.append(Fruit.make(i))
		add_child(fs[i])
	for v: Array in [["arena_play", Vector3(0, 5.6, 15.2), Vector3(0, 0.6, -1.5), 46.0], ["arena_side", Vector3(-11.5, 3.2, 9.0), Vector3(1, 1.0, -2), 50.0], ["arena_low", Vector3(1.2, 1.5, 11.6), Vector3(-0.5, 1.5, -6), 60.0]]:
		cam(v[1], v[2], v[3])
		for k in 60:
			for i in 4:
				var d := Fruit.still(spots[i], PI if i < 2 else 0.0)
				d.look = Vector3(0, 1.5, 0)
				fs[i].drive(d, 1.0 / 60)
			await get_tree().process_frame
		await snap(v[0])
	a.set_time("night")
	cam(Vector3(0, 5.6, 15.2), Vector3(0, 0.6, -1.5), 46)
	for k in 60:
		await get_tree().process_frame
	await snap("arena_night")

# ------------------------------------------------------------------ the running game

func _game(q := 2) -> void:
	if app:                          # already built: just reset it
		Net.leave()
		app._ended_quiet()
		app.view.auto_cam = true
		app.menu.show_page("")
		return
	app = get_parent()
	Opt.quality = q
	Opt.graphics(get_window(), q)
	Sfx.volumes(0, 0, 0, 0)
	Opt.name = "Yasser"
	Opt.char = 0
	app.build()
	Net.set_me("Yasser", 0)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

## Scripted scenario from the shot tests, seen through the real match view.
func _scene(o: Dictionary, bots := false) -> MatchSim:
	_game()
	Net.solo(false)
	Net.start_match()
	var m := Net.roll.sim
	S.setup(m, o)
	m.replays = true
	m.pl[1].on = true
	m.pl[1].p = o.get("mate", Vector3(-2.6, 0, 3.0))
	if not bots:
		Net.roll._bots = [false, false, false, false]
	var st := {"hit": false}
	app.view._cam_p = Vector3(0, 5.6, 15.2)
	Net.local_input = func() -> int:
		if m.last_slot == 0 and m.ph != MatchSim.Ph.RALLY or (m.last_slot == 0 and m.last_team == 0):
			st.hit = true
		return S.press(m, o, st.hit)
	return m

func _till(c: Callable, most := 1200) -> void:
	for i in most:
		if c.call():
			return
		await get_tree().process_frame
	print("TIMEOUT waiting in shot")

## Consecutive ticks from a close camera on one sheet, for judging motion.
func _strip(n: String, place: Callable, count := 18, every := 2, cols := 6) -> void:
	var w := 640 * 6 / cols
	var hh := 480 * 6 / cols
	var sheet := Image.create(w * cols / 2, hh * ceili(float(count) / cols) / 2, false, Image.FORMAT_RGB8)
	var c := Camera3D.new()
	add_child(c)
	c.fov = 34
	c.make_current()
	for i in count:
		place.call(c)
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		var ch := im.get_height()
		im = im.get_region(Rect2i((im.get_width() - ch * 4 / 3) / 2, 0, ch * 4 / 3, ch))
		im.resize(w / 2, hh / 2, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(im, Rect2i(0, 0, w / 2, hh / 2), Vector2i((i % cols) * w / 2, (i / cols) * hh / 2))
		await _frames(every)
	sheet.save_png("res://shots/%s.png" % n)
	c.queue_free()
	print("STRIP ", n)

func menu() -> void:
	_game()
	app.menu.show_page("main")
	await _frames(200)
	await snap("menu")
	app.menu.show_page("settings")
	await _frames(40)
	await snap("menu_settings")
	app.menu.show_page("how")
	await _frames(40)
	await snap("menu_how")
	app.menu.show_page("join")
	await _frames(40)
	await snap("menu_join")

## The 6 m singles court: ready to serve, in a rally, from every camera.
func single() -> void:
	for i in MatchView.VIEWS.size():
		for c in get_children():
			c.free()
		_game()
		Opt.view = i
		Net.solo(true, true)
		Net.local_input = func() -> int: return Bot.think(Net.roll.sim, 0) if Net.roll else Inp.none()
		Net.start_match()
		await _frames(100)
		if i == 0:
			await snap("single_serve")
		await _till(func() -> bool: return Net.roll.sim.rally >= 3)
		await _frames(20)
		await snap("single_view%d" % i)
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(9.5, 8.5, 13.5)
	cam.look_at(Vector3(0, 0.5, 0))
	cam.make_current()
	app.arena.hide_back(0)
	await _frames(20)
	await snap("single_above")
	Net.leave()

func lobby() -> void:
	_game()
	Net.mode = "client"
	Net.my_id = 0
	Net.code = "KIWI"
	Net.players = {0: {"name": "Yasser", "char": 0, "ping": 0, "kind": "host"}, 1: {"name": "Omar", "char": 1, "ping": 22, "kind": "direct"}, 2: {"name": "Karim", "char": 4, "ping": 74, "kind": "direct"},
		3: {"name": "Hana", "char": 7, "ping": 81, "kind": "relay"}, 4: {"name": "Tarek", "char": 5, "ping": 25, "kind": "direct"}, 5: {"name": "Lina", "char": 6, "ping": 31, "kind": "direct"}}
	Net.seats = [0, 1, 2, 3]
	Net.queue = [4, 5]
	Net.mode = "host"
	Net.set_process(false)
	app.menu.show_page("lobby")
	await _frames(90)
	await snap("lobby")
	Net.set_process(true)

func rally() -> void:
	_game()
	Net.local_input = func() -> int: return Bot.think(Net.roll.sim, 0) if Net.roll else Inp.none()
	Net.solo(false)
	Net.start_match()
	await _till(func() -> bool: return Net.roll.sim.ph == MatchSim.Ph.SERVE and Net.roll.sim.pt > 30)
	await snap("serve")
	await _till(func() -> bool: return Net.roll.sim.rally >= 5 and Net.roll.sim.last_team == 1 and Net.roll.sim.pt == 24, 4000)
	await snap("rally")
	await _till(func() -> bool: return Net.roll.sim.pl[0].st == Pl.CHARGE and Net.roll.sim.pl[0].t > 10, 4000)
	await snap("rally_charge")
	await _till(func() -> bool: return Net.roll.sim.ph == MatchSim.Ph.POINT and Net.roll.sim.pt == 30, 6000)
	await snap("rally_point")

const X4 := {"btn": Inp.TOP, "to": Vector3(0.35, 0, 3.6), "at": Vector3(0, 0, 2.3), "pace": 6.0, "clr": 3.0, "aim": Vector2(0, 0.16), "opp": Vector3(-2.2, 0, -6.5), "opp2": Vector3(2.4, 0, -6)}
const SAVE := {"wait": "exit", "btn": Inp.TOP, "from": Vector3(-1, 2.8, -2.6), "fk": T.K.KICK, "to": Vector3(1.8, 0, 5.0), "pace": 18.0, "clr": 0.1, "top": 10.0, "kick": 0.4,
	"at": Vector3(3.2, 0, 5.5), "run": [Vector3(4.4, 0, 1.4), Vector3(5.6, 0, 1.4), Vector3(7.6, 0, 5.0)], "hold": 30, "aim": Vector2(0, 0.6), "opp": Vector3(-2.0, 0, -3), "opp2": Vector3(2.4, 0, -3)}

func smash() -> void:
	var m := _scene(X4.duplicate(true))
	await _till(func() -> bool: return m.pl[0].st == Pl.CHARGE and m.pl[0].charge > 0.8)
	_want(app.view.power > 0.5, "a kick smash at the net shows its power")
	await snap("smash_charge")
	await _till(func() -> bool: return m.last_slot == 0 and m.pt == 2)
	await snap("smash_hit")
	await _till(func() -> bool: return m.exited == 2)
	await snap("smash_exit")
	await _till(func() -> bool: return app.view.in_replay)
	await _till(func() -> bool: return app.view._rp > app.view._rp_hit - 1.0)
	await snap("smash_replay")
	await _till(func() -> bool: return app.view._rp > app.view._rp_hit + 14.0)
	await snap("smash_replay2")

func save() -> void:
	var m := _scene(SAVE.duplicate(true))
	await _till(func() -> bool: return m.bounces == 1 and m.pt > 1)
	await _frames(4)
	_want(m.exited == 0, "the way out is shown before it leaves")
	await snap("save_early")
	await _till(func() -> bool: return m.exited == 1)
	await _frames(12)
	await snap("save_run")
	await _till(func() -> bool: return m.last_slot == 0 and m.pt == 3)
	await snap("save_hit")
	await _till(func() -> bool: return app.view.in_replay)
	await _till(func() -> bool: return app.view._rp > app.view._rp_hit - 1.0)
	await snap("save_replay")

func results() -> void:
	_game()
	Net.solo(false)
	Net.start_match()
	var m := Net.roll.sim
	for i in 4:
		m.pl[i].winners = 4 + i; m.pl[i].errors = 3; m.pl[i].hits = 40 + i * 7; m.pl[i].perfects = 9 - i; m.pl[i].saves = i % 2; m.pl[i].outs = i
	m.games = [2, 1]
	m._game(0)
	await _frames(170)
	await snap("results")
	app.menu.show_page("pause")
	await _frames(40)
	await snap("pause")

func strips() -> void:
	for e: Array in [["fh", {"btn": Inp.TOP, "to": Vector3(0.7, 0, 5.2), "at": Vector3(0, 0, 8.6), "pace": 12.0, "hold": 30}], ["bh", {"btn": Inp.SLICE, "to": Vector3(-1.0, 0, 5.2), "at": Vector3(0, 0, 8.6), "pace": 12.0, "hold": 30}],
			["smash", X4], ["lob", {"btn": Inp.LOB, "to": Vector3(0.7, 0, 5.2), "at": Vector3(0, 0, 8.6), "pace": 12.0, "hold": 24}], ["volley", {"btn": Inp.FLAT, "to": Vector3(0.7, 0, 6), "at": Vector3(0, 0, 2.6), "hold": 14, "pace": 15.0}]]:
		await _one(e[0], e[1])

func _one(n: String, o: Dictionary, lead := 22, count := 24) -> void:
	var m := _scene(o.duplicate(true))
	app.view.auto_cam = false
	app.arena.hide_back(1)
	await _till(func() -> bool: return m.pl[0].st == Pl.CHARGE)
	await _till(func() -> bool:
		var k: int = m.best_contact(0, 90)
		return k >= 0 and k < lead or m.pl[0].st == Pl.SWING)
	app.hud.process_mode = Node.PROCESS_MODE_DISABLED
	app.hud.hide()
	Opt.timing = 1
	for l: Label3D in app.view.tags:
		l.pixel_size = 0.0
	await _strip("strip_" + n, func(c: Camera3D) -> void:
		var p := m.pl[0].p
		c.look_at_from_position(p + Vector3(3.4, 1.5, -3.0), p + Vector3(0, 1.2, 0)), count, 2)

## Free-running body tests: sprint, brake, shuffle, hop, lunge, flinch.
func moves() -> void:
	studio()
	var f := Fruit.make(4)
	add_child(f)
	var d := Fruit.still(Vector3(-3.0, 0, 0), 0.0)
	d.live = true
	var plan := [[30, Vector3(6.5, 0, 0)], [16, Vector3.ZERO], [26, Vector3(-1.6, 0, 0)], [22, Vector3(0, 0, 5.4)], [26, Vector3(0, 0, -5.0)], [24, Vector3.ZERO]]
	var step := [0, 0]
	await _strip("strip_moves", func(c: Camera3D) -> void:
		for r in 3:
			var pl: Array = plan[mini(step[0], plan.size() - 1)]
			d.vel = Vector3(d.vel).move_toward(pl[1], 38.0 / 60.0)
			d.pos += d.vel / 60.0
			d.look = Vector3(0, 1.2, 8)
			step[1] += 1
			if step[1] >= pl[0]:
				step[1] = 0; step[0] += 1
			if step[0] == 5 and step[1] == 6: f.hop()
			f.drive(d, 1.0 / 60)
		c.look_at_from_position(d.pos + Vector3(1.6, 1.4, 5.4), d.pos + Vector3(0, 1.0, 0)), 48, 1, 8)

## Every face, every expression, up close: one row per expression, one column per fruit.
func faces(tag := "") -> void:
	studio()
	var fs := []
	for i in 8:
		fs.append(Fruit.make(i))
		add_child(fs[i])
	var c := cam(Vector3(0, 1.45, 5), Vector3(0, 1.3, 0), 20)
	var sheet := Image.create(1920, 1440, false, Image.FORMAT_RGB8)
	var big := [Image.create(1920, 960, false, Image.FORMAT_RGB8), Image.create(1920, 960, false, Image.FORMAT_RGB8)]
	var poses := [{"live": true}, {"st": Pl.CHARGE, "charge": 1.0}, {"st": Pl.SWING, "hit_in": 4.0, "charge": 1.0, "contact": Vector3(-0.7, 0.9, 0.4)}, {"mood": 1, "style": 3}, {"mood": -1, "style": 3}, {"emote": 4, "emote_t": 70.0}]
	for r in poses.size():
		for k in 40:
			for i in 8:
				var d := Fruit.still(Vector3(i * 6.0, 0, 0), 0.0)
				d.look = Vector3(i * 6.0, 1.45, 5)
				d.contact = d.pos + Vector3(-0.7, 0.9, 0.4)
				for key: String in poses[r]:
					if key != "contact": d[key] = poses[r][key]
				fs[i].drive(d, 1.0 / 60)
			await get_tree().process_frame
		for i in 8:
			c.look_at_from_position(Vector3(i * 6.0, 1.45, 5), Vector3(i * 6.0, 1.30, 0))
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			if r in [0, 3]:
				var b := im.get_region(Rect2i(660, 200, 600, 600))
				b.resize(480, 480, Image.INTERPOLATE_LANCZOS)
				big[r / 3].blit_rect(b, Rect2i(0, 0, 480, 480), Vector2i(i % 4 * 480, i / 4 * 480))
			im = im.get_region(Rect2i(420, 0, 1080, 1080))
			im.resize(240, 240, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(im, Rect2i(0, 0, 240, 240), Vector2i(i * 240, r * 240))
	big[0].save_png("res://shots/faces_rest%s.png" % tag)
	big[1].save_png("res://shots/faces_smile%s.png" % tag)
	sheet.save_png("res://shots/faces%s.png" % tag)
	print("SHOT faces")

## The app icon from its drawing, tools/icon.svg. Writes assets/icon.png.
func icon() -> void:
	var im := Image.new()
	im.load_svg_from_string(FileAccess.get_file_as_string("res://tools/icon.svg"))
	im.save_png("res://assets/icon.png")

func moods() -> void:
	studio()
	var fs := []
	for i in 8:
		var f := Fruit.make(i)
		add_child(f)
		fs.append(f)
	cam(Vector3(0, 1.5, 8.6), Vector3(0, 1.0, 0), 42)
	for e in 2:
		for k in 260:
			for i in 8:
				var d := Fruit.still(Vector3((i - 3.5) * 1.35, 0, 0), 0.0)
				if e == 0:
					d.mood = 1 if i < 4 else -1
					d.style = i
				else:
					d.emote = maxi(1, i)
					d.emote_t = 130.0 - float(k % 130)
				fs[i].drive(d, 1.0 / 60)
			await get_tree().process_frame
			if k in [50, 62, 180, 215]:
				await snap("moods%d_%d" % [e, k])

# ------------------------------------------------------------------ playing it like a person: only input events from here on

func _button(text: String) -> BaseButton:
	for b: BaseButton in app.menu.find_children("*", "BaseButton", true, false):
		if b is Button and b.is_visible_in_tree() and ((b as Button).text.begins_with(text) or b.tooltip_text == text):
			return b
	return null

func _click(text: String) -> void:
	var b := _button(text)
	if b == null:
		print("WALK FAIL no button '%s' on page '%s'" % [text, app.menu.page])
		return
	var at := b.get_global_transform_with_canvas() * (b.size * 0.5)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		get_viewport().push_input(e, true)
		await _frames(3)
	await _frames(12)

func _press(k: Key, down := true) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = down
	Input.parse_input_event(e)

func _pad(b: JoyButton, down := true) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = down
	e.pressure = 1.0
	Input.parse_input_event(e)

func _stick(ax: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = ax
	e.axis_value = v
	Input.parse_input_event(e)

func _want(ok: bool, what: String) -> void:
	print("WALK ", "ok   " if ok else "FAIL ", what)

## A bot decides, but only keys / buttons are pressed; the game reads them through Controls like anyone's.
func _hands(pad: bool, secs: float) -> Dictionary:
	var keys := {Inp.FLAT: KEY_NONE, Inp.TOP: KEY_E, Inp.SLICE: KEY_NONE, Inp.LOB: KEY_SPACE, Inp.TOUCH: KEY_CTRL, Inp.DASH: KEY_SHIFT}
	var pads := {Inp.FLAT: JOY_BUTTON_X, Inp.TOP: JOY_BUTTON_A, Inp.SLICE: JOY_BUTTON_B, Inp.LOB: JOY_BUTTON_Y, Inp.TOUCH: JOY_BUTTON_LEFT_SHOULDER, Inp.DASH: JOY_BUTTON_RIGHT_SHOULDER}
	var was := 0
	var off := 0.0
	var n := 0
	var r := Net.roll
	var h0: int = r.sim.pl[0].hits
	for i in int(secs * 60.0):
		if Net.roll == null or app.menu.page != "":
			break
		var w := Bot.think(r.sim, 0, 1.0)
		var mv := Inp.move(w)
		var b := Inp.btn(w)
		for f: int in keys:
			if (b & f) != (was & f):
				if pad: _pad(pads[f], b & f != 0)
				elif keys[f] != KEY_NONE: _press(keys[f], b & f != 0)
				else:
					var e := InputEventMouseButton.new()
					e.button_index = MOUSE_BUTTON_LEFT if f == Inp.FLAT else MOUSE_BUTTON_RIGHT
					e.pressed = b & f != 0
					Input.parse_input_event(e)
		was = b
		if pad:
			_stick(JOY_AXIS_LEFT_X, mv.x)
			_stick(JOY_AXIS_LEFT_Y, mv.y)
		else:
			_press(KEY_D, mv.x > 0.35); _press(KEY_A, mv.x < -0.35); _press(KEY_S, mv.y > 0.35); _press(KEY_W, mv.y < -0.35)
		await get_tree().process_frame
		var got := Inp.move(app.view.controls.sample())
		if mv.length() > 0.5:
			off += got.distance_to(mv)
			n += 1
	for k: Key in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_E, KEY_SPACE, KEY_CTRL, KEY_SHIFT]:
		_press(k, false)
	for b: JoyButton in pads.values():
		_pad(b, false)
	_stick(JOY_AXIS_LEFT_X, 0); _stick(JOY_AXIS_LEFT_Y, 0)
	return {"hits": r.sim.pl[0].hits - h0, "off": off / maxi(n, 1)}

func walk() -> void:
	_game()
	app.hud.process_mode = Node.PROCESS_MODE_INHERIT
	Net.local_input = app.view.controls.sample
	app.menu.show_page("main")
	await _frames(40)
	for p: Array in [["Settings", "settings", "Back"], ["How to play", "how", "Got it"], ["Join with", "join", "Back"]]:
		await _click(p[0])
		_want(app.menu.page == p[1], "%s opens" % p[0])
		await _click(p[2])
		_want(app.menu.page == "main", "%s closes" % p[0])
	await _click("Settings")
	_want(app.menu._root.get_child(1).size.y + app.menu._root.get_child(1).position.y < 1060.0, "the settings page fits on the screen")
	var seen := []
	for i in 3:
		for b: Button in app.menu.find_children("*", "Button", true, false):
			if b.tooltip_text == "Faces: next":
				var at := b.get_global_transform_with_canvas() * (b.size * 0.5)
				for down in [true, false]:
					var e := InputEventMouseButton.new()
					e.button_index = MOUSE_BUTTON_LEFT
					e.pressed = down
					e.position = at
					get_viewport().push_input(e, true)
					await _frames(3)
				break
		await _frames(10)
		seen.append([Opt.face, app._stage[0]._face_opt])
		if i == 0:
			await snap("walk_settings")
	_want(seen == [[1, 1], [2, 2], [0, 0]], "the Faces setting cycles and the fruit follows: %s" % str(seen))
	await _click("Back")
	var c := Opt.char
	await _click("Next fruit")
	_want(Opt.char == posmod(c + 1, 8), "next fruit")
	await _click("<")
	await _click("Warm up, doubles")
	_want(Net.roll != null and app.menu.page == "", "a doubles match starts")
	var r := await _hands(false, 60.0)
	_want(r.hits >= 5 and r.off < 0.45, "keyboard and mouse: %d shots in a minute, stick error %.2f" % [r.hits, r.off])
	_press(KEY_1); await _frames(4); _press(KEY_1, false)
	_want(Net.roll.sim.pl[0].emote == 1, "emote key")
	await _frames(150)
	r = await _hands(true, 60.0)
	_want(r.hits >= 5 and r.off < 0.2, "gamepad: %d shots in a minute, stick error %.2f" % [r.hits, r.off])
	await snap("walk_pad")
	_press(KEY_ESCAPE); await _frames(2); _press(KEY_ESCAPE, false); await _frames(20)
	_want(app.menu.page == "pause", "escape pauses")
	var tick: int = Net.roll.sim.tick
	await _frames(30)
	_want(Net.roll.sim.tick == tick, "solo match stands still while paused")
	await _click("Settings")
	await _click("Back")
	_want(app.menu.page == "pause", "settings returns to the pause menu")
	_pad(JOY_BUTTON_B); await _frames(2); _pad(JOY_BUTTON_B, false); await _frames(20)
	_want(app.menu.page == "", "gamepad B goes back to the match")
	_pad(JOY_BUTTON_START); await _frames(2); _pad(JOY_BUTTON_START, false); await _frames(20)
	_want(app.menu.page == "pause", "gamepad Start pauses")
	await _click("Walk off")
	_want(app.menu.page == "main" and Net.roll == null, "walk off returns to the title")
	# menus with the pad only
	_pad(JOY_BUTTON_DPAD_DOWN); await _frames(3); _pad(JOY_BUTTON_DPAD_DOWN, false); await _frames(6)
	var foc := get_viewport().gui_get_focus_owner()
	_want(foc is Button and (foc as Button).text.begins_with("Join"), "d-pad moves the menu cursor: %s" % (foc.get("text") if foc else "nothing"))
	await _click("Warm up, singles")
	_want(Net.roll != null and not Net.roll.sim.pl[1].on, "a singles match starts")
	await _frames(200)
	await snap("walk_duel")
	Net.leave()
	app.menu.show_page("main")
	await _frames(30)
	await _click("Open the club")
	await _page("lobby", 10.0)
	_want(app.menu.page == "lobby" and Net.code.length() == 4, "a real room opens")
	await _secs(0.5)
	await snap("walk_lobby")
	app.menu._name_edit.grab_focus()
	await _frames(3)
	app.menu._name_edit.select_all()
	var typed := "Mango King"
	for ch in typed:
		_type(ch)
		await _secs(0.45)
	_want(app.menu._name_edit.has_focus() and app.menu._name_edit.text == typed, "a name typed slowly in the lobby survives: '%s'" % app.menu._name_edit.text)
	for b: Button in app.menu.find_children("*", "Button", true, false):
		if b.tooltip_text == "Format: next":
			b.grab_focus()
	await _secs(4.5)
	var fo := get_viewport().gui_get_focus_owner()
	_want(fo is Button and (fo as Button).tooltip_text == "Format: next", "the cursor stays put in the lobby")
	_want(Net.me.name == typed, "the room knows the new name")
	await _click("Sit out")
	_want(Net.queue.has(0), "sit out moves me to the bench")
	await _click("Bot  (take seat)")
	_want(Net.seats.has(0), "and back into a seat")
	await _click("Start match")
	_want(Net.roll != null and app.menu.page == "", "the host starts a match")
	await _frames(300)
	_press(KEY_ESCAPE); await _frames(2); _press(KEY_ESCAPE, false); await _frames(20)
	await _click("End match")
	await _secs(0.3)
	_want(app.menu.page == "lobby" and Net.roll == null, "end match returns to the lobby")
	await _click("Leave")
	_want(app.menu.page == "main" and Net.mode == "off", "leaving the lobby")

func _secs(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout

func _page(p: String, most: float) -> void:
	var t0 := Time.get_ticks_msec()
	while app.menu.page != p and Time.get_ticks_msec() - t0 < most * 1000.0:
		await get_tree().process_frame

func _type(ch: String) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = OS.find_keycode_from_string(ch.to_upper())
		e.unicode = ch.unicode_at(0)
		e.pressed = down
		Input.parse_input_event(e)

## Joins, through the menu, a room another process opened:  YB_CODE=<file> ... -- shot walk_join
func walk_join() -> void:
	_game()
	app.hud.process_mode = Node.PROCESS_MODE_INHERIT
	Net.local_input = app.view.controls.sample
	app.menu.show_page("main")
	await _secs(0.5)
	await _click("Join with")
	for ch in "ZZZZ":
		_type(ch)
		await _frames(3)
	_press(KEY_ENTER); await _frames(2); _press(KEY_ENTER, false)
	await _secs(0.3)
	print("WALK page after enter: ", app.menu.page, " / ", Net.status)
	await _page("main", 12.0)
	await _secs(0.4)
	_want(app.menu.page == "main" and "ZZZZ" in app.menu._note.text, "a wrong code says so: %s" % app.menu._note.text)
	await snap("walk_wrong_code")
	var f := OS.get_environment("YB_CODE")
	while not FileAccess.file_exists(f) or FileAccess.get_file_as_string(f).length() != 4:
		await _secs(0.2)
	await _click("Join with")
	var at := get_viewport().gui_get_focus_owner() as LineEdit
	_want(at != null, "the code box is ready to type in")
	if at:
		at.select_all()
	for ch in FileAccess.get_file_as_string(f):
		_type(ch)
		await _frames(3)
	await _click("Walk in")
	await snap("walk_wait")
	await _page("lobby", 20.0)
	_want(app.menu.page == "lobby", "typing the code gets into the lobby (%s)" % Net.conn_kind())
	await _secs(1.5)
	await snap("walk_joined")
	var t0 := Time.get_ticks_msec()
	while Net.roll == null and Time.get_ticks_msec() - t0 < 30000:
		await get_tree().process_frame
	_want(Net.roll != null and app.menu.page == "", "the host's start brings me on court")
	await _secs(6.0)
	await snap("walk_online")
	_press(KEY_ESCAPE); await _frames(2); _press(KEY_ESCAPE, false); await _frames(20)
	await snap("walk_online_pause")
	await _click("Walk off")
	_want(app.menu.page == "main" and Net.mode == "off", "walking off an online match")

## Every page at window shapes friends may have: one sheet per shape.
func sizes() -> void:
	var win := get_window()
	for s: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1024, 768), Vector2i(1900, 800)]:
		win.size = s
		var w := 960
		var h := w * s.y / s.x
		var sheet := Image.create(w * 2, h * 3, false, Image.FORMAT_RGB8)
		_game()
		var k := 0
		for p: String in ["main", "how", "settings", "lobby", "play", "pause"]:
			if p == "lobby":
				Net.players = {0: {"name": "Yasser", "char": 0, "ping": 0, "kind": "host"}, 1: {"name": "Omar the Great", "char": 1, "ping": 22, "kind": "direct"}, 2: {"name": "Karim", "char": 4, "ping": 74, "kind": "direct"},
					3: {"name": "WWWWWWWWWWWWWW", "char": 7, "ping": 181, "kind": "relay"}, 4: {"name": "WWWWWWWWWWWWWW", "char": 5, "ping": 25, "kind": "direct"}, 5: {"name": "WWWWWWWWWWWWWW", "char": 6, "ping": 31, "kind": "direct"}}
				Net.seats = [0, 1, 2, 3]
				Net.queue = [4, 5]
				Net.code = "WWMW"
				Net.mode = "host"
				Net.set_process(false)
				app.menu.results = {"title": "WWWWWWWWWWWWWW & WWWWWWWWWWWWWW won", "best": "Juiciest player: WWWWWWWWWWWWWW"}
			if p == "play":
				app.menu.results = {}
				Net.start_match()
				app.hud.process_mode = Node.PROCESS_MODE_INHERIT
				Net.set_process(true)
				await _frames(200)
			else:
				app.menu.show_page(p)
			await _frames(70)
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			img.resize(w, h, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(img, Rect2i(0, 0, w, h), Vector2i(k % 2 * w, k / 2 * h))
			k += 1
		sheet.save_png("res://shots/size_%dx%d.png" % [s.x, s.y])
		print("SHOT size ", s, " got ", win.size)

## The same moment on every preset, sunset and night.
func presets() -> void:
	_game()
	Net.local_input = func() -> int: return Bot.think(Net.roll.sim, 0) if Net.roll else Inp.none()
	Net.solo(false)
	Net.start_match()
	await _till(func() -> bool: return Net.roll.sim.rally >= 4 and Net.roll.sim.pt == 24, 4000)
	Net.roll.paused = true
	var sheet := Image.create(1920, 1620, false, Image.FORMAT_RGB8)
	for q in 3:
		Opt.graphics(get_window(), q)
		app.arena.set_quality(q)
		for t in 2:
			app.arena.set_time(["sunset", "night"][t])
			await _frames(30)
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			img.resize(960, 540, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(img, Rect2i(0, 0, 960, 540), Vector2i(t * 960, q * 540))
	sheet.save_png("res://shots/presets.png")
	print("SHOT presets")

## Records the real mix (menu 6 s, then a minute of match), one file per bus. The speakers stay silent.
func mix() -> void:
	_game()
	Sfx.volumes(0.9, 0.6, 1.0, 0.7)
	var recs := {}
	for b in ["Master", "Music", "Sfx", "Crowd"]:
		var fx := AudioEffectRecord.new()
		AudioServer.add_bus_effect(AudioServer.get_bus_index(b), fx)
		recs[b] = fx
	var hush := AudioEffectAmplify.new()
	hush.volume_db = -80
	AudioServer.add_bus_effect(0, hush)
	for b: String in recs:
		recs[b].set_recording_active(true)
	app.menu.show_page("main")
	Sfx.scene(true)
	await _secs(6.0)
	app.menu.show_page("")
	Net.local_input = func() -> int: return Bot.think(Net.roll.sim, 0) if Net.roll else Inp.none()
	Net.solo(false)
	Net.start_match()
	await _secs(60.0)
	for b: String in recs:
		recs[b].get_recording().save_to_wav("res://shots/mix_%s.wav" % b)
	print("SHOT mix")

## Real rallies, one player followed from the front: every 4th tick, 10 x 6 frames per sheet.
func watch() -> void:
	_game()
	Net.local_input = func() -> int: return Bot.think(Net.roll.sim, 0, 1.0) if Net.roll else Inp.none()
	Net.solo(false)
	Net.start_match()
	app.hud.visible = false
	for who in [0, 3]:
		await _till(func() -> bool: return Net.roll.sim.ph == MatchSim.Ph.RALLY and Net.roll.sim.rally >= 2, 6000)
		var c := Camera3D.new()
		add_child(c)
		c.fov = 30
		c.make_current()
		var sheet := Image.create(1920, 1440, false, Image.FORMAT_RGB8)
		for k in 60:
			for j in 4:
				var f: Vector3 = app.view.fruits[who].global_position
				c.look_at_from_position(f + Vector3(1.6 if who == 0 else -1.6, 1.9, -5.4 if who == 0 else 5.4), f + Vector3(0, 0.95, 0))
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image().get_region(Rect2i(480, 0, 960, 1080))
			img.convert(Image.FORMAT_RGB8)
			img.resize(192, 240, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(img, Rect2i(0, 0, 192, 240), Vector2i(k % 10 * 192, k / 10 * 240))
		sheet.save_png("res://shots/watch%d.png" % who)
		c.queue_free()
		print("SHOT watch", who)
	app.hud.visible = true

## The waiting stance, close up: twelve frames over 1.6 s, with a racket twirl in the middle.
func ready() -> void:
	studio()
	var f := Fruit.make(1)
	add_child(f)
	var d := Fruit.still(Vector3.ZERO, 0.0)
	d.live = true
	d.look = Vector3(0, 1.2, 6)
	cam(Vector3(1.2, 1.3, 4.2), Vector3(0, 0.85, 0), 30)
	var sheet := Image.create(1920, 960, false, Image.FORMAT_RGB8)
	for k in 96:
		if k == 40:
			f._twirl = 0.01
		f.drive(d, 1.0 / 60)
		await get_tree().process_frame
		if k % 8 == 0:
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image().get_region(Rect2i(500, 0, 720, 1080))
			img.convert(Image.FORMAT_RGB8)
			img.resize(320, 480, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(img, Rect2i(0, 0, 320, 480), Vector2i(k / 8 % 6 * 320, k / 48 * 480))
	sheet.save_png("res://shots/ready.png")
	print("SHOT ready")

func faces_cheeks() -> void:
	Opt.face = 1
	await faces("_cheeks")
	Opt.face = 0

func faces_none() -> void:
	Opt.face = 2
	await faces("_none")
	Opt.face = 0

## The setting changed in the middle of a rally: cheeks, none, simple, and cheeks again.
func faces_live() -> void:
	_game()
	Net.local_input = func() -> int: return Bot.think(Net.roll.sim, 0) if Net.roll else Inp.none()
	Net.solo(false)
	Net.start_match()
	await _till(func() -> bool: return Net.roll.sim.rally >= 2 and Net.roll.sim.pt == 24, 4000)
	var sheet := Image.create(1920, 1080, false, Image.FORMAT_RGB8)
	for k in 4:
		Opt.face = [1, 2, 0, 1][k]
		app.menu.options_changed.emit()
		await _frames(20)
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.resize(960, 540, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(img, Rect2i(0, 0, 960, 540), Vector2i(k % 2 * 960, k / 2 * 540))
	Opt.face = 0
	sheet.save_png("res://shots/faces_live.png")
	print("SHOT faces_live")

## Match after match through the menus; memory, nodes and orphans must level off.
func soak() -> void:
	_game()
	app.hud.process_mode = Node.PROCESS_MODE_INHERIT
	Net.local_input = func() -> int: return Bot.think(Net.roll.sim, 0) if Net.roll else Inp.none()
	for i in 5:
		Net.solo(i % 2 == 1)
		Net.cfg.games = 2
		Net.start_match()
		var worst := 0
		while Net.roll and app.menu.page != "card":
			var t0 := Time.get_ticks_usec()
			await get_tree().process_frame
			worst = maxi(worst, Time.get_ticks_usec() - t0)
		var g: Array = Net.roll.sim.games
		await _frames(120)
		Net.leave()
		app.menu.show_page("main")
		await _frames(120)
		print("SOAK match %d games %s  ram %.1f MB  video %.1f MB  nodes %d  objects %d  orphans %d  worst frame %.1f ms" % [i + 1, g, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), worst / 1000.0])

## Freezes a player would feel: every slow frame from the title page into the first minute of the first match.
func first() -> void:
	var t0 := Time.get_ticks_msec()
	_game()
	app.menu.show_page("main")
	var last := Time.get_ticks_usec()
	Net.local_input = func() -> int: return Bot.think(Net.roll.sim, 0) if Net.roll else Inp.none()
	for i in 4000:
		if i == 240:
			print("FIRST match starts")
			Net.solo(false)
			Net.start_match()
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		if now - last > 24000:
			print("FIRST frame %d took %d ms (%.1f s in, phase %s)" % [i, (now - last) / 1000, (Time.get_ticks_msec() - t0) / 1000.0, Net.roll.sim.ph if Net.roll else -1])
		last = now

## What someone on the bench sees.
func bench() -> void:
	_game()
	app.hud.process_mode = Node.PROCESS_MODE_INHERIT
	Net.solo(false)
	Net.seats = [-1, -1, -1, -1]
	Net.queue = [0]
	Net.start_match()
	await _till(func() -> bool: return Net.roll.sim.rally >= 3 and Net.roll.sim.pt == 24, 4000)
	print("BENCH seat ", Net.roll.seat)
	await snap("bench")

## Every court, sunset and night, in the middle of a rally.
func courts() -> void:
	_game()
	Net.local_input = func() -> int: return Bot.think(Net.roll.sim, 0) if Net.roll else Inp.none()
	Net.solo(false)
	Net.start_match()
	await _till(func() -> bool: return Net.roll.sim.rally >= 2 and Net.roll.sim.pt == 24, 4000)
	var sheet := Image.create(1920, 2700, false, Image.FORMAT_RGB8)
	for k in Opt.COURTS.size():
		Opt.court = k
		app.menu.options_changed.emit()
		for t in 2:
			app.arena.set_time(["sunset", "night"][t])
			await _frames(40)
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			img.resize(960, 540, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(img, Rect2i(0, 0, 960, 540), Vector2i(t * 960, k * 540))
	Opt.court = 0
	app.menu.options_changed.emit()
	sheet.save_png("res://shots/courts.png")
	print("SHOT courts")

## The crowd up close with each Faces setting: the same twice, then none.
func crowd() -> void:
	_game()
	var cam := Camera3D.new()
	cam.fov = 32
	add_child(cam)
	cam.position = Vector3(8.5, 2.6, -1.0)
	cam.look_at(Vector3(15.5, 1.3, -2.5))
	var sheet := Image.create(1920, 1620, false, Image.FORMAT_RGB8)
	for k in 3:
		Opt.face = k
		app.menu.options_changed.emit()
		cam.make_current()
		await _frames(30)
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(img, Rect2i(0, 270, 1920, 540), Vector2i(0, k * 540))
	Opt.face = 0
	app.menu.options_changed.emit()
	sheet.save_png("res://shots/crowd.png")
	print("SHOT crowd")

## Materials and light up close: fixed views of the venue at sunset and night, for judging textures.
func art() -> void:
	var a := Arena.new()
	add_child(a)
	a.set_quality(2)
	var fs := []
	var at := [Vector3(2.2, 0, 4.0), Vector3(-0.9, 0, 5.4), Vector3(-2.5, 0, -7.5), Vector3(2.4, 0, -3)]
	for i in 4:
		fs.append(Fruit.make([3, 7, 5, 4][i]))
		add_child(fs[i])
	var ball: Node3D = load("res://assets/models/ball.glb").instantiate()
	add_child(ball)
	ball.scale = Vector3.ONE * 0.075
	ball.position = Vector3(0.75, 0.075, 5.6)
	for v: Array in [["feet", Vector3(0.9, 0.85, 8.0), Vector3(0.2, 0.45, 5.2), 40.0], ["turf", Vector3(0.0, 0.28, 7.6), Vector3(0.4, 0.0, 4.5), 50.0], ["skin", Vector3(-0.7, 1.35, 7.0), Vector3(-0.9, 1.0, 5.4), 42.0], ["glass", Vector3(3.2, 1.6, 6.6), Vector3(5.6, 1.7, 10.0), 55.0],
			["lounge", Vector3(9.0, 1.8, -12.0), Vector3(14.0, 1.0, -19.5), 50.0], ["net", Vector3(1.5, 1.35, 3.2), Vector3(-1.0, 0.6, -0.5), 45.0], ["sky", Vector3(0, 1.6, 9.0), Vector3(1.5, 6.5, -8), 60.0], ["over", Vector3(0, 5.6, 15.2), Vector3(0, 0.6, -1.5), 46.0]]:
		cam(v[1], v[2], v[3])
		a.hide_back(1)
		var sheet := Image.create(1920, 540, false, Image.FORMAT_RGB8)
		for t in 2:
			a.set_time(["sunset", "night"][t])
			for k in 40:
				for i in 4:
					var d := Fruit.still(at[i], 0.2 if i < 2 else 0.0)
					d.look = Vector3(0, 1.3, 8)
					fs[i].drive(d, 1.0 / 60)
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			img.save_png("res://shots/art_%s_%d.png" % [v[0], t])
			img.resize(960, 540, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(img, Rect2i(0, 0, 960, 540), Vector2i(t * 960, 0))
		sheet.save_png("res://shots/art_%s.png" % v[0])
	print("SHOT art")

## Every effect at four ages, sunset and night, plus the ball's trail.
func effects() -> void:
	var a := Arena.new()
	add_child(a)
	a.set_quality(2)
	a.hide_back(1)
	var fx := Fx.new()
	add_child(fx)
	for q: MeshInstance3D in [fx.shadow, fx.land, fx.reticle]:
		q.hide()
	var ball: Node3D = load("res://assets/models/ball.glb").instantiate()
	add_child(ball)
	ball.scale = Vector3.ONE * 0.075
	var c := cam(Vector3(0, 1.7, 6.4), Vector3(0, 1.1, 0), 42)
	for t in 2:
		a.set_time(["sunset", "night"][t])
		await _frames(20)
		var sheet := Image.create(1920, 540 * 3, false, Image.FORMAT_RGB8)
		var k := 0
		for f in 40:
			if f == 0:
				fx.burst("spark", Vector3(-2.6, 1.5, 0.5), Vector3(0.6, 0.25, 0.5), Color(1.0, 0.45, 0.3), 1.0)
				if fx.has_method("wave"): fx.wave(Vector3(-0.2, 2.2, 0.5), Color(0.45, 1.0, 0.6), 1.0, 1.0)
				fx.burst("juice", Vector3(-1.1, 1.5, 0.5), Vector3(0.3, 0.65, 0.5), Color(1.0, 0.7, 0.15), 1.0)
				fx.burst("dust", Vector3(0.5, 0.02, 1.2), Vector3.UP, Color(0, 0, 0, 0), 1.0)
				fx.mark(Vector3(0.5, 0, 1.2), 0.8)
				fx.burst("glass", Vector3(1.6, 1.5, 0.5), Vector3(0, 0, 1), Color(0, 0, 0, 0), 1.0)
				fx.burst("confetti", Vector3(3.0, 2.6, -1.0), Vector3.DOWN)
				fx.reset_trail()
				fx.trail_col = Color(1.0, 0.45, 0.3)
				fx.trail_pow = 0.9
			ball.position = Vector3(-3.4 + f * 0.32, 2.6 - 0.05 * f, -1.0)
			fx.draw_trail(ball.position, 1.0 / 60, c.global_position)
			await get_tree().process_frame
			if f in [1, 4, 8, 14, 22, 34]:
				await RenderingServer.frame_post_draw
				var img := get_viewport().get_texture().get_image()
				img.convert(Image.FORMAT_RGB8)
				img.save_png("res://shots/fx_%d_%d.png" % [t, f])
				img.resize(960, 540, Image.INTERPOLATE_LANCZOS)
				sheet.blit_rect(img, Rect2i(0, 0, 960, 540), Vector2i(k % 2 * 960, k / 2 * 540))
				k += 1
		sheet.save_png("res://shots/effects_%d.png" % t)
	print("SHOT effects")

## Motion numbers from a bot match, sampled every rendered frame; works headless and at any --fixed-fps.
## pop: how far a joint is from where its last two frames said it would be. slide: sole travel while on the floor.
func probe() -> void:
	_game()
	Net.local_input = func() -> int: return Bot.think(Net.roll.sim, 0) if Net.roll else Inp.none()
	Net.solo(false)
	Net.start_match()
	seed(1)
	var v: MatchView = app.view
	var m := Net.roll.sim
	var all := {}                      # metric -> values, for percentiles
	var top := {}                      # metric -> [[value, where], ...]
	var hist := {}                     # joint -> [p-1, p-2]
	var log := func(k: String, x: float, s: String) -> void:
		if not all.has(k):
			all[k] = PackedFloat32Array(); top[k] = []
		all[k].append(x)
		var l: Array = top[k]
		if l.size() < 400 or x > l[-1][0]:
			l.append([x, s])
			if l.size() > 600:
				l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
				l.resize(400)
	var pop := func(k: String, id: String, p: Vector3, s: String) -> void:
		var h: Array = hist.get(id, [])
		if h.size() == 2:
			log.call(k, (p - Vector3(h[0]) * 2.0 + Vector3(h[1])).length() * 100.0, s)
		hist[id] = [p, h[0] if h.size() > 0 else p]
	var body := {}
	var sole := {}
	var rb := {}
	var mr := false
	while m.tick < 60 * 150:
		await get_tree().process_frame
		if v.in_replay != mr:           # a cut
			mr = v.in_replay
			hist.clear(); sole.clear(); rb.clear()
		var dt := get_process_delta_time()
		var at := "tick %d ph %d pt %d%s" % [m.tick, m.ph, m.pt, " REPLAY" if mr else ""]
		pop.call("ball", "ball", v.ball.position, at)
		pop.call("cam", "cam", v._cam_p, at)
		pop.call("camlook", "camt", v._cam_t, at)
		for i in 4:
			var f: Fruit = v.fruits[i]
			if f == null or f._g.is_empty(): continue
			var d: Dictionary = v._d[i]
			var w := "%s #%d st %d t %.1f hit_in %.1f spd %.1f over %s btn %d ch %.2f mood %d hop %.2f" % [at, i, d.st, d.t, d.hit_in, Vector3(d.vel).length(), d.over, d.btn, d.charge, d.mood, f._hop]
			pop.call("pos", "p%d" % i, f.position, w)
			for n: String in ["handR", "handL", "foreR", "foreL", "footL", "footR", "shinL", "shinR", "hips", "top"]:
				pop.call(n, n + str(i), f.transform * (Vector3(f._g[n].origin) * Fruit.SCALE), w)
			pop.call("racket", "r%d" % i, f.racket_pos, w)
			var b := f.transform.basis * f.racket.transform.basis.orthonormalized()
			if rb.has(i):
				log.call("racket_deg", rad_to_deg(Quaternion(rb[i]).angle_to(b.get_rotation_quaternion())), w)
			rb[i] = b.get_rotation_quaternion()
			for n: String in ["footL", "footR"]:
				var g: Transform3D = f._g[n]
				var s: Vector3 = f.transform * ((g * Vector3(0, -Vector3(f._rest[n]).y, 0.06)) * Fruit.SCALE)
				if s.y < 0.02 and sole.has(n + str(i)):
					var o: Vector3 = sole[n + str(i)]
					log.call("slide_" + ("run" if Vector3(d.vel).length() > 2.6 else ("mix" if Vector3(d.vel).length() > 1.2 else "still")), Vector2(s.x - o.x, s.z - o.z).length() / dt, w)
				if s.y < 0.02: sole[n + str(i)] = s
				else: sole.erase(n + str(i))
			if not body.has(i): body[i] = _girth(f)
			for n: String in ["handR", "handL", "racket", "tip"]:
				var p: Vector3 = f._g[n].origin if n.begins_with("hand") else f.racket.transform * Vector3(0, 0, Fruit.GRIP if n == "racket" else Fruit.GRIP + 0.12) / Fruit.SCALE
				log.call("inside_" + n, _inside(f, body[i], p) * 100.0, w)
	var fps := roundi(1.0 / get_process_delta_time())
	for k: String in all:
		var a: PackedFloat32Array = all[k]
		a.sort()
		print("PROBE %d fps %-14s p50 %7.2f  p99 %7.2f  p99.9 %7.2f  max %7.2f  n %d" % [fps, k, a[a.size() / 2], a[int(a.size() * 0.99)], a[int(a.size() * 0.999)], a[-1], a.size()])
	for k: String in top:
		var l: Array = top[k]
		l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		var said: Array[int] = []
		for e: Array in l:
			var tk := int(str(e[1]).get_slice(" ", 1))
			if said.any(func(o: int) -> bool: return absi(o - tk) < 40): continue
			said.append(tk)
			print("TOP %-14s %7.2f  %s" % [k, e[0], e[1]])
			if said.size() >= 8: break

## Radius of the torso by height (5 cm slices) and direction (12), rest pose, without the leaves.
func _girth(f: Fruit) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(40 * 12)
	for mi: MeshInstance3D in f.skel.find_children("*", "MeshInstance3D", true, false):
		if not mi.skin: continue
		for s in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(s)
			var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var bs: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var ws: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			var per := bs.size() / vs.size()
			for i in vs.size():
				var w := 0.0
				for j in per:
					var bind := bs[i * per + j]
					var n := str(mi.skin.get_bind_name(bind))
					if n == "": n = f.skel.get_bone_name(mi.skin.get_bind_bone(bind))
					if n in ["hips", "body", "top"]: w += ws[i * per + j]
				if w > 0.6:
					var y := clampi(int(vs[i].y / 0.05), 0, 39) * 12 + posmod(roundi(atan2(vs[i].x, vs[i].z) / TAU * 12.0), 12)
					out[y] = maxf(out[y], Vector2(vs[i].x, vs[i].z).length())
	return out

## How deep a point sits inside the torso, in metres; 0 = outside.
func _inside(f: Fruit, girth: PackedFloat32Array, p: Vector3) -> float:
	var worst := 0.0
	for n: String in ["body", "top"]:
		var q: Vector3 = f._g[n].affine_inverse() * p + f._rest[n]
		if (q.y > f._rest["top"].y) == (n == "top") and q.y > 0.0 and q.y < 1.95:
			worst = maxf(worst, girth[int(q.y / 0.05) * 12 + posmod(roundi(atan2(q.x, q.z) / TAU * 12.0), 12)] - Vector2(q.x, q.z).length())
	return worst

## A labelled tour of the mechanics. Record it with ./clip.sh
func clip() -> void:
	_game()
	Sfx.volumes(1.0, 0.45, 1.0, 0.7)
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	var box := UI.vbox(0)
	box.position = Vector2(64, 790)
	layer.add_child(box)
	var name_ := UI.label("", 74, UI.CREAM, 800, 75)
	var how := UI.label("", 34, Color(1.0, 0.83, 0.25))
	for l: Label in [name_, how]:
		l.add_theme_constant_override("outline_size", 14)
		l.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.12))
		box.add_child(l)
	var say := func(a: String, b: String) -> void:
		name_.text = a
		how.text = b
	var look := func(court: int, time: int) -> void:
		Opt.court = court
		Opt.time = time
		app.menu.options_changed.emit()

	var ground := {"to": Vector3(0.7, 0, 5.2), "at": Vector3(0, 0, 8.6), "pace": 12.0, "opp": Vector3(-2.6, 0, -6), "opp2": Vector3(2.4, 0, -6)}
	var over := {"to": Vector3(0.3, 0, 4.6), "at": Vector3(0, 0, 2.8), "pace": 6.0, "clr": 3.0, "opp": Vector3(-2.6, 0, -6), "opp2": Vector3(2.4, 0, -6)}
	var bot := func(i: int) -> int: return Bot.think(Net.roll.sim, i) if Net.roll else Inp.none()

	look.call(0, 1)
	_game()
	Net.local_input = bot.bind(0)
	Net.solo(false)
	Net.start_match()
	for i in MatchView.VIEWS.size():
		Opt.view = i
		say.call("CAMERA: " + str(MatchView.VIEWS[i][0]).to_upper(), "C switches between five views")
		await _frames(60 * 6)
	Opt.view = 0

	var K := T.K
	for e: Array in [
			["HARDLY PREPARED", "A short hold: soft and short", ground, {"btn": Inp.FLAT, "hold": 6}, K.FLAT],
			["WELL PREPARED", "Hold from their hit on: the full shot", ground, {"btn": Inp.FLAT, "hold": 60}, K.FLAT],
			["DRIVE", "Left mouse", ground, {"btn": Inp.FLAT}, K.FLAT],
			["SLICE, BACKHAND", "Right mouse", ground, {"btn": Inp.SLICE, "to": Vector3(-1.0, 0, 5.2)}, K.SLICE],
			["LOB", "Space", ground, {"btn": Inp.LOB, "opp": Vector3(-2, 0, -2.5), "opp2": Vector3(2, 0, -2.5)}, K.LOB],
			["CHIQUITA", "Ctrl + left mouse: a soft ball at their feet", ground, {"btn": Inp.FLAT | Inp.TOUCH, "opp": Vector3(-2, 0, -2.5), "opp2": Vector3(2, 0, -2.5)}, K.CHIQUITA],
			["DROP SHOT", "Ctrl + right mouse", ground, {"btn": Inp.SLICE | Inp.TOUCH}, K.DROP],
			["BLOCK", "A quick tap", ground, {"btn": Inp.FLAT, "hold": 3}, K.BLOCK],
			["OFF THE BACK GLASS", "Let it bounce and come off the wall", ground, {"wait": "wall", "btn": Inp.TOP, "to": Vector3(0.6, 0, 6.6), "at": Vector3(0, 0, 8.0), "pace": 16.0, "hold": 20}, K.FLAT],
			["BAJADA", "Attack a high ball coming off the glass", ground, {"wait": "wall", "btn": Inp.FLAT, "to": Vector3(0.6, 0, 7.6), "at": Vector3(0, 0, 7.6), "pace": 15.0, "top": 6.0, "hold": 20}, K.BAJADA],
			["BLOCKING A SMASH", "The same tap against a hard smash only pops it up", ground, {"btn": Inp.FLAT, "hold": 3, "from": Vector3(0.4, 2.6, -4), "to": Vector3(0.75, 0, 6.4), "at": Vector3(0, 0, 2.6), "pace": 34.0, "clr": 0.1, "fk": T.K.SMASH}, K.BLOCK],
			["", "", 2, 2],
			["VOLLEY", "Any shot at the net, before the bounce", ground, {"btn": Inp.FLAT, "to": Vector3(0.7, 0, 6), "at": Vector3(0, 0, 2.6), "hold": 20, "pace": 15.0}, K.VOLLEY],
			["BANDEJA", "Right mouse on a high ball, short hold", over, {"btn": Inp.SLICE, "hold": 12}, K.BANDEJA],
			["VIBORA", "Right mouse on a high ball, full hold", over, {"btn": Inp.SLICE, "hold": 40}, K.VIBORA],
			["SMASH", "Left mouse on a high ball", over, {"btn": Inp.FLAT, "aim": Vector2(0.5, 0.9)}, K.SMASH],
			["", "", 3, 2],
			["KICK SMASH x4", "Right at the net, tapped straight down: out over the back wall", X4, {}, K.KICK, 2],
			["KICK SMASH x3", "E on a high ball, aimed wide: out over the side", over, {"btn": Inp.TOP, "aim": Vector2(0.6, 0.5), "opp": Vector3(-4, 0, -1), "opp2": Vector3(-3.4, 0, -4)}, K.KICK, 1],
			["", "", 0, 1],
			["EXIT SAVE", "Dash out of the side door and bring it back", SAVE, {}, K.SAVE, 1]]:
		if e[0] == "":
			look.call(e[2], e[3])
			continue
		var o: Dictionary = e[2].duplicate(true)
		o.merge(e[3], true)
		var m := _scene(o)
		app.view._cut = true
		say.call(e[0], e[1])
		var got := [-1]
		var out := 0
		for i in 600:
			await get_tree().process_frame
			out = maxi(out, m.exited)
			if m.last_slot == 0 and got[0] < 0:
				got[0] = m.last_kind
			if m.ph != MatchSim.Ph.RALLY or (e.size() < 6 and got[0] >= 0 and m.pt > 90):
				break
		print("CLIP %s: %s" % [e[0], "ok" if got[0] == e[4] and (e.size() < 6 or out == e[5]) else "WRONG %s exit %d" % [got[0], out]])
		if e.size() > 5:                                 # stay for the replay
			await _till(func() -> bool: return app.view.in_replay, 200)
			say.call(e[0], "Instant replay")
			await _till(func() -> bool: return not app.view.in_replay, 500)
		else:
			await _frames(70)

	look.call(4, 2)
	var front := Camera3D.new()
	add_child(front)
	front.fov = 40
	front.position = Vector3(1.0, 1.5, 4.4)
	front.look_at(Vector3(0.25, 1.0, 8.6))
	for i in range(1, Fruit.EMOTES.size()):
		if i == 1:
			var m := _scene(ground.duplicate(true))
			m.ph = MatchSim.Ph.SERVE
			app.view._cut = true
		say.call("EMOTE: " + Fruit.EMOTES[i].to_upper(), "Number keys 1 to 7")
		var t := [0]
		Net.local_input = func() -> int:
			t[0] += 1
			return Inp.pack(Vector2.ZERO, Vector2(0, 0.7), i << 6 if t[0] < 4 else 0)
		for k in 105:
			front.make_current()
			await get_tree().process_frame
	front.queue_free()
	app.view.cam.make_current()

	look.call(1, 1)
	_game()
	Net.local_input = bot.bind(0)
	Net.solo(true)
	Net.start_match()
	say.call("SINGLES", "One against one, clean blue court")
	await _frames(60 * 14)
	Opt.court = 0
	print("CLIP done")

## Where the ball lands, where to stand, and the dial staying away until its blades move.
func marks() -> void:
	for v: Array in [["land", S.BASE], ["stand", S.OVERH]]:
		var o: Dictionary = v[1].duplicate(true)
		o.merge({"btn": Inp.FLAT, "hold": 60}, true)
		if v[0] == "stand":                     # starts a few steps off and runs onto the pad
			o.run = [o.at]
			o.at = o.at + Vector3(1.9, 0, 0.6)
		var m := _scene(o)
		for t: int in [50, 24, 14, 3]:
			await _till(func() -> bool: return m.best_contact(0, 90) - T.LEAD in range(1, t + 1))
			await snap("marks_%s_%d" % [v[0], t])

## The ball before and at its moment on all five courts, day and night, next to each other.
func ball_colours() -> void:
	_game()
	Opt.timing = 0
	var strip: Image = null
	for c in Opt.COURTS.size():
		Opt.court = c
		Opt.time = c % 3
		app.menu.options_changed.emit()
		await _frames(40)
		var m := _scene({"btn": Inp.FLAT, "to": Vector3(0.7, 0, 5.2), "at": Vector3(0, 0, 8.6), "pace": 12.0, "hold": 34})
		for j in 2:
			var step: int = [28, 11][j]
			await _till(func() -> bool: return m.best_contact(0, 90) <= step and m.best_contact(0, 90) > 0, 400)
			await _frames(1)
			await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image()
			if strip == null: strip = Image.create(5 * 380, 600, false, im.get_format())
			var at := Vector2i(app.view.cam.unproject_position(app.view.ball.global_position) * float(im.get_width()) / get_viewport().get_visible_rect().size.x)
			strip.blit_rect(im, Rect2i((at - Vector2i(190, 150)).clamp(Vector2i.ZERO, im.get_size() - Vector2i(380, 300)), Vector2i(380, 300)), Vector2i(c * 380, j * 300))
	strip.save_png("res://shots/ball_colours.png")
	print("SHOT ball_colours")
	Opt.court = 0
	Opt.time = 0

## Seen from above: how much of a shot is left when you stand there. Straight from the rules, a normal ball on the left, a lob with its footprints on the right.
func heat() -> void:
	_game()
	Opt.court = 0
	var v: MatchView = app.view
	var both := Image.create(1920, 1080, false, Image.FORMAT_RGB8)
	for j in 2:
		var m := _scene({"btn": 0, "to": Vector3(0.3, 0, 4.6), "at": Vector3(-1.0, 0, 5.2), "pace": 6.0, "clr": 3.0} if j else {"btn": 0, "to": Vector3(0.7, 0, 5.2), "at": Vector3(0, 0, 8.6), "pace": 12.0})
		await _till(func() -> bool: return (m.smash_spot(0)[0] if j else m.best_contact(0, 90)) in range(1, 30), 600)
		var c := m.path_at(m.smash_spot(0)[0] if j else m.best_contact(0, 90))
		m.pl[0].p = Vector3(c.x - 0.28, 0, c.z + 0.3) + Vector3(-0.95, 0, 1.0) if j else Vector3(c.x - T.LAT, 0, c.z + T.FWD)
		app.hud.process_mode = Node.PROCESS_MODE_DISABLED
		app.hud.hide()
		await _frames(12 if j else 3)
		Net.roll.paused = true
		v.auto_cam = false
		var wide := 7.0
		var n := 1200
		var im := Image.create(n, n, false, Image.FORMAT_RGBA8)
		var f := PackedFloat32Array(); f.resize(n * n)
		for y in n:
			for x in n:
				f[y * n + x] = MatchSim.feet_at(Vector3(c.x + (x / float(n) - 0.5) * wide, 0, c.z + (y / float(n) - 0.5) * wide), c, T.STEP_T, 1.0, j == 1)
		var ramp := Gradient.new()
		ramp.offsets = [0.0, 0.5, 1.0]
		ramp.colors = [Color(0.03, 0.17, 0.20), Color(0.06, 0.48, 0.42), Color(0.62, 1.0, 0.82)]
		for y in range(3, n - 3):
			for x in range(3, n - 3):
				var a := f[y * n + x]
				if a < 0.0:
					continue
				var col := ramp.sample(remap(MatchSim.placed(a), T.FEET_0, 1.0, 0.0, 1.0))
				for lv: float in [0.0, T.FOOT_OK, 1.0]:
					var cut := false
					for o: int in [-3, 3, -3 * n, 3 * n]:
						cut = cut or (f[y * n + x + o] >= lv) != (a >= lv)
					if cut and (lv != T.FOOT_OK or fposmod(atan2(y - n / 2.0, x - n / 2.0) * 40.0, 2.0) < 1.2):
						col = UI.CREAM
				im.set_pixel(x, y, Color(col, 0.94))
		var q := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(wide, wide)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_texture = ImageTexture.create_from_image(im)
		mat.render_priority = -5
		q.mesh = pm; q.material_override = mat
		add_child(q)
		q.position = Vector3(c.x, 0.012, c.z)
		var ball := MeshInstance3D.new()
		var sm := SphereMesh.new(); sm.radius = 0.09; sm.height = 0.18
		var bm := StandardMaterial3D.new(); bm.albedo_color = Color(0.9, 1.0, 0.2); bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ball.mesh = sm; ball.material_override = bm
		add_child(ball)
		ball.position = Vector3(c.x, 3.2, c.z)
		v.ball.visible = false
		var cam := Camera3D.new()
		add_child(cam)
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 5.6
		cam.position = Vector3(c.x, 12, c.z + (0.55 if j else 0.35))
		cam.rotation_degrees = Vector3(-90, 0, 0)
		cam.make_current()
		var layer := CanvasLayer.new(); layer.layer = 50
		add_child(layer)
		var say := func(t: String, at: Vector2, size: int, w := 700) -> void:      # metres from the ball, or pixels when far off
			var l := UI.label(t, size, UI.CREAM, w)
			l.add_theme_color_override("font_outline_color", UI.INK)
			l.add_theme_constant_override("outline_size", 10)
			layer.add_child(l)
			l.reset_size()
			l.position = (cam.unproject_position(Vector3(c.x + at.x, 0, c.z + at.y)) if at.length() < 20.0 else at) - (l.size / 2.0 if at.length() < 20.0 else Vector2.ZERO)
		say.call("HIGH BALL" if j else "NORMAL BALL", Vector2(520, 24), 44)
		say.call("with the footprints" if j else "forehand left of the ball, backhand right", Vector2(520, 78), 26, 500)
		say.call("ball", Vector2(0.27, 0.0), 24)
		say.call("inner line: 100%     dashed: beyond it 60% at most     outer line: out of reach", Vector2(520, 1030), 24, 500)
		var mid := Vector2(-0.28, 0.3) if j else Vector2(T.LAT, T.FWD)
		say.call("100%", mid + (Vector2(0, 0.42) if j else Vector2.ZERO), 30)
		for g: Array in [[0.8, "%d%%" % roundi(100 * MatchSim.quality(1.0, 0.8))], [0.15 if j else 0.4, "%d%% at most" % roundi(100 * MatchSim.quality(1.0, T.FOOT_OK))]]:
			for r in 200:
				var way := Vector2(0.75, 0.66) if j else Vector2(0.35, 0.94)
				var p := mid + way * r * 0.01
				if MatchSim.feet_at(Vector3(c.x + p.x, 0, c.z + p.y), c, T.STEP_T, 1.0, j == 1) < g[0]:
					say.call(g[1], p, 26)
					break
		await _frames(4)
		v.ball.visible = false
		await RenderingServer.frame_post_draw
		var shot := get_viewport().get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		shot.resize(1920, 1080, Image.INTERPOLATE_LANCZOS)
		both.blit_rect(shot, Rect2i(485, 0, 950, 1080), Vector2i(j * 970, 0))
		for x: Node in [q, ball, layer, cam]: x.queue_free()
		v.ball.visible = true
		Net.roll.paused = false
		v.auto_cam = true
		v.cam.make_current()
	both.save_png("res://shots/heat.png")
	print("SHOT heat")

## The ball on its way to you: its own colour, then the disc of light. On all five courts, plus one that wants the exact moment at the net.
func beat() -> void:
	_game()
	Opt.timing = 0
	for o: Array in [["", {"btn": Inp.FLAT, "to": Vector3(0.7, 0, 5.2), "at": Vector3(0, 0, 8.6), "pace": 12.0, "hold": 34}], ["_far", {"btn": Inp.FLAT, "to": Vector3(0.7, 0, 5.2), "at": Vector3(-0.75, 0, 8.6), "pace": 12.0, "hold": 34}], ["_hard", {"btn": Inp.FLAT, "to": Vector3(0.6, 0, 9.0), "at": Vector3(0, 0, 3.0), "from": Vector3(0, 2.7, -4.0), "fk": T.K.SMASH, "pace": 30.0, "clr": 0.1, "hold": 6}]]:
		var v: MatchView = app.view
		await _frames(60)                       # the last one is gone
		var m := _scene(o[1])
		var ims: Array[Image] = []
		var at: Array[Vector2i] = []
		var said := ""
		for step: int in ([90, 34, 24, 15, 9, 2] if o[0] != "_hard" else [24, 18, 14, 10, 7, 2]):
			await _till(func() -> bool: return m.best_contact(0, 90) <= step and m.best_contact(0, 90) > 0, 400)
			await _frames(1)
			await RenderingServer.frame_post_draw
			ims.append(get_viewport().get_texture().get_image())
			at.append(Vector2i(v.cam.unproject_position(v.ball.global_position) * float(ims[0].get_width()) / get_viewport().get_visible_rect().size.x))
			said += "%d: lit %.1f ring %.2f arc %.2f   " % [m.best_contact(0, 90), v.green, v.ring, v.power]
		print("beat%s  %s" % [o[0], said])
		_want(ims.size() == 6 and said.contains("lit 1.0"), "green at the moment, from a bad spot too")
		var strip := Image.create(960, 160, false, ims[0].get_format())
		for i in 6:
			var c := (at[i] - Vector2i(80, 80)).clamp(Vector2i.ZERO, ims[0].get_size() - Vector2i(160, 160))
			strip.blit_rect(ims[i], Rect2i(c, Vector2i(160, 160)), Vector2i(i * 160, 0))
		strip.resize(1920, 320, Image.INTERPOLATE_NEAREST)
		var near := Image.create(1920, 320, false, ims[0].get_format())      # and the ball itself, close up
		for i in 6:
			var bit := ims[i].get_region(Rect2i((at[i] - Vector2i(20, 20)).clamp(Vector2i.ZERO, ims[0].get_size() - Vector2i(40, 40)), Vector2i(40, 40)))
			bit.resize(320, 320, Image.INTERPOLATE_NEAREST)
			near.blit_rect(bit, Rect2i(0, 0, 320, 320), Vector2i(i * 320, 0))
		near.save_png("res://shots/beat_near%s.png" % o[0])
		strip.save_png("res://shots/beat_strip%s.png" % o[0])
		ims[3].save_png("res://shots/beat_full%s.png" % o[0])

## Every camera with the ball on our own back glass, the hardest spot to see.
func views() -> void:
	for i in MatchView.VIEWS.size():
		for c in get_children():
			c.free()
		_game()
		Opt.view = i
		var m := _scene({"btn": Inp.FLAT, "to": Vector3(1.6, 0, 7.8), "at": Vector3(0.4, 0, 9.2), "pace": 14.0, "hold": 20, "wait": "wall"})
		await _till(func() -> bool: return m.walled and m.bounces == 1 and m.ball.p.z > 9.8)
		await snap("view%d" % i)
	Opt.view = 0

## A high lob seen by every camera: how far a resting mouse's aim drifts, and whether the ball stays in the picture. Fixed must not drift.
func steady() -> void:
	for j in MatchView.VIEWS.size() * 2:
		var i := j / 2
		for c in get_children():
			c.free()
		_game()
		Opt.view = i
		Opt.tilt = j % 2 == 1
		var m := _scene({"btn": Inp.LOB, "to": Vector3(1.6, 0, 6.0), "at": Vector3(0.9, 0, 6.8), "pace": 11.0, "hold": 40})
		app.view._cut = true                       # start settled, so only the rally itself can move it
		await _frames(30)
		var cam: Camera3D = app.view.cam
		var size := get_viewport().get_visible_rect().size
		var drift := Vector2.ZERO
		var tilt := 0.0
		var top := 0.0
		var seen := true
		var from := Vector3.INF
		var x0 := cam.rotation.x
		var snapped := false
		for k in 400:
			await get_tree().process_frame
			if m.ph != MatchSim.Ph.RALLY:
				break
			var at: Vector3 = Plane.PLANE_XZ.intersects_ray(cam.project_ray_origin(size * Vector2(0.55, 0.35)), cam.project_ray_normal(size * Vector2(0.55, 0.35)))
			if from == Vector3.INF:
				from = at
			drift = drift.max(Vector2(absf(at.x - from.x), absf(at.z - from.z)))
			tilt = maxf(tilt, absf(rad_to_deg(cam.rotation.x - x0)))
			top = maxf(top, m.ball.p.y)
			seen = seen and Rect2(Vector2.ZERO, size).has_point(cam.unproject_position(app.view.ball.global_position))
			if not snapped and m.last_slot == 0 and m.ball.p.y > 4.5:
				snapped = true
				await snap("steady%d" % j)
		var looks: bool = Opt.tilt and MatchView.VIEWS[i][6] > 0.0
		var bad: bool = not snapped or not seen or looks != (tilt > 0.05) or (MatchView.VIEWS[i][5] == 0.0 and drift.length() > 0.001)
		print("%s %s, looks up %s: aim drifts %.2f m across, %.2f m deep, tilt %.2f deg, ball up to %.1f m, in the picture %s" % ["FAIL" if bad else "ok  ", MatchView.VIEWS[i][0], Opt.tilt, drift.x, drift.y, tilt, top, seen])
	Opt.view = 0
	Opt.tilt = true

## Plays the whole tutorial through the menu button, as a decent pupil, and photographs every lesson.
func tutorial() -> void:
	_game()
	app.menu.show_page("main")
	await _frames(20)
	await _click("Tutorial")
	await _frames(20)
	await snap("lessons")
	await _click("7 ")
	var one: Tutor = app.find_children("*", "Tutor", true, false)[0]
	_want(one.at == 6 and one.single, "a single lesson can be picked")
	one.n = 9
	one._passed = true
	one._phase("after")
	await _till(func() -> bool: return one.phase == "feed", 400)
	_want(app.menu.page == "" and one.at == 6 and one.n == 9, "a picked lesson never ends by itself")
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	Input.parse_input_event(esc)
	await _frames(20)
	_want(app.menu.page == "lessons", "Esc leads to the list")
	await snap("lessons_again")
	await _click("Keep going")
	_want(app.menu.page == "" and one.at == 6 and one.n == 9, "and back into it")
	app.menu.lesson = -1
	app.menu.show_page("lessons")
	await _frames(5)
	await _click("Start from")
	await _frames(5)
	var t: Tutor = app.find_children("*", "Tutor", true, false)[0]
	var m := t.m
	var st := {"run": []}
	app.view.controls.aim = Vector2(0, 0.7)
	Net.local_input = func() -> int:
		if t.phase in ["home", "off"]:
			return t._input_now() if t.phase != "off" else Inp.none()
		return _pupil(t, m, st)
	var last := -1
	var took := 0
	for k in 60 * 360:
		await get_tree().process_frame
		took += 1
		if t.at != last:
			if last >= 0:
				print("  lesson %d %s: %.1f s" % [last + 1, Tutor.LESSONS[last].t, took / 60.0])
			last = t.at
			took = 0
			st.run = [Vector3(4.5, 0, 1.0), Vector3(5.6, 0, 1.0), Vector3(7.6, 0, 5.0)]
			if t.phase == "off":
				break
		if t.phase == "live" and m.pl[0].st == Pl.CHARGE and m.pl[0].t == 12 or (Tutor.LESSONS[t.at].has("run") and took == 60):
			await snap("tutor_%02d" % (t.at + 1))
		if Tutor.LESSONS[t.at].has("cam") and t.phase == "live" and took > 50:
			app.view.next_view()
		if t.phase == "home":
			st.run = [Vector3(4.5, 0, 1.0), Vector3(5.6, 0, 1.0), Vector3(7.6, 0, 5.0)]
	Opt.view = 0
	_want(t.phase == "off", "the whole tutorial can be passed; stuck at %d: %s" % [t.at + 1, t._say.text])
	await _frames(60)
	await snap("tutor_done")
	await _till(func() -> bool: return Net.roll == null, 600)
	await _frames(5)
	_want(app.menu.page == "main" and not app.hud.lesson, "back at the title page")

func _pupil(t: Tutor, m: MatchSim, st: Dictionary) -> int:
	var l: Dictionary = Tutor.LESSONS[t.at]
	var q := m.pl[0]
	if l.has("run"):
		var d: Vector3 = l.run[mini(t._run, 2)] - q.p
		return Inp.pack(Vector2(d.x, d.z) * 3.0, Vector2(0, 0.7), Inp.DASH if t._run == 2 and d.length() < 4.0 and m.tick % 8 == 0 else 0)
	if not l.has("kind"):
		return Inp.none()
	var aim := Vector2(0, 0.6)
	if l.has("zone"):
		var z: Vector3 = l.zone[t.n % l.zone.size()]
		aim = Vector2(z.x / (T.half_w * 0.93), 0.7)
	if l.get("bot", false):
		return Bot.think(m, 0, 1.0)
	var btn: int = {"flat": Inp.FLAT, "top": Inp.TOP, "slice": Inp.SLICE, "lob": Inp.LOB}[l.key]
	if l.has("touch"):
		btn |= Inp.TOUCH
	aim = l.get("aim", aim)
	if l.has("area"):
		var from := m.path_at(m.smash_spot(0)[0]) if m.smash_spot(0)[0] >= 0 else q.p
		var r := MatchSim.kick_areas(from.z, from.x)
		var c: Vector2 = (r[0] if l.area == 0 else r[1] if r[1].size.x > r[2].size.x else r[2]).get_center()
		aim = Vector2(c.x / (T.half_w * 0.93), c.y / T.HALF_L)
	if l.has("foot"):
		var to := t.spot - q.p
		if t.phase == "live" and t.hit.is_empty():
			return Inp.pack(Vector2(to.x, to.z) * 3.0 if to.length() > 0.12 else Vector2.ZERO, aim, btn if q.st == Pl.CHARGE and m.best_contact(0, 90) > T.LEAD or (q.st == Pl.IDLE and to.length() < 0.15 and m.best_contact(0, 90) > T.LEAD) else 0)
	if l.has("serve"):
		return Inp.pack(Vector2.ZERO, Vector2(-0.5, 0.55), btn if m.ph == MatchSim.Ph.SERVE and m.pt > 20 or m.ph == MatchSim.Ph.TOSS and m.pt + 1 < T.SERVE_AT else 0)
	var mv := Vector2.ZERO
	var hold := 3 if l.kind[0] == T.K.BLOCK else 60
	if l.has("net") and not t.hit.is_empty() and t.phase == "live":
		return Inp.pack(Vector2(0, -1), aim, 0)
	if T.K.SAVE in l.kind:
		var go: Vector3 = st.run[0]
		if st.run.size() == 1 and m.exited > 0:
			var c: Array = m.chase_spot(0)
			go = c[1] if c[0] >= 0 else go
		go.x = absf(go.x) * (1.0 if t._feed_of(l).to.x > 0.0 else -1.0)
		var d := go - q.p
		mv = Vector2(d.x, d.z) * 4.0
		if d.length() < 0.25 and st.run.size() > 1:
			st.run.pop_front()
		elif d.length() > 2.0 and q.dash_cd == 0:
			btn |= Inp.DASH
	if m.last_kind == T.K.SERVE and l.has("feed") and t.hit.is_empty() and t.phase == "live" and m.pt > 12:      # a slice: in, and with a dash
		var c := m.path_at(maxi(1, 80 - m.pt))
		var d := Vector3(c.x - T.LAT, 0, c.z + T.FWD) - q.p
		mv = Vector2(d.x, d.z) * 4.0 if d.length() > 0.1 else Vector2.ZERO
		if d.length() > 2.0 and q.dash_cd == 0:
			btn |= Inp.DASH
	if T.K.JUMP in l.kind and m.jump_spot(0)[0] >= 0:
		var under: Vector3 = (t._under() if l.has("out") else m.jump_spot(0)[1]) - q.p
		mv = Vector2(under.x, under.z) * 4.0 if under.length() > 0.1 else Vector2.ZERO
		hold = 12
	if l.has("area") and m.smash_spot(0)[0] >= 0 and t.hit.is_empty():
		var d: Vector3 = m.smash_spot(0)[1] - q.p
		mv = Vector2(d.x, d.z) * 4.0 if d.length() > 0.1 else Vector2.ZERO
	var best := m.best_contact(0, 90)
	if T.K.SAVE in l.kind and m.exited > 0:      # wait for it to come down to where the footprints are meant for
		best = m.chase_spot(0)[0]
	var early: bool = l.get("wall", false) and l.has("charge") and not m.walled      # ready from the start, let go only after the glass
	var may: bool = (not l.get("wall", false) or m.walled or early) and (T.K.SAVE not in l.kind or m.exited > 0) and (T.K.JUMP not in l.kind or m.bounces == 1)
	var on := early or best > T.LEAD + int(T.K.JUMP in l.kind) if q.st == Pl.CHARGE else (may and q.st == Pl.IDLE and t.hit.is_empty() and best >= 0 and best <= T.LEAD + hold)
	return Inp.pack(mv, aim, btn if on else btn & Inp.DASH)

## A ball that passes, comes back off the glass and is played: the body turns side-on and the eyes stay on it.
func turn() -> void:
	_game()
	var m := _scene({"btn": Inp.FLAT, "to": Vector3(1.0, 0, 6.4), "at": Vector3(0.1, 0, 7.4), "pace": 13.0, "hold": 26, "wait": "wall"})
	app.hud.hush = true
	var c := Camera3D.new()
	add_child(c)
	c.fov = 34
	c.position = Vector3(-2.2, 2.3, 1.6)
	c.look_at(Vector3(0.4, 1.0, 8.0))
	var ims: Array[Image] = []
	await _till(func() -> bool: return m.ball.p.z > 3.5)
	for i in 12:
		for k in 8:
			c.make_current()
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im.resize(960, 540)
		ims.append(im.get_region(Rect2i(240, 60, 480, 440)))
	var o := Image.create(480 * 4, 440 * 3, false, ims[0].get_format())
	for i in 12:
		o.blit_rect(ims[i], Rect2i(0, 0, 480, 440), Vector2i(i % 4 * 480, i / 4 * 440))
	o.save_png("res://shots/turn.png")
	c.queue_free()
	app.hud.hush = false

## Chasing a ball that left the cage round to their half and lobbing it back in.
func chase() -> void:
	_game()
	var o := SAVE.duplicate(true)
	o.merge({"btn": Inp.LOB, "at": Vector3(6.6, 0, -1.0), "run": [Vector3(6.6, 0, -2.6)], "hold": 6, "aim": Vector2(-0.2, 0.8)}, true)
	var m := _scene(o)
	m.bounces = 1
	m.exited = 1
	m.ball.p = Vector3(5.4, 3.4, 0.5)
	m.ball.v = Vector3(1.6, 4.0, -3.2)
	m.ball.s = Vector3.ZERO
	m.ball.kick = 0.0
	await _frames(45)
	await snap("chase_run")
	for k in 200:
		await get_tree().process_frame
		if k % 6 == 0 and m.ph == MatchSim.Ph.RALLY:
			print("%d ball %.1v me %.1v st %d best %d hit_at %d q %.2f b%d x%d" % [k, m.ball.p, m.pl[0].p, m.pl[0].st, m.best_contact(0, 90), m.pl[0].hit_at, m.pl[0].last_q, m.bounces, m.exited])
		if m.last_slot == 0:
			break
	await _frames(35)
	await snap("chase_hit")

## The smash spot from too far back, then standing on it.
func spot() -> void:
	_game()
	var m := _scene({"btn": Inp.TOP, "to": Vector3(0.6, 0, 5.2), "from": Vector3(0, 1, -8), "at": Vector3(-0.8, 0, 6.6), "run": [Vector3(0.3, 0, 3.9)], "pace": 6.0, "clr": 3.0, "hold": 20})
	await _frames(26)
	await snap("spot_far")
	await _till(func() -> bool: return m.pl[0].st == Pl.CHARGE and m.pl[0].t > 8)
	await snap("spot_there")
	await _till(func() -> bool: return m.last_slot == 0)
	await _frames(12)
	await snap("spot_short_hold")
	m = _scene({"btn": Inp.TOP, "to": Vector3(0.6, 0, 8.4), "from": Vector3(0, 1, -8), "at": Vector3(0.3, 0, 6.8), "pace": 6.0, "clr": 3.0, "hold": 34, "aim": Vector2(0.1, 0.5)})
	m.pl[0].p = m.smash_spot(0)[1]
	await _till(func() -> bool: return m.pl[0].st == Pl.CHARGE and m.pl[0].t > 24)
	await snap("spot_deep")
	await _till(func() -> bool: return m.last_slot == 0)
	await _frames(12)
	await snap("spot_deep_hit")

## The lob lands where the pupil clicked, and a lesson can be played from there.
func place() -> void:
	_game()
	app.menu.show_page("main")
	await _frames(10)
	await _click("Tutorial")
	await _frames(10)
	var nr := 0
	for i in Tutor.LESSONS.size():
		if Tutor.LESSONS[i].t == "KICK SMASH": nr = i + 1
	await _click("%d " % nr)
	await _frames(40)
	var t: Tutor = app.find_children("*", "Tutor", true, false)[0]
	_want(t.phase == "place", "a kick smash lesson asks for the spot first")
	var m := t.m
	Net.local_input = func() -> int:
		if t.phase == "home":
			return t._input_now()
		var s := m.smash_spot(0)
		var i := _pupil(t, m, {"run": []})
		if s.is_empty() or m.last_team != 1 or t.phase != "live":
			return i
		var d: Vector3 = s[1] - m.pl[0].p
		return Inp.pack(Vector2(d.x, d.z) * 3.0 if d.length() > 0.1 else Vector2.ZERO, Vector2(0, 0.6), Inp.btn(i))
	for at: Vector3 in [Vector3(-2.5, 0, 6.5), Vector3(3.5, 0, 8.0)]:
		if t.phase != "place":
			t._phase("place")
		await _frames(3)
		var px: Vector2 = app.view.cam.unproject_position(at)
		get_viewport().warp_mouse(px)
		await _frames(3)
		if at.x < 0: await snap("place")
		t.drop = at                               # another window may hold the real mouse
		t.placed = true
		t._phase("home")
		await _till(func() -> bool: return t.phase == "live", 400)
		var land := Vector3.ZERO
		for k in 170:
			if m.path_bounces(k) > 0:
				land = m.path_at(k)
				break
		_want(Vector2(land.x - at.x, land.z - at.z).length() < 0.5, "the lob comes down at %s, wanted %s" % [land, at])
		await _till(func() -> bool: return not t.hit.is_empty() or t.phase != "live", 300)
		_want(not t.hit.is_empty() and t.hit.over, "and it can be smashed from there: %s" % [t._say.text])
		if at.x < 0: await snap("place_hit")

## Only these lessons, picked from the list: shot drill, or shot drill_saves.
func drill(names := ["RULO", "READ THE FENCE", "DROP SHOT", "CHIQUITA"]) -> void:
	_game()
	app.menu.show_page("main")
	await _frames(5)
	for nm: String in names:
		var i := 0
		while Tutor.LESSONS[i].t != nm: i += 1
		app.menu.tutorial.emit(i)
		await _frames(5)
		var t: Tutor = app.find_children("*", "Tutor", true, false)[0]
		var m := t.m
		var st := {"run": []}
		Net.local_input = func() -> int: return t._input_now() if t.phase == "home" else _pupil(t, m, st)
		if t.phase == "place":
			t._phase("home")
		var way := [Vector3(4.5, 0, 1.0), Vector3(5.6, 0, 1.0), Vector3(6.4, 0, 0.5)]
		st.run = way.duplicate()
		var shot := false
		var says := []
		for k in 60 * 60:
			await get_tree().process_frame
			if t.phase == "home":
				st.run = way.duplicate()
			if t._say.text != "" and (says.is_empty() or says[-1] != t._say.text): says.append(t._say.text)
			if not shot and not t.hit.is_empty():
				shot = true
				await snap("drill_%d" % (i + 1))
			if t.n >= int(Tutor.LESSONS[i].n): break
		_want(t.n >= int(Tutor.LESSONS[i].n), "%s: %d good, %s" % [nm, t.n, says])

## Compares the heat map on the screen, pixel by pixel on a grid over the court, with what MatchSim says for a smash from there.
func _heat_ok(from: Vector2, what: String) -> void:
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	var big := Vector2(im.get_size()) / get_viewport().get_visible_rect().size
	var good := 0
	var all := 0
	var lit := 0
	for ix in 30:
		for iy in 16:
			var to := Vector2(-4.35 + 0.3 * ix, 4.3 + 0.3 * iy)
			var win: bool = MatchSim.kick_keeps(from.x, from.y, to)[1] >= 0
			if [Vector2(0.2, 0), Vector2(-0.2, 0), Vector2(0, 0.2), Vector2(0, -0.2)].any(func(o: Vector2) -> bool: return (MatchSim.kick_keeps(from.x, from.y, to + o)[1] >= 0) != win):
				continue                       # right at an edge
			var px := im.get_pixelv(Vector2i(app.view.cam.unproject_position(Vector3(to.x, 0.013, -to.y)) * big))
			all += 1
			lit += int(win)
			good += int((px.g > px.b + 0.25) == win)
	_want(app.view.fx.heat.visible and lit > 15 and good > all * 0.93, "%s: the picture is right for %.1f m from the net, %.1f to the right: %d of %d spots, %d bright" % [what, from.x, from.y, good, all, lit])

## The kick smash lessons: the heat map follows the pupil on every step, also while walking, and aiming into it passes.
func drill_kick() -> void:
	await drill(["KICK SMASH", "THE X3 CHALLENGE", "WHICH SMASH"])
	var t: Tutor = app.find_children("*", "Tutor", true, false)[0]
	app.menu.tutorial.emit(Tutor.LESSONS.find_custom(func(l: Dictionary) -> bool: return l.t == "KICK SMASH"))
	await _frames(3)
	t = app.find_children("*", "Tutor", true, false)[0]
	# real lobs, to three places: when the ball is struck the map is the one for right there, and stays until it lands
	Net.local_input = func() -> int: return t._input_now() if t.phase == "home" else _pupil(t, t.m, {"run": []})
	for k in 3:
		t._phase("home")
		await _till(func() -> bool: return t.phase == "live" and t.hit.is_empty(), 900)
		await _till(func() -> bool: return not t.hit.is_empty(), 900)
		var struck := Vector2(t.hit.p.z, t.hit.p.x)
		await _frames(6)
		_want(app.view.aim_from.distance_to(struck) < 0.15, "a real smash: the map is for %s, struck at %s" % [app.view.aim_from, struck])
		await _heat_ok(struck, "in the air")
		await _till(func() -> bool: return t.phase != "live" and t.phase != "watch", 900)
	t._put(0, Vector3(0, 0, 1.6))
	var shot := 0
	var walk := [Vector2.ZERO]
	Net.local_input = func() -> int: return Inp.pack(walk[0], Vector2(0, 0.8), 0)
	for dir: Vector2 in [Vector2.ZERO, Vector2(-1, 0.5), Vector2(0, 1), Vector2(1, 0), Vector2(1, 0.3), Vector2(0, -1), Vector2(-1, -0.4)]:
		walk[0] = dir
		for part in 2:
			for k in 22:                  # on his own feet, the lesson only waits
				t._phase("place")
				await get_tree().process_frame
			var q: Vector3 = t.m.pl[0].p
			var at := Vector2(clampf(q.z - 0.3, 0.8, 9.0), q.x + 0.28)
			_want(app.view.aim_from.distance_to(at) < 0.35, "right behind him while he walks: %s for %s" % [app.view.aim_from, at])
			await _heat_ok(app.view.aim_from, "tutorial")
		shot += 1
		await snap("heat_%d" % shot)

## The heat map in the shot lab, with real clicks: it is right before the first shot, after shots, and for a spot chosen while the ball still flies. And perfect shots do what it says.
func lab_heat() -> void:
	_game()
	app.menu.show_page("main")
	await _frames(20)
	await _click("Shot lab")
	await _frames(20)
	var l: Lab = app.find_children("*", "Lab", true, false)[0]
	l._quality = 1.0
	var n := 0
	var right := [0, 0, 0, 0]
	for g: Vector3 in [Vector3(-2.2, 0, 5.4), Vector3(2.4, 0, 2.0), Vector3(0, 0, 8.0), Vector3(-3.6, 0, 3.4), Vector3(3.4, 0, 7.0)]:
		if n > 0:
			l.fire()
			await _frames(12)                # clicked while the last ball is still up there
		for down: bool in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = down
			e.position = get_viewport().get_screen_transform() * app.view.cam.unproject_position(g)
			e.global_position = e.position
			Input.parse_input_event(e)
			await _frames(3)
		_want(Vector2(l._from.x - g.x, l._from.z - g.z).length() < 0.4, "the click moved it to %s" % l._from)
		await _heat_ok(Vector2(l._from.z, l._from.x), "lab")
		await _till(func() -> bool: return l.phase == "idle", 700)
		await _frames(40)
		await _heat_ok(Vector2(l._from.z, l._from.x), "lab, player there")
		n += 1
		await snap("lab_heat_%d" % n)
		for k in 60:                         # perfect ones all over the map
			l._to = Vector3(-4.4 + 8.8 * fmod(k * 0.618, 1.0), 0, -(4.3 + 4.8 * fmod(k * 0.7549, 1.0)))
			l.fire()
			var b := l.m.ball
			var y := Shots.back(b.p, b.v, b.s, b.kick)
			var won := y >= Shots.OUT and not Shots.over_back or y > T.JUMP_TOP and y < Shots.OUT
			var says: bool = MatchSim.kick_keeps(l._from.z, l._from.x, Vector2(l._to.x, -l._to.z))[1] >= 0
			right[(0 if says else 2) + int(won != says)] += 1
			l._phase("idle")
			l._hold()
			if k % 10 == 0: await get_tree().process_frame
	print("    bright and won %d, bright and lost %d, dark and lost %d, dark and won %d" % right)
	_want(right[0] > 60 and right[1] < right[0] * 0.1 and right[3] < right[2] * 0.08, "the shots do what the map says")

## The x4 challenge: aimed too deep, too short and too wide it says so, aimed right it counts.
func drill_x4() -> void:
	_game()
	var i := 0
	while Tutor.LESSONS[i].t != "THE X4 CHALLENGE": i += 1
	app.menu.tutorial.emit(i)
	await _frames(5)
	var t: Tutor = app.find_children("*", "Tutor", true, false)[0]
	var o := {"aim": Vector2(0, 0.16), "hold": 56}
	Net.local_input = func() -> int:
		if t.phase == "home":
			return t._input_now()
		var p := _pupil(t, t.m, {"run": []})
		var best := t.m.best_contact(0, 90)
		return Inp.pack(Vector2.ZERO, o.aim, Inp.btn(p) if best <= T.LEAD + o.hold else 0)
	for c: Array in [[Vector2(0, 0.6), 56, "deep"], [Vector2(0, 0.44), 56, "deep"], [Vector2(0, 0.16), 10, "prepared"], [Vector2(0, 0.16), 56, ""], [Vector2(0.1, 0.24), 56, ""]]:
		o.aim = c[0]
		o.hold = c[1]
		var had := t.n
		await _till(func() -> bool: return t.phase == "feed", 900)
		await _till(func() -> bool: return t.phase == "live", 900)
		if had == 0 and c[2] == "":
			await _till(func() -> bool: return t.m.pl[0].st == Pl.CHARGE and t.m.pl[0].t > 15, 300)
			await snap("x4_aim")
		await _till(func() -> bool: return t.phase == "watch", 900)
		_want(t.n == had + int(c[2] == "") and (c[2] == "" or c[2] in t._say.text), "aim %s hold %d: %s" % [c[0], c[1], t._say.text])
		if had == 0 and c[2] == "":
			await _frames(6)
			await snap("x4_out")

func drill_end() -> void:
	await drill(["THE JUMP CHALLENGE", "BANDEJA AND VIBORA", "DROP SHOT", "CHIQUITA"])

func drill_quality() -> void:
	await drill(["WATCH THE BALL", "PREPARE", "STAND RIGHT", "THE LOB", "VOLLEY"])

func drill_defend() -> void:
	await drill(["BAJADA", "BLOCK A SMASH", "LOB YOUR WAY OUT", "PUNISH A POOR SMASH"])

func drill_push() -> void:
	await drill(["PUSH IT BACK", "CHIQUITA", "STAND RIGHT", "VOLLEY", "BLOCK A SMASH"])

func drill_fence() -> void:
	await drill(["READ THE FENCE"])

func drill_notes() -> void:
	await drill(["ONE PRESS ONLY", "RUN FIRST, THEN HOLD", "STAND STILL AS THEY HIT", "HIGH AND LOW BALLS", "TAKE LOBS EARLY"])

func drill_saves() -> void:
	await drill(["EXIT SAVE", "SAVE FROM THEIR HALF"])

func lab() -> void:
	Lab.file = "res://build/lab_test.cfg"      # not the player's own
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Lab.file))
	_game()
	app.menu.show_page("main")
	await _frames(20)
	await snap("menu_main")
	app.menu.show_page("lessons")
	await _frames(20)
	await snap("lessons")
	app.menu.show_page("main")
	await _frames(20)
	await _click("Shot lab")
	await _frames(20)
	var l: Lab = app.find_children("*", "Lab", true, false)[0]
	T.tune.kick_h0 = 2.0
	# real clicks on the court choose the two spots
	for g: Vector3 in [Vector3(-1.5, 0, 1.1), Vector3(-2.0, 0, -6.0)]:
		await _frames(60)
		for down: bool in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = down
			e.position = get_viewport().get_screen_transform() * app.view.cam.unproject_position(g)
			e.global_position = e.position
			Input.parse_input_event(e)
			await _frames(3)
	print("    from ", l._from, " to ", l._to)
	_want(l._from.distance_to(Vector3(-1.5, T.Y_OVER, 1.1)) < 0.3 and l._to.distance_to(Vector3(-2.0, 0, -6.0)) < 0.4, "a click on either half sets the spot")
	await _frames(20)
	await snap("lab_idle")
	for c: Array in [[0.5, Vector3(-2, 0, -6)], [0.66, Vector3(0.5, 0, -7)], [0.8, Vector3(3, 0, -5)], [1.0, Vector3(-1.4, 0, -1.8)], [1.0, Vector3(4.5, 0, -7)]]:
		l._quality = c[0]
		l._to = c[1]
		await _frames(2)
		l.fire()
		var b := l.m.ball
		var d := Shots.lands(b.p, b.v, b.s)
		_want(l.m.last_kind == T.K.KICK and is_equal_approx(l.hit.get("grade", c[0]) + l.hit.get("cost", 0.0), c[0]), "a kick smash of %d%%" % (c[0] * 100))
		await _till(func() -> bool: return l._landed, 200)
		_want(Vector2(d.x - c[1].x, d.z - c[1].z).length() < 0.15, "lands on the spot: %s for %s" % [d, c[1]])
		await _frames(15)
		print("    kick: ", l._say.text)
		if c[0] == 0.66: await snap("lab")
		await _till(func() -> bool: return l.phase == "idle", 700)
		_want(l.phase == "idle", "ready for the next one")
	T.tune.kick_h0 = T.TUNE.kick_h0[1]
	# at an angle into its zone
	l._from = Vector3(0, T.Y_OVER, 4.0)
	l._to = Vector3(-3.0, 0, -6.8)
	l._quality = 0.95
	l.fire()
	await _till(func() -> bool: return l._landed, 200)
	await _frames(15)
	print("    at an angle: ", l._say.text)
	await snap("lab_side")
	await _till(func() -> bool: return l.phase == "idle", 700)
	l._open(1)
	for q: float in [0.0, 0.5, 1.0]:
		l._quality = q
		l.fire()
		await _frames(30)
		print("    lob: ", l._say.text)
		await _till(func() -> bool: return l.phase == "home", 700)
	await snap("lab_lob")
	# a real mouse on the panel: it moves the slider and never swings the racket
	await _till(func() -> bool: return l.phase == "live", 400)
	var s: HSlider = l._box.find_children("*", "HSlider", true, false)[0]
	var was: float = T.tune.lob_t0
	for b: Button in l._box.find_children("*", "Button", true, false):
		_want(b.focus_mode == Control.FOCUS_NONE, "no focus on " + b.text)
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = get_viewport().get_screen_transform() * (s.global_position + s.size * Vector2(0.2, 0.5))
		e.global_position = e.position
		Input.parse_input_event(e)
		await _frames(4)
	_want(T.tune.lob_t0 != was, "the slider moved: %.2f to %.2f" % [was, T.tune.lob_t0])
	T.tune.lob_t0 = 2.9
	Net.leave()
	await _frames(5)
	_want(T.tune == T.defaults(), "nothing leaks out of the lab")

## Every trail colour on a ball coming in, by day and by night.
func trails() -> void:
	var o := Image.create(2400, 760, false, Image.FORMAT_RGB8)
	for i in 8:
		_game()
		var m := _scene({"btn": 0, "to": Vector3(0.7, 0, 5.2), "from": Vector3(-1, 1, -7), "at": Vector3(1.6, 0, 8.6), "pace": 14.0})
		await _frames(3)
		app.view.fx.trail_col = MatchView.TRAIL.values()[i / 2]
		app.view.fx.trail_pow = 0.35
		await _till(func() -> bool: return m.ball.p.z > 1.0, 200)
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		o.blit_rect(im, Rect2i(660, 330, 600, 380), Vector2i(i / 2 * 600, i % 2 * 380))
	o.save_png("res://shots/trails.png")

## Outside on their half, close to the net: the aim reaches the net, and a perfect flat goes into it.
func netkill() -> void:
	_game()
	var m := _scene({"btn": 0, "to": Vector3(0, 0, 5), "at": Vector3(6.2, 0, -0.9)})
	m.pl[0].p = Vector3(6.2, 0, -0.9)
	m.bounces = 1
	m.crossed = false
	m.exited = 1
	m.ball.p = Vector3(6.9, 1.6, -1.9)
	m.ball.v = Vector3(0, 2.5, 0.35)
	m.ball.s = Vector3.ZERO
	m.traj += 1
	var o := {"on": false}
	Net.local_input = func() -> int:
		var best := m.best_contact(0, 90)
		if m.last_team == 0 or best < 0: return Inp.pack(Vector2.ZERO, Vector2(0.4, 0.02), 0)
		o.on = best > T.LEAD
		return Inp.pack(Vector2.ZERO, Vector2(0.4, 0.02), Inp.FLAT if o.on else 0)
	await _till(func() -> bool: return m.pl[0].st == Pl.CHARGE and m.pl[0].t > 6, 120)
	_want(app.view.controls.to_net, "the aim may go to the net")
	await snap("netkill_aim")
	await _till(func() -> bool: return m.last_team == 0, 120)
	_want(m.last_kind == T.K.SAVE, "an exit save")
	await _till(func() -> bool: return m.ph != MatchSim.Ph.RALLY, 300)
	_want(m.winner == 0, "and the point is won")
	await snap("netkill_done")

## How to play page by page, and what comes when joining fails.
func pages() -> void:
	_game()
	for t: String in Menu.HOW:
		app.menu._tab = t
		app.menu.show_page("how")
		await _frames(30)
		await snap("how_" + t.to_lower())
	app.menu._tab = "Basics"
	Net.closed.emit("Could not enter the room. Check your internet, or ask for the latest zip.")
	await _frames(30)
	_want(app.menu.page == "trouble", "a failed join offers the report")
	await snap("trouble")
	var was := DisplayServer.clipboard_get()
	app.menu.show_page("report")
	await _till(func() -> bool: return FileAccess.file_exists(Menu.REPORT) and DisplayServer.clipboard_get().contains("END OF REPORT"), 1500)
	await _frames(20)
	await snap("report")
	print("WALK report ", DisplayServer.clipboard_get().length(), " letters")
	DisplayServer.clipboard_set(was)

## The controls window and the counters.
func keys() -> void:
	Opt.show_keys = true
	Opt.show_fps = true
	_game()
	app.menu.show_page("")
	Net.solo(true)
	Net.start_match()
	await _frames(200)
	await snap("keys")
	app.view.controls.pad = true
	await _frames(5)
	await snap("keys_pad")

## Asking for a seat and giving one: what the bench, the court and the host see.
func seats() -> void:
	_game()
	var folk := {0: {"name": "Yasser", "char": 0, "ping": 0, "kind": "host"}, 1: {"name": "Omar", "char": 1, "ping": 22, "kind": "direct"}, 2: {"name": "Karim", "char": 4, "ping": 74, "kind": "direct"},
		3: {"name": "Hana", "char": 7, "ping": 81, "kind": "relay"}, 4: {"name": "Tarek", "char": 5, "ping": 25, "kind": "direct"}, 5: {"name": "Lina", "char": 6, "ping": 31, "kind": "direct"}}
	Net.players = folk
	Net.my_id = 0
	Net.seats = [0, 1, 2, 3]
	Net.queue = [4, 5]
	Net.mode = "host"
	Net.set_process(false)
	app.menu.show_page("lobby")
	await _frames(40)
	app.menu._place(0, 0)
	await _frames(20)
	await snap("seats_lobby")
	app.menu._place(-1, 4)
	_want(Net.seats == [4, 1, 2, 3] and Net.queue == [0, 5], "two clicks swap bench and seat: %s" % [Net.seats])
	Net.move(0, 0)
	Net.start_match()
	Net.set_process(true)
	await _frames(20)
	Net.raise_hand(true, 4)
	await _frames(20)
	await snap("seats_asked")
	app.menu.show_page("pause")
	await _frames(20)
	await snap("seats_pause")
	app.menu.show_page("")
	var e := InputEventKey.new()
	e.physical_keycode = KEY_H
	e.pressed = true
	Input.parse_input_event(e)
	await _frames(4)
	_want(Net.swaps == {0: 4} or Net.seats[0] == 4, "H gives the seat away: %s %s" % [Net.swaps, Net.seats])
	await _frames(100)
	_want(Net.seats[0] == 4 and Net.roll.seat == -1 and app.view._seat == -1, "and it happens before the serve")
	await snap("seats_out")
	Net.raise_hand(true)
	Net.give_seat(2, 0, 2)
	Net.roll.sim.ph = MatchSim.Ph.RESET
	Net.roll.sim.pt = 0
	await _frames(60)
	_want(Net.roll.seat == 2 and app.view.side == -1.0 and app.view.controls.side == -1.0, "back in on the other side, seen from there")
	await snap("seats_in")

## The jump at the net: the footprints, a forehand and a backhand as film strips, and the lesson.
func jump() -> void:
	for sd: Array in [["fh", -0.3, Inp.FLAT], ["bh", 0.35, Inp.FLAT], ["side", -0.3, Inp.FLAT], ["side_bh", 0.35, Inp.FLAT]]:
		var m := _scene({"btn": 0, "from": Vector3(0, 2.7, -2.6), "to": Vector3(0.25, 0, 5.8), "pace": 28.0, "clr": 0.1, "top": 11.0, "kick": -0.05 if sd[0].begins_with("side") else -0.12, "fk": T.K.KICK, "at": Vector3(0.3, 0, 1.6)})
		Net.local_input = func() -> int:
			var js := m.jump_spot(0)
			if js[0] < 0: return Inp.none()
			var d := Vector3(js[3].x + sd[1], 0, 0.7) - m.pl[0].p
			return Inp.pack(Vector2(d.x, d.z) * 4.0 if d.length() > 0.08 else Vector2.ZERO, Vector2(0.2, 0.6), sd[2] if m.bounces == 1 and js[0] > T.LEAD + 1 and js[0] < T.LEAD + 14 else 0)
		if sd[0] == "fh":
			await _till(func() -> bool: return m.bounces == 1 and m.jump_spot(0)[0] >= 0 and m.jump_spot(0)[0] < 34, 400)
			await snap("jump_wait")
		await _till(func() -> bool: return m.pl[0].st == Pl.SWING, 400)
		await _strip("strip_jump_" + sd[0], func(c: Camera3D) -> void:
			var p := m.pl[0].p
			c.look_at_from_position(p + Vector3(2.2, 1.6, -4.2), p + Vector3(0, 1.8, 0)), 16, 2)

## The new serves: the arc on its way, let go, and what the ball does.
func serves() -> void:
	_game()
	Net.solo(false)
	Net.start_match()
	for o: Array in [["flat", Inp.FLAT], ["spin", Inp.TOP], ["slice", Inp.SLICE]]:
		await _frames(30)
		var m := Net.roll.sim
		m.srv_team = 0
		m.faults = 0
		m._spots(true)
		m._go(MatchSim.Ph.SERVE)
		Net.local_input = func() -> int:
			return Inp.pack(Vector2.ZERO, Vector2(-0.6, 0.55), o[1] if m.ph == MatchSim.Ph.SERVE and m.pt > 20 or m.ph == MatchSim.Ph.TOSS and m.pt + 1 < T.SERVE_AT else 0)
		for at: int in [14, 33]:
			await _till(func() -> bool: return m.ph == MatchSim.Ph.TOSS and m.pt >= at, 200)
			await snap("serve_%s_%d" % [o[0], at])
		await _till(func() -> bool: return m.ph == MatchSim.Ph.RALLY and m.bounces == 1, 200)
		await _frames(4)
		await snap("serve_%s_in" % o[0])

func drill_jump() -> void:
	await drill(["JUMP AT THE NET", "THE JUMP CHALLENGE", "THE SIDEWAYS TAP"])

func drill_prep() -> void:
	await drill(["WATCH THE BALL", "PREPARE", "STAND RIGHT", "VOLLEY", "THE LOB", "BANDEJA AND VIBORA"])

func drill_net() -> void:
	await drill(["FLAT SMASH", "KICK SMASH", "RULO"])

func drill_base() -> void:
	await drill(["AIM", "SLICE", "OFF THE GLASS", "BLOCK"])

## A kick smash that flies home far over everybody: the faint line under it.
func high() -> void:
	var m := _scene({"btn": 0, "from": Vector3(0, 2.7, -2.6), "to": Vector3(0.25, 0, 6.4), "pace": 28.0, "clr": 0.1, "top": 11.0, "kick": 0.5, "fk": T.K.KICK, "at": Vector3(0.3, 0, 3.6)})
	await _till(func() -> bool: return m.bounces == 1 and m.ball.p.z < 7.0 and m.ball.v.z < 0.0, 400)
	await snap("high_a")
	var held := [true]                      # a racket held up, and let go under it: a jump at what nobody reaches
	Net.local_input = func() -> int: return Inp.pack(Vector2.ZERO, Vector2(0, 0.6), Inp.FLAT if held[0] else 0)
	await _till(func() -> bool: return m.ball.p.z < m.pl[0].p.z + 1.0, 400)
	held[0] = false
	for k in [["up", 9], ["top", 7], ["down", 10]]:
		await _frames(k[1])
		await snap("high_%s" % k[0])
	await _till(func() -> bool: return m.ball.p.z < 2.0, 400)
	await snap("high_b")

func drill_serve() -> void:
	await drill(["THE SERVE", "SPIN SERVE", "SLICE SERVE", "RETURN A SLICE SERVE"])

## The same moment in every setting, to compare pictures after a change to the graphics: LOOK=name QUALITY=0..2
func look() -> void:
	var tag := OS.get_environment("LOOK")
	_game(int(OS.get_environment("QUALITY")))
	for time: String in ["sunset", "night"]:
		_scene({"btn": 0, "to": Vector3(0.7, 0, 5.2), "at": Vector3(0, 0, 8.6), "opp": Vector3(-2, 0, -4), "opp2": Vector3(2, 0, -7), "pace": 12.0})
		app.arena.set_time(time)
		await _frames(40)
		Net.roll.paused = true
		await _frames(30)
		await snap("look_%s_%s" % [tag, time])
		app.view.set_process(false)
		cam(Vector3(-11.5, 3.2, 9.0), Vector3(1, 1.0, -2), 50.0)
		await _frames(10)
		await snap("look_%s_%s_side" % [tag, time])
		get_child(get_child_count() - 1).free()
		app.view.set_process(true)

## What a match looks like while it waits for a lost player, and when it goes on.
func waiting() -> void:
	_game()
	_scene({"btn": 0, "to": Vector3(0.7, 0, 5.2), "at": Vector3(0, 0, 8.6), "opp": Vector3(-2, 0, -4), "opp2": Vector3(2, 0, -7), "pace": 12.0})
	await _frames(40)
	Net.away = ["Omar"]
	Net.roll.sim.hold()
	await _frames(70)
	_want(Net.roll.sim.pt < 0, "the match waits")
	await snap("waiting_1")
	Net.away = []
	Net.roll.release()
	await _frames(25)
	await snap("waiting_2")
	await _frames(90)
	_want(Net.roll.sim.ph != MatchSim.Ph.RESET, "and goes on")
