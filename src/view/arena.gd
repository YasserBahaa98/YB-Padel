class_name Arena extends Node3D
## The rooftop club: court, stands, bar, skyline, lights and sky. Two moods, three quality levels.

const TIMES := {
	"sunset": {"top": Color(0.16, 0.17, 0.42), "mid": Color(0.74, 0.36, 0.46), "hor": Color(1.0, 0.56, 0.36), "sun": Color(1.0, 0.80, 0.56), "sun_e": 1.55, "rot": Vector3(-34, -128, 0), "amb": 0.62, "flood": 1.6, "stars": 0.15, "night": 0.35,
		"haze": Color(0.93, 0.56, 0.45), "wall": Color(0.42, 0.26, 0.28), "fog": Color(1.0, 0.68, 0.5), "exp": 1.0},
	"night": {"top": Color(0.015, 0.02, 0.07), "mid": Color(0.06, 0.05, 0.17), "hor": Color(0.26, 0.15, 0.30), "sun": Color(0.55, 0.65, 1.0), "sun_e": 0.38, "rot": Vector3(-52, 150, 0), "amb": 0.75, "flood": 4.0, "stars": 1.0, "night": 1.0,
		"haze": Color(0.20, 0.13, 0.27), "wall": Color(0.10, 0.08, 0.15), "fog": Color(0.4, 0.4, 0.75), "exp": 1.15},
}
const ADS := ["RIPE OR DIE", "SQUEEZE ME JUICE BAR", "MOULD & SONS, SOLICITORS", "ZEST AIRLINES: MOSTLY LANDS", "PULP FICTION BOOKSHOP", "DR. PEEL, DERMATOLOGIST", "SEEDLESS LIFE INSURANCE", "BRUISED? CALL PEAR SUPPORT", "FERMENT: THE CLUB AFTER THE CLUB"]

var env: Environment
var sun: DirectionalLight3D
var floods: Array[SpotLight3D] = []
var hype := 0.12
var _hype_t := 0.12
var _crowd_mats: Array[ShaderMaterial] = []
var _crowd: Array[MultiMeshInstance3D] = []
var _crowd_faces: Array[ShaderMaterial] = []
var _hit_mats: Array[ShaderMaterial] = []
var _hits := [Vector4(0, -99, 0, 9), Vector4(0, -99, 0, 9), Vector4(0, -99, 0, 9), Vector4(0, -99, 0, 9)]
var _hi := 0
var _clock := 0.0
var _sky: ShaderMaterial
var _city: ShaderMaterial
var _pyr: ShaderMaterial
var _noise: NoiseTexture2D
var _probe: ReflectionProbe
var _turf: ShaderMaterial
var _floor := MeshInstance3D.new()
var _courts: Array[Node3D] = []        # the 10 m one and the 6 m singles one
var _narrow := false
## Carpet colours in Opt.COURTS order. Only the first court has sand on it.
const TURF := [[Color(0.02, 0.17, 0.46), Color(0.03, 0.23, 0.55)], [Color(0.02, 0.17, 0.46), Color(0.03, 0.23, 0.55)], [Color(0.03, 0.33, 0.21), Color(0.05, 0.40, 0.26)],
	[Color(0.25, 0.13, 0.49), Color(0.31, 0.18, 0.57)], [Color(0.13, 0.14, 0.18), Color(0.18, 0.19, 0.24)]]
var _fogv: FogVolume
var _we: WorldEnvironment
var _dof := CameraAttributesPractical.new()
var _beauty := true
var _q := 2

static func font(weight := 700, stretch := 100) -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "Arial"])
	f.font_weight = weight
	f.font_stretch = stretch
	f.multichannel_signed_distance_field = false
	return f

func _ready() -> void:
	_noise = NoiseTexture2D.new()
	var fn := FastNoiseLite.new()
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.frequency = 0.012
	fn.fractal_octaves = 5
	_noise.noise = fn
	_noise.seamless = true
	_noise.width = 512
	_noise.height = 512
	_noise.generate_mipmaps = true
	_environment()
	_court()
	_venue()
	_crowd_build()
	_city_build()
	_ads()
	set_time("sunset")

