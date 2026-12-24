extends Node3D
## Screenshots and animation strips.  Run with --fixed-fps 60 so every frame is one tick.
##   -- shot <name> ...      names: every function below without a leading underscore

const S := preload("res://tests/t_shots.gd")
var app: Node3D

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute("res://shots")
	get_window().size = Vector2i(1920, 1080)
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
	for i in 8:
		fs.append(Fruit.make(i))
		add_child(fs[i])
	for k in 50:
		for i in 8:
			var d := Fruit.still(Vector3((i - 3.5) * 1.18, 0, 0), 0.0)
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
	Sfx.volumes(0, 0, 0)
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

const X4 := {"btn": Inp.FLAT, "to": Vector3(0.3, 0, 4.6), "at": Vector3(0, 0, 2.8), "pace": 6.0, "clr": 3.0, "aim": Vector2(0, 0.28), "opp": Vector3(-2.2, 0, -6.5), "opp2": Vector3(2.4, 0, -6)}
const SAVE := {"wait": "exit", "btn": Inp.TOP, "from": Vector3(-1, 2.8, -2.6), "fk": T.K.KICK, "to": Vector3(1.8, 0, 5.0), "pace": 18.0, "clr": 0.1, "top": 10.0, "kick": 0.4,
	"at": Vector3(3.2, 0, 5.5), "run": [Vector3(4.4, 0, 1.4), Vector3(5.6, 0, 1.4), Vector3(7.6, 0, 5.0)], "hold": 30, "aim": Vector2(0, 0.6), "opp": Vector3(-2.0, 0, -3), "opp2": Vector3(2.4, 0, -3)}

func smash() -> void:
	var m := _scene(X4.duplicate(true))
	await _till(func() -> bool: return m.pl[0].st == Pl.CHARGE and m.pl[0].charge > 0.8)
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
		var k: int = app.view.contact_in(m, 0)
		return k >= 0 and k < lead or m.pl[0].st == Pl.SWING)
	app.hud.process_mode = Node.PROCESS_MODE_DISABLED
	app.hud.hide()
	Opt.ring = false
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
