extends Node
## Autoload "Sfx": pooled one-shots (3D or flat), crowd bed, music.

const VAR := ["hit_soft", "hit_mid", "hit_hard", "bounce", "glass", "mesh", "step", "squeak"]
var _s := {}
var _p3: Array[AudioStreamPlayer3D] = []
var _p2: Array[AudioStreamPlayer] = []
var _i3 := 0
var _i2 := 0
var music: AudioStreamPlayer
var crowd: AudioStreamPlayer
var _music_db := -10.0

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
	crowd = AudioStreamPlayer.new()
	for e: Array in [[music, "music", "Music"], [crowd, "crowd", "Crowd"]]:
		var st: AudioStreamOggVorbis = _s[e[1]]
		st.loop = true
		e[0].stream = st
		e[0].bus = e[2]
		add_child(e[0])
	music.volume_db = _music_db
	crowd.volume_db = -60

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

## menu = full music; match = music sits back behind a low-pass and the crowd comes up
func scene(menu: bool) -> void:
	if not music.playing:
		music.play()
	if not crowd.playing:
		crowd.play()
	var lp := AudioServer.get_bus_effect(AudioServer.get_bus_index("Music"), 0) as AudioEffectLowPassFilter
	var tw := create_tween().set_parallel()
	tw.tween_property(music, "volume_db", 0.0 if menu else -16.0, 1.2)
	tw.tween_property(crowd, "volume_db", -16.0 if menu else -7.0, 1.2)
	tw.tween_property(lp, "cutoff_hz", 20000.0 if menu else 1400.0, 1.2)

func volumes(master: float, mus: float, sfx: float) -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(master, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(maxf(mus, 0.0001)))
	for b: String in ["Sfx", "Crowd"]:      # one-shots sit 5 dB down so hits land over the music without hitting the limiter
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(b), linear_to_db(maxf(sfx, 0.0001)) - (5.0 if b == "Sfx" else 0.0))
