extends Node3D
## Frame-rate benchmark: a bot match through the real match view at 1080p.  -- bench [0|1|2] [seconds] [env_property=0 ...]
## seconds = 0 plays one whole match instead, saves user://demo.png and prints the final score.

var t := 0.0
var ms: Array[float] = []
var secs := 25.0
var q := 2
var gpu := 0.0
var cpu := 0.0
var app: Node3D
var last := 0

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
	Sfx.volumes(0, 0, 0)
	app = get_parent()
	app.build()
	for kv: String in a.slice(3):
		var p := kv.split("=")
		if p[0] == "msaa": get_window().msaa_3d = int(p[1]) as Viewport.MSAA
		elif p[0] == "halfgi": RenderingServer.gi_set_use_half_resolution(true)
		elif p[0] == "dirsoft": RenderingServer.directional_soft_shadow_filter_set_quality(int(p[1]) as RenderingServer.ShadowQuality)
		elif p[0] == "floods":
			for l: SpotLight3D in app.arena.floods: l.shadow_enabled = false
		elif p[0] == "hide":
			for m: Node in app.arena.find_children("*" + p[1] + "*", "GeometryInstance3D", true, false): m.visible = false
		elif p[0] == "crowdshadow":
			for m: MultiMeshInstance3D in app.arena._crowd: m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else: app.arena.env.set(p[0], float(p[1]) if "." in p[1] else int(p[1]) != 0)
	Net.local_input = func() -> int: return Bot.think(Net.roll.sim, 0) if Net.roll else Inp.none()
	Net.solo(false)
	if secs == 0.0:
		Net.cfg.games = 1
	Net.start_match()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)

func _process(dt: float) -> void:
	t += dt
	var now := Time.get_ticks_usec()
	if t > 5.0:
		ms.append((now - last) / 1000.0)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid())
		if now - last > 25000:
			print("HITCH %.0f ms at %.1f s, tick %d ph %d replay %s" % [(now - last) / 1000.0, t, Net.roll.sim.tick, Net.roll.sim.ph, app.view.in_replay])
	last = now
	if secs == 0.0:
		if t > 20.0 and t - dt <= 20.0:
			get_viewport().get_texture().get_image().save_png("user://demo.png")
		if (Net.roll == null or Net.roll.sim.ph != MatchSim.Ph.OVER) and t < 600.0:
			return
		print("MATCH ", "finished" if t < 600.0 else "STUCK", " games ", Net.roll.sim.games if Net.roll else [], " after %.0f s" % t)
	if t > secs + 5.0:
		var s := 0.0
		for x in ms: s += x
		ms.sort()
		print("BENCH quality=%d %dx%d frames=%d avg=%.1f fps  1%%low=%.1f fps  worst=%.1f ms  gpu=%.2f ms  render_cpu=%.2f ms  draws=%d  tris=%d  dev=%s" % [q, get_window().size.x, get_window().size.y, ms.size(),
			1000.0 * ms.size() / s, 1000.0 / ms[int(ms.size() * 0.99)], ms[-1], gpu / ms.size(), cpu / ms.size(),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_video_adapter_name()])
		get_tree().quit()
