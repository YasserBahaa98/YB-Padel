extends Node3D
## Entry point and glue: arena, match view, HUD, menus.
## Command line (after --): autotest ... | shot <name> ... | bench [quality] | play (straight into a bot match)

var _tutor: Tutor
var arena: Arena
var view: MatchView
var hud: Hud
var menu: Menu
var _stage: Array[Fruit] = []        # fruits posing behind the menus
var _stage_key := ""
var _keep: Array = []                # models and skins of all fruits, so that no match waits for the disk
var _warm := -1                      # preset whose shaders are compiled
var _cam: Camera3D
var _t := 0.0
var _carded := false
var _greet := 0.0

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0 and a[0] in ["autotest", "shot", "bench"]:
		add_child(load("res://src/%s.gd" % {"autotest": "autotest", "shot": "shots", "bench": "bench"}[a[0]]).new())
		return
	Opt.load_all()
	Opt.apply(get_window())
	build()
	Net.set_me(Opt.name if Opt.name != "" else str(Looks.ch(Opt.char).name), Opt.char)
	menu.show_page("main")
	Sfx.scene(true)
	if a.size() > 0 and a[0] == "play":
		menu._solo(false)

func build() -> void:
	arena = Arena.new()
	add_child(arena)
	arena.set_quality(Opt.quality)
	view = MatchView.new(arena)
	add_child(view)
	_cam = Camera3D.new()
	_cam.fov = 40
	_cam.far = 1400
	add_child(_cam)
	_cam.make_current()
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	layer.add_child(hud)
	hud.bind(view)
	menu = Menu.new()
	layer.add_child(menu)
	menu.quit_game.connect(func() -> void: get_tree().quit())
	menu.options_changed.connect(func() -> void:
		Opt.apply(get_window())
		arena.set_quality(Opt.quality)
		if _warm != Opt.quality and view.roll == null:
			_warm_up())
	menu.tutorial.connect(func(i: int) -> void:
		menu.show_page("")
		if is_instance_valid(_tutor) and _tutor.roll == Net.roll:
			_tutor.pick(i)
			return
		Net.solo(true)
		Net.start_match()
		_tutor = Tutor.new(view, hud, i)
		layer.add_child(_tutor)
		layer.move_child(_tutor, hud.get_index() + 1)      # under the menus
		menu.teaching = true
		_tutor.tree_exited.connect(func() -> void: menu.teaching = false)

		_tutor.done.connect(func() -> void:
			Net.leave()
			menu.show_page("main")))
	menu.lab.connect(func() -> void:
		menu.show_page("")
		Net.solo(true)
		Net.start_match()
		_tutor = Lab.new(view, hud)
		layer.add_child(_tutor)
		layer.move_child(_tutor, hud.get_index() + 1))
	Net.local_input = view.controls.sample
	Net.started.connect(_started)
	Net.ended.connect(_ended)
	Net.closed.connect(func(_r: String) -> void: _ended())
	Net.changed.connect(func() -> void: view.roster())
	Net.note.connect(hud.toast)
	_warm_up()

## Load every fruit and draw it, the effects and a name tag for a few frames, too small to see. That compiles all the
## shaders a match needs behind the title page. Otherwise the first match, hit and smash each freeze on a new PC.
func _warm_up() -> void:
	_warm = Opt.quality
	var all: Array[Node] = []
	for i in Looks.CHARS.size():
		if _keep.size() == i:
			_keep.append([load("res://assets/models/char_%s.glb" % Looks.CHARS[i].id), Looks.skin(Looks.CHARS[i].id)])
		all.append(Fruit.make(i))
		view.add_child(all[-1])
	view.tags[0].text = "▼"
	view.transform = Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0.62, 1.0, 4.7))      # inside the fruit on the title page: particles ignore the scale
	view.show()
	view.fx.warm_up()
	var smash := ColorRect.new()
	smash.material = hud._impact.material
	smash.size = Vector2.ONE
	hud.get_parent().add_child(smash)
	all.append(smash)
	for i in 3:                           # particles only show from the second frame on
		await RenderingServer.frame_post_draw
	for f in all:
		f.queue_free()
	view.transform = Transform3D.IDENTITY
	if view.roll == null:
		view.hide()

func _started() -> void:
	_carded = false
	view.finish()
	view.transform = Transform3D.IDENTITY      # in case the warm-up is still on
	view.begin(Net.roll)
	hud.reset()
	menu.show_page("")
	for f in _stage:
		f.queue_free()
	_stage.clear()
	_stage_key = ""
	Sfx.scene(false)