func _mat(shader: String, p := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/%s.gdshader" % shader)
	for k: String in p:
		m.set_shader_parameter(k, p[k])
	return m

func _environment() -> void:
	_we = WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	_sky = _mat("sky", {"noise_tex": _noise})
	sky.sky_material = _sky
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_strength = 0.95
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.25
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT if false else Environment.GLOW_BLEND_MODE_ADDITIVE
	env.ssao_radius = 0.9
	env.ssao_intensity = 2.2
	env.ssao_power = 1.4
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.02
	env.adjustment_contrast = 1.04
	_we.environment = env
	add_child(_we)
	_dof.dof_blur_far_enabled = true
	_dof.dof_blur_far_distance = 11.0
	_dof.dof_blur_far_transition = 14.0
	_dof.dof_blur_amount = 0.05
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 70.0
	sun.directional_shadow_split_1 = 0.12
	sun.directional_shadow_split_2 = 0.28
	sun.directional_shadow_split_3 = 0.55
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 2.2
	sun.shadow_blur = 1.2

	add_child(sun)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var l := SpotLight3D.new()
			l.position = Vector3(sx * (T.half_w - 0.15), 6.6, sz * 6.0)
			add_child(l)
			l.look_at(Vector3(-sx * 1.2, 0, sz * 3.2))
			l.spot_range = 17.0
			l.spot_angle = 62.0
			l.spot_attenuation = 0.7
			l.spot_angle_attenuation = 0.6
			l.light_color = Color(1.0, 0.95, 0.86)
			l.shadow_enabled = sx * sz > 0.0
			l.shadow_bias = 0.05
			l.shadow_normal_bias = 1.5
			l.shadow_blur = 1.5
			l.light_volumetric_fog_energy = 1.6
			floods.append(l)
	for spec: Array in [[Vector3(0, 2.6, -18.6), Color(1, 0.62, 0.35), 2.6, 9.0], [Vector3(0, 1.4, 18.2), Color(0.9, 0.3, 0.8), 2.2, 8.0], [Vector3(-13.5, 2.4, -17), Color(1, 0.6, 0.3), 1.6, 7.0], [Vector3(13.5, 2.4, -17), Color(1, 0.6, 0.3), 1.6, 7.0]]:
		var o := OmniLight3D.new()
		o.position = spec[0]
		o.light_color = spec[1]
		o.light_energy = spec[2]
		o.omni_range = spec[3]
		add_child(o)

func _swap(n: Node, map: Dictionary) -> void:
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var b := mi.mesh.surface_get_material(s) as BaseMaterial3D
			var k := b.resource_name
			if map.has(k):
				mi.set_surface_override_material(s, map[k])
			else:
				mi.set_surface_override_material(s, Looks.solid(b.albedo_color, b.roughness, b.metallic, 0.10, b.emission_energy_multiplier if b.emission_enabled else 0.0))

func _court() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(10.1, 20.1)
	_floor.mesh = pm
	_turf = _mat("turf", {"rim_amt": 0.0, "noise_tex": _noise})
	_floor.material_override = _turf
	add_child(_floor)
	var deck := MeshInstance3D.new()
	var dm := PlaneMesh.new()
	dm.size = Vector2(48, 52)
	deck.mesh = dm
	deck.position.y = -0.02
	deck.material_override = _mat("deck", {"noise_tex": _noise})
	add_child(deck)
	var gl := _mat("glass")
	var fe := _mat("fence")
	var ne := _mat("fence", {"diamond": true, "pitch": 0.042, "wire": 0.0021, "far": 0.36, "color": Color(0.05, 0.05, 0.06)})
	_hit_mats = [gl, fe, ne]
	for file: String in ["court", "court_single"]:
		var c: Node3D = load("res://assets/models/%s.glb" % file).instantiate()
		add_child(c)
		_courts.append(c)
		c.visible = file == "court"
		_swap(c, {"glass": gl, "mesh": fe, "net": ne, "lamp": Looks.solid(Color(1, 0.95, 0.85), 0.3, 0, 0, 5.0)})
		for mi: MeshInstance3D in c.find_children("*", "MeshInstance3D", true, false):
			if mi.name.begins_with("Back"):
				_backs[mi] = 1 if mi.name.ends_with("S") else -1
			if mi.name.begins_with("Glass") or mi.name.contains("Fence"):
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_probe = ReflectionProbe.new()
	_probe.size = Vector3(40, 14, 48)
	_probe.position = Vector3(0, 5, 0)
	_probe.origin_offset = Vector3(0, -3, 0)
	_probe.box_projection = true
	_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	_probe.max_distance = 80
	add_child(_probe)

var _backs := {}

## Swap the full court for the 6 m wide singles court, or back.
func set_court(narrow: bool) -> void:
	if narrow == _narrow:
		return
	_narrow = narrow
	var w: float = T.WIDTHS[int(narrow)]
	for i in 2:
		_courts[i].visible = i == int(narrow)
	(_floor.mesh as PlaneMesh).size.x = w * 2.0 + 0.1
	_turf.set_shader_parameter("half_w", w)
	for l in floods:
		l.position.x = signf(l.position.x) * (w - 0.05)
	_probe.update_mode = ReflectionProbe.UPDATE_ONCE

## Hide the back-wall frame the camera looks through: side 1 (+z), -1, or 0 to show both.
## 0 also means menu or replay, the only times the background may blur.
func hide_back(side: int) -> void:
	_beauty = side == 0
	_we.camera_attributes = _dof if _beauty and _q >= 2 else null
	for m: MeshInstance3D in _backs:
		m.visible = _backs[m] != side

func _venue() -> void:
	var v: Node3D = load("res://assets/models/venue.glb").instantiate()
	add_child(v)
	_swap(v, {"concrete": Looks.solid(Color(0.19, 0.175, 0.16), 0.9)})     # darker than modelled: the parapet stands outside the probe, in plain sky light
	var sign_ := Label3D.new()
	sign_.text = "THE JUICY CLUB"
	sign_.font = font(700, 75)
	sign_.font_size = 190
	sign_.pixel_size = 0.0062
	sign_.modulate = Color(2.6, 0.55, 1.2)
	sign_.outline_modulate = Color(0.5, 0.03, 0.2)
	sign_.outline_size = 14
	sign_.position = Vector3(0, 4.35, -20.0)
	sign_.shaded = false
	add_child(sign_)
	var s2 := sign_.duplicate() as Label3D
	s2.text = "NO REFUNDS ON BRUISES"
	s2.font_size = 120
	s2.modulate = Color(0.4, 2.0, 2.3)
	s2.outline_modulate = Color(0.02, 0.25, 0.3)
	s2.position = Vector3(0, 3.6, 21.0)
	s2.rotation.y = PI
	add_child(s2)

func _ads() -> void:
	var f := font(700, 85)
	for sx: float in [-1.0, 1.0]:
		for i in 4:
			var l := Label3D.new()
			l.text = ADS[(i + (4 if sx > 0 else 0)) % ADS.size()]
			l.font = f
			l.font_size = 96
			l.pixel_size = 0.0046
			l.width = 1150
			l.outline_size = 0
			l.modulate = [Color(1, 0.86, 0.3), Color(1, 0.45, 0.55), Color(0.5, 0.95, 0.9), Color(0.98, 0.98, 0.94)][(i + int(sx > 0)) % 4]
			l.position = Vector3(sx * 13.95, 0.46, -8.4 + i * 5.6)
			l.rotation.y = -sx * PI * 0.5
			l.shaded = true
			add_child(l)

func _crowd_build() -> void:
	var root: Node3D = load("res://assets/models/crowd.glb").instantiate()
	var meshes := root.find_children("*", "MeshInstance3D", true, false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var lists: Array = [[], [], [], []]
	for sx: float in [-1.0, 1.0]:
		for r in 4:
			for k in 28:
				if rng.randf() < 0.14:
					continue
				var p := Vector3(sx * (14.6 + r + 0.08), 0.42 * (r + 1) + 0.24, -11.0 + k * 0.815)
				lists[rng.randi() % 4].append([p, -sx * PI * 0.5 + rng.randf_range(-0.2, 0.2)])
	for l: Array in lists:                  # Low draws only the first ones, so spread them out
		l.shuffle()
	for i in 7:                             # people at the bar
		if i != 3:
			lists[rng.randi() % 4].push_front([Vector3(-3.9 + i * 1.3, 0.80, -19.25), rng.randf_range(-0.5, 0.5)])
	lists[0].push_front([Vector3(0, 0.55, 20.8), PI])   # the DJ
	for m in 4:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		var mesh: Mesh = meshes[m].mesh.duplicate()
		for s in mesh.get_surface_count():
			var b := mesh.surface_get_material(s) as BaseMaterial3D
			var sm := _mat("crowd", {"own": b.albedo_color})
			_crowd_mats.append(sm)
			if b.resource_name == "c_dark":
				_crowd_faces.append(sm)
			mesh.surface_set_material(s, sm)
		mm.mesh = mesh
		mm.instance_count = lists[m].size()
		for i in lists[m].size():
			var sc := rng.randf_range(0.92, 1.18)
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, lists[m][i][1]).scaled(Vector3.ONE * sc), lists[m][i][0]))
			mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm

		mi.custom_aabb = AABB(Vector3(-20, 0, -22), Vector3(40, 6, 44))
		add_child(mi)
		_crowd.append(mi)
	root.free()

