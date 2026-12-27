extends Node3D
## Frame-rate benchmark at 1080p: title page, then a bot match through the real match view.
##   -- bench [0|1|2] [seconds] [what.property=value ...] [vs what.property=value ... [vs ...]]
## seconds = 0 plays one whole match instead, saves user://demo.png and prints the final score.
## what = env, sun, floods, probe, crowd, venue, fruits, win, rs (see _rs) or part of a node's name in the arena.
## Each "vs" starts a variant. The match freezes and the picture goes round through the plain one and all variants, a slice of
## a second each, so every GPU time is of the same frame and other programs on the GPU slow all of them down alike.

const TITLE := 3.0                   # seconds on the title page before the match
var t := -TITLE
var ms: Array[float] = []
var gpu: Array[float] = []
var secs := 25.0
var q := 2
var cpu := 0.0
var app: Node3D
var last := 0
var pipes := 0
var over: Array = [[]]               # per variant: [object, property, normal value, bench value]
var at := 0                          # the variant on screen
var skip := 0
var side: Array = [[]]
var slice := 0.0

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	q = int(a[1]) if a.size() > 1 else 2
	secs = float(a[2]) if a.size() > 2 else 25.0
	get_window().mode = Window.MODE_WINDOWED
	get_window().borderless = true
	get_window().size = Vector2i(1920, 1080)
	get_window().position = Vector2i.ZERO
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Opt.quality = q
	Opt.graphics(get_window(), q)
	Sfx.volumes(0, 0, 0, 0)
	app = get_parent()
	app.build()
	app.menu.show_page("main")
	for kv: String in a.slice(3):
		if kv == "vs":
			over.append([])
			side.append([])
			continue
		var p := kv.split("=")
		var w := p[0].split(".")
		for o: Object in _find(w[0]):
			over[-1].append([o, w[1], _rs(w[1], null) if w[0] == "rs" else o.get(w[1]), str_to_var(p[1])])
	_swap(0, true)
	Net.local_input = func() -> int: return Bot.think(Net.roll.sim, 0) if Net.roll else Inp.none()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	last = Time.get_ticks_usec()
	await RenderingServer.frame_post_draw
	print("LOAD first frame %d ms after the start" % Time.get_ticks_msec())

func _find(w: String) -> Array:
	var ar: Arena = app.arena
	match w:
		"env": return [ar.env]
		"sun": return [ar.sun]
		"floods": return ar.floods
		"venue": return ar.find_children("Venue*", "MeshInstance3D", true, false)
		"fruits": return app.view.fruits.filter(func(f: Fruit) -> bool: return f != null)
		"probe": return [ar._probe]
		"crowd": return ar._crowd
		"win": return [get_window()]
		"rs": return [self]
	return ar.find_children("*" + w + "*", "GeometryInstance3D", true, false)

## Renderer-wide settings have no getter, so the normal value is read back from the preset: null asks for it.
func _rs(k: String, v: Variant) -> Variant:
	match k:
		"dir_atlas":
			if v == null: return [2048, 3072, 4096][q]
			RenderingServer.directional_shadow_atlas_set_size(v, true)
		"dir_soft":
			if v == null: return [1, 2, 2][q]
			RenderingServer.directional_soft_shadow_filter_set_quality(v)
		"pos_soft":
			if v == null: return [0, 2, 2][q]
			RenderingServer.positional_soft_shadow_filter_set_quality(v)
		"glow_bicubic":
			if v == null: return true
			RenderingServer.environment_glow_set_use_bicubic_upscale(v)
		"ssao":
			if v == null: return 2
			RenderingServer.environment_set_ssao_quality(v, true, 0.5, 2, 50.0, 300.0)
	return v

func _swap(i: int, v: bool) -> void:
	for e: Array in over[i]:
		if e[0] == self: _rs(e[1], e[3] if v else e[2])
		else: e[0].set(e[1], e[3] if v else e[2])

func _process(dt: float) -> void:
	var now := Time.get_ticks_usec()
	var took := (now - last) / 1000.0
	last = now
	var n := 0
	for k in [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]:
		n += int(Performance.get_monitor(k))
	if took > 25.0:
		print("HITCH %.0f ms at %.1f s, %s, %d pipelines compiled" % [took, t, "tick %d ph %d replay %s" % [Net.roll.sim.tick, Net.roll.sim.ph, app.view.in_replay] if Net.roll else "title page", n - pipes])
	pipes = n
	if t < 0.0 and t + dt >= 0.0:
		Net.solo(false)
		if secs == 0.0:
			Net.cfg.games = 1
		Net.start_match()
	t += dt
	if t > 5.0:
		var g := RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
		ms.append(took)
		gpu.append(g)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid())
		if over.size() > 1:
			Net.roll.paused = true
			app.view.set_process(false)
			slice += dt
			if skip > 0: skip -= 1
			else: side[at].append(g)
			if slice > 0.35 and side[at].size() > 0 and skip == 0:
				if at > 0: _swap(at, false)
				at = (at + 1) % over.size()
				if at > 0: _swap(at, true)
				slice = 0.0
				skip = 5                   # frames until the measured time is the new setting's
	if secs == 0.0:
		if (Net.roll == null or Net.roll.sim.ph != MatchSim.Ph.OVER) and t < 600.0:
			return
		print("MATCH ", "finished" if t < 600.0 else "STUCK", " games ", Net.roll.sim.games if Net.roll else [], " after %.0f s" % t)
	if t > secs + 5.0:
		set_process(false)
		var s := 0.0
		for x in ms: s += x
		var g := 0.0
		for x in gpu: g += x
		ms.sort()
		gpu.sort()
		print("BENCH quality=%d %dx%d frames=%d avg=%.1f fps  1%%low=%.1f fps  worst=%.1f ms  gpu=%.2f ms (median %.2f, best tenth %.2f)  render_cpu=%.2f ms  draws=%d  tris=%d  video=%d MB (textures %d)  dev=%s" % [q, get_window().size.x, get_window().size.y, ms.size(),
			1000.0 * ms.size() / s, 1000.0 / ms[int(ms.size() * 0.99)], ms[-1], g / gpu.size(), gpu[gpu.size() / 2], gpu[gpu.size() / 10], cpu / ms.size(),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) >> 20, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) >> 20, RenderingServer.get_video_adapter_name()])
		var says := " ".join(OS.get_cmdline_user_args().slice(3)).split("vs")
		for i in over.size() if over.size() > 1 else 0:
			side[i].sort()
			print("VS %6.2f ms  %s  (%d frames)" % [side[i][side[i].size() / 2], says[i].strip_edges() if i or says[0].strip_edges() else "as it is", side[i].size()])
		if secs == 0.0:                    # after the numbers: reading the picture back and packing the PNG takes a third of a second
			get_viewport().get_texture().get_image().save_png("user://demo.png")
		get_tree().quit()