func _ended() -> void:
	view.finish()
	_cam.make_current()
	Sfx.scene(true)
	arena.set_time("night" if Opt.time == 2 else "sunset")
	if menu.page != "trouble":       # that one says why it closed
		menu.show_page("lobby" if Net.mode in ["host", "client"] else "main")

## On alt-tab the engine lets go of the keys but not of the mouse buttons: a held shot would stay charged until the next click.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		for b: MouseButton in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2]:
			if Input.is_mouse_button_pressed(b):
				var e := InputEventMouseButton.new()
				e.button_index = b
				e.position = get_viewport().get_mouse_position()
				Input.parse_input_event(e)

func _unhandled_input(e: InputEvent) -> void:
	if menu == null:
		return
	var pad: int = e.button_index if e is InputEventJoypadButton and e.pressed else -1
	if view.roll != null and menu.page == "" and (e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_C or pad == JOY_BUTTON_RIGHT_STICK):
		view.next_view()
		hud.toast("Camera: " + MatchView.VIEWS[Opt.view][0])
	elif view.roll != null and Net.mode != "solo" and menu.page == "" and e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_H:
		Net.hand_key()
	elif e is InputEventKey and e.is_action_pressed("ui_cancel") or pad == JOY_BUTTON_START or (pad == JOY_BUTTON_B and menu.page != ""):   # B is a slice during play
		if Net.roll and menu.page == "":
			var picked: bool = menu.teaching and _tutor.single
			if picked:
				menu.lesson = _tutor.at
			menu.show_page("lessons" if picked else "pause")
		elif menu.page != "main" and menu.page != "card":
			menu.back()
		get_viewport().set_input_as_handled()

func _process(dt: float) -> void:
	if menu == null:
		return
	_t += dt
	if Net.roll != null and view.roll != null:
		var paused := menu.page not in ["", "card"]
		view.controls.enabled = not paused
		hud.hush = paused
		if Net.mode == "solo":
			Net.roll.paused = paused
		if Net.roll.sim.ph == MatchSim.Ph.OVER and Net.roll.sim.pt > 110 and not _carded:
			_carded = true
			menu.card(Net.roll.sim, view)
		elif _carded and Net.roll.sim.ph != MatchSim.Ph.OVER:      # the last point is replayed after all
			_carded = false
			if menu.page == "card":
				menu.show_page("")
	elif view.roll != null:                 # left the match from a menu
		_ended_quiet()
	else:
		_stage_menu(dt)

func _ended_quiet() -> void:
	view.finish()
	_cam.make_current()
	Sfx.scene(true)

## Menu backdrop: your fruit up close on the title page, everyone in the room lined up in the lobby.
func _stage_menu(dt: float) -> void:
	var lobby := menu.page in ["lobby", "wait"] and Net.players.size() > 0
	var chars: Array[int] = []
	if lobby:
		for id: int in Net.players:
			chars.append(Opt.char if id == Net.my_id else int(Net.players[id].char))
	else:
		chars.append(Opt.char)
	var key := str(chars)
	if key != _stage_key:
		_stage_key = key
		_greet = 2.4
		for f in _stage:
			f.queue_free()
		_stage.clear()
		for c in chars:
			var f := Fruit.make(c)
			add_child(f)
			_stage.append(f)
			f.bump(2.5)
	_greet -= dt
	var n := _stage.size()
	var eye := Vector3(-0.6 + sin(_t * 0.17) * 0.25, 1.5, 8.3)
	var look := Vector3(-0.75, 1.22, 3.6)
	_cam.fov = UI.fov(48 if lobby else 40, get_viewport().get_visible_rect().size)
	if lobby:
		eye = Vector3(-1.7 + sin(_t * 0.17) * 0.3, 1.9, 9.6)
		look = Vector3(-2.0, 1.15, 2.6)
	_cam.look_at_from_position(eye, look)
	for i in n:
		var at := Vector3(0.62, 0, 4.7)
		if lobby:                          # front row of three, the rest behind in the gaps
			at = Vector3(-1.15 + i * 1.3, 0, 4.4) if i < 3 else Vector3(-1.95 + (i - 3) * 1.45, 0, 2.7)
		var d := Fruit.still(at, -0.18)
		d.look = eye
		if _greet > 0.0 and not lobby:
			d.emote = [2, 1, 5, 7, 4, 6, 1, 3][chars[i] % 8]
			d.emote_t = _greet * 54.0
		_stage[i].drive(d, dt)
