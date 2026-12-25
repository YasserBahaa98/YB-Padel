extends Node
## Autoload "Sfx": pooled one-shots (3D or flat), crowd reactions, music.

const VAR := ["hit_soft", "hit_mid", "hit_hard", "bounce", "glass", "mesh", "step", "squeak", "applause", "ooh", "roar"]
var _s := {}
var _p3: Array[AudioStreamPlayer3D] = []
var _p2: Array[AudioStreamPlayer] = []
var _i3 := 0
var _i2 := 0
var music: AudioStreamPlayer
var _crowd: Array[AudioStreamPlayer] = []
var _ooh_t := 0                  # when the stands may gasp again

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b: String in ["Music", "Sfx", "Crowd"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
	var lp := AudioEffectLowPassFilter.new()
	lp.cutoff_hz = 20000
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Music"), lp)
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())

	for f in ResourceLoader.list_directory("res://assets/audio"):
		if f.ends_with(".wav") or f.ends_with(".ogg"):
			_s[f.get_basename()] = load("res://assets/audio/" + f)
	for i in 28:
		var p := AudioStreamPlayer3D.new()
		p.bus = "Sfx"
		p.unit_size = 14.0
		p.max_db = 6.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(p)
		_p3.append(p)
	for i in 10:
		var p := AudioStreamPlayer.new()
		p.bus = "Sfx"
		add_child(p)
		_p2.append(p)
	music = AudioStreamPlayer.new()
	music.stream = _s["music"]
	music.stream.loop = true
	music.bus = "Music"
	music.volume_db = -10.0
	add_child(music)
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Crowd"
		add_child(p)
		_crowd.append(p)

func _pickst(n: String) -> AudioStream:
	return _s.get(n + str(randi() % 3) if n in VAR else n)

func at(n: String, pos: Vector3, db := 0.0, pitch := 1.0) -> void:
	var p := _p3[_i3]
	_i3 = (_i3 + 1) % _p3.size()
	p.stream = _pickst(n)
	p.global_position = pos
	p.volume_db = db
	p.pitch_scale = pitch * randf_range(0.97, 1.03)
	p.play()

func ui(n: String, db := 0.0, pitch := 1.0) -> void:
	var p := _p2[_i2]
	_i2 = (_i2 + 1) % _p2.size()
	p.stream = _pickst(n)
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()

## The stands are silent until something happens: "applause", "ooh" or "roar". A new reaction takes over from the last one.
func crowd(n: String, db := 0.0) -> void:
	if n == "ooh":
		if Time.get_ticks_msec() < _ooh_t:
			return
		_ooh_t = Time.get_ticks_msec() + 4000
	var old := _crowd[0]
	_crowd.reverse()
	if old.playing:
		create_tween().tween_property(old, "volume_db", -40.0, 0.5)
	_crowd[0].stream = _pickst(n)
	_crowd[0].volume_db = db
	_crowd[0].pitch_scale = randf_range(0.96, 1.04)
	_crowd[0].play()

## menu = full music; match = the music sits back
func scene(menu: bool) -> void:
	if not music.playing:
		music.play()
	var lp := AudioServer.get_bus_effect(AudioServer.get_bus_index("Music"), 0) as AudioEffectLowPassFilter
	var tw := create_tween().set_parallel()
	tw.tween_property(music, "volume_db", -3.0 if menu else -15.0, 1.2)
	tw.tween_property(lp, "cutoff_hz", 20000.0 if menu else 6000.0, 1.2)

func volumes(master: float, mus: float, sfx: float, stands: float) -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(master, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(maxf(mus, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Sfx"), linear_to_db(maxf(sfx, 0.0001)) - 5.0)      # so that hits land over the music without reaching the limiter
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Crowd"), linear_to_db(maxf(stands, 0.0001)) - 5.0)