func _city_build() -> void:
	_city = _mat("city")
	_pyr = _mat("city", {"pyramid": true})
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var bm := BoxMesh.new()
	bm.material = _city
	mm.mesh = bm
	mm.instance_count = 520
	for i in 520:
		var a := rng.randf() * TAU
		var d := 60.0 + 380.0 * pow(rng.randf(), 0.7)
		var h := rng.randf_range(20, 48) + (12.0 if rng.randf() < 0.12 else 0.0) + clampf((d - 150.0) * 0.06, 0.0, 9.0)
		var w := rng.randf_range(12, 26)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, roundf(rng.randf() * 4) * PI / 8).scaled(Vector3(w, h, rng.randf_range(12, 26))), Vector3(cos(a) * d, -58 + h * 0.5, sin(a) * d)))
		mm.set_instance_custom_data(i, Color(rng.randf(), 0, 0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(mi)
	# pyramids on the horizon, minarets nearer in
	for s: Array in [[Vector3(-120, -40, -760), 150.0], [Vector3(80, -40, -820), 142.0], [Vector3(230, -40, -780), 90.0], [Vector3(-160, -40, 780), 150.0]]:
		var p := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = s[1] * 0.75
		cm.height = s[1]
		cm.radial_segments = 4
		cm.rings = 1
		p.mesh = cm
		p.position = s[0] + Vector3(0, s[1] * 0.5, 0)
		p.rotation.y = PI / 4 + 0.3
		p.material_override = _pyr
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(p)

func set_time(t: String) -> void:
	var c: Dictionary = TIMES[t]
	for k: Array in [["top", "top"], ["mid", "mid"], ["horizon", "hor"], ["sun_col", "sun"], ["stars", "stars"]]:
		_sky.set_shader_parameter(k[0], c[k[1]])
	for m: ShaderMaterial in [_city, _pyr]:
		m.set_shader_parameter("haze", c.haze)
		m.set_shader_parameter("wall", c.wall)
		m.set_shader_parameter("night", c.night)
	sun.rotation_degrees = c.rot
	sun.light_color = c.sun
	sun.light_energy = c.sun_e
	env.ambient_light_energy = c.amb
	env.tonemap_exposure = c.exp
	env.fog_enabled = false
	env.volumetric_fog_albedo = c.fog
	for l in floods:
		l.light_energy = c.flood
	_probe.update_mode = ReflectionProbe.UPDATE_ONCE

## 0 low, 1 medium, 2 high
## No SDFGI: the reflection probe overrides its light everywhere on the roof, and it froze a frame at every replay cut.
func set_quality(q: int) -> void:
	_q = q
	_we.camera_attributes = _dof if _beauty and q >= 2 else null
	get_viewport().use_debanding = q >= 1
	_turf.set_shader_parameter("base", TURF[Opt.court][0])
	_turf.set_shader_parameter("base2", TURF[Opt.court][1])
	_turf.set_shader_parameter("sandy", 1.0 if Opt.court == 0 else 0.0)
	_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	env.ssao_enabled = q >= 1
	env.volumetric_fog_enabled = q >= 2
	env.volumetric_fog_density = 0.0035
	env.volumetric_fog_length = 48.0
	env.volumetric_fog_gi_inject = 0.0
	env.volumetric_fog_ambient_inject = 0.2
	env.glow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if q >= 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 70.0 if q >= 2 else 40.0
	sun.directional_shadow_blend_splits = q >= 2
	for i in floods.size():
		floods[i].shadow_enabled = q >= 2 and (i == 0 or i == 3)
	for f in _crowd_faces:                 # the crowd only ever has simple faces, or none
		f.shader = load("res://assets/shaders/%s.gdshader" % ("gone" if Opt.face == 2 else "crowd"))
	for m in _crowd:
		m.multimesh.visible_instance_count = -1 if q >= 1 else m.multimesh.instance_count * 7 / 10
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if q >= 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_probe.visible = q >= 1
	env.ambient_light_color = Color(0.50, 0.55, 0.85)          # stands in for the light the court bounces back up
	env.ambient_light_sky_contribution = 1.0 if q >= 1 else 0.45

func cheer(v: float) -> void:
	_hype_t = maxf(_hype_t, v)

func wall_hit(p: Vector3) -> void:
	_hits[_hi] = Vector4(p.x, p.y, p.z, 0.0)
	_hi = (_hi + 1) % 4

func _process(d: float) -> void:
	_clock += d
	hype = lerpf(hype, _hype_t, 1.0 - exp(-d * 6.0))
	_hype_t = move_toward(_hype_t, 0.12, d * 0.33)
	for m in _crowd_mats:
		m.set_shader_parameter("hype", hype)
		m.set_shader_parameter("clock", _clock)
	var live := false
	for i in 4:
		if _hits[i].w < 1.1:
			live = true
		_hits[i].w += d
	if live:
		for m in _hit_mats:
			m.set_shader_parameter("hit", _hits)
