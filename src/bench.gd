extends Node3D
## Frame-rate benchmark: a bot match through the real match view at 1080p.  -- bench [0|1|2] [seconds]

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
	Net.local_input = func() -> int: return Bot.think(Net.roll.sim, 0) if Net.roll else Inp.none()
	Net.solo(false)
	Net.start_match()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)

func _process(dt: float) -> void:
	t += dt
	var now := Time.get_ticks_usec()
	if t > 5.0:
		ms.append((now - last) / 1000.0)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid())
	last = now
	if t > secs + 5.0:
		var s := 0.0
		for x in ms: s += x
		ms.sort()
		print("BENCH quality=%d %dx%d frames=%d avg=%.1f fps  1%%low=%.1f fps  worst=%.1f ms  gpu=%.2f ms  render_cpu=%.2f ms  draws=%d  tris=%d  dev=%s" % [q, get_window().size.x, get_window().size.y, ms.size(),
			1000.0 * ms.size() / s, 1000.0 / ms[int(ms.size() * 0.99)], ms[-1], gpu / ms.size(), cpu / ms.size(),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_video_adapter_name()])
		get_tree().quit()
