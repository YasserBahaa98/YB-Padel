class_name Opt
## Player settings, saved to user://settings.cfg.

static var path := "user://settings.cfg"
const QUALITY: Array[String] = ["Low", "Medium", "High"]
const TIMES: Array[String] = ["Alternate", "Sunset", "Night"]
const FACES: Array[String] = ["Simple", "With cheeks", "None"]
const TIMINGS: Array[String] = ["Light on the ball", "Off (show-off)"]
const COURTS: Array[String] = ["Sandy blue", "Clean blue", "Clean green", "Clean purple", "Clean black"]

static var name := ""
static var char := 0
static var quality := 2
static var fullscreen := true
static var vsync := true
static var show_fps := false
static var show_ping := true
static var show_keys := false    # the list of shots and buttons, top right
static var master := 0.9
static var music := 0.6
static var sfx := 1.0
static var crowd := 0.7
static var shake := 1.0
static var timing := 0           # index into TIMINGS: what tells you when to let go
static var time := 0
static var face := 0             # index into FACES; saved as "faces", because "face" once counted differently
static var court := 0
static var view := 0             # camera, MatchView.VIEWS
static var tilt := true          # the camera looks up after a lob, which also moves the aim under a resting mouse
static var bots := 0             # Bot.LEVELS; the host's counts
static var last_code := ""
static var bind_keys := {}      # changed controls, see Binds; {} is as delivered
static var bind_pads := {}

const KEYS := ["name", "char", "quality", "fullscreen", "vsync", "show_fps", "show_ping", "show_keys", "master", "music", "sfx", "crowd", "shake", "timing", "time", "face", "court", "view", "tilt", "bots", "last_code", "bind_keys", "bind_pads"]

## The end of "let go when ..."
static func cue() -> String:
	return ["the ball lights up", "the ball gets to you"][timing]

## Names in the file: a setting whose choices changed gets a new one, so that an old number is not read as something else.
static func _key(k: String) -> String:
	return {"face": "faces", "timing": "timing_bar"}.get(k, k)

static func load_all() -> void:
	var c := ConfigFile.new()
	var s := (Opt as Script)
	if c.load(path) == OK:
		for k: String in KEYS:
			var v: Variant = c.get_value("o", _key(k), s.get(k))
			if v is float:                   # volumes and shake
				v = clampf(v, 0.0, 1.0) if is_finite(v) else s.get(k)
			if typeof(v) == typeof(s.get(k)):
				s.set(k, v)
	char = posmod(char, Looks.CHARS.size())
	quality = clampi(quality, 0, 2)
	time = clampi(time, 0, 2)
	face = clampi(face, 0, 2)
	timing = clampi(timing, 0, TIMINGS.size() - 1)
	court = clampi(court, 0, COURTS.size() - 1)
	bots = clampi(bots, 0, 2)
	view = clampi(view, 0, MatchView.VIEWS.size() - 1)

static func save_all() -> void:
	var c := ConfigFile.new()
	for k: String in KEYS:
		c.set_value("o", _key(k), (Opt as Script).get(k))
	c.save(path)

## Window, viewport and volumes. Arena quality is applied by whoever owns the arena.
static func apply(w: Window) -> void:
	if DisplayServer.get_name() != "headless":
		w.mode = Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	graphics(w, quality)
	Sfx.volumes(master, music, sfx, crowd)

static func graphics(w: Viewport, q: int) -> void:
	w.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][q]
	w.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q == 0 else Viewport.SCREEN_SPACE_AA_DISABLED
	w.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if q == 0 else Viewport.SCALING_3D_MODE_BILINEAR
	w.scaling_3d_scale = 0.67 if q == 0 else 1.0
	w.positional_shadow_atlas_size = [1024, 2048, 4096][q]
	RenderingServer.directional_shadow_atlas_set_size([2048, 3072, 4096][q], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW][q])
	RenderingServer.positional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW][q])
