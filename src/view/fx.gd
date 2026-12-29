class_name Fx extends Node3D
## Pooled particles, ground marks, the ball's trail and the on-court reading aids.

var _pools := {}
var _marks: Array[MeshInstance3D] = []
var _mark_i := 0
var _waves: Array[MeshInstance3D] = []
var _wave_i := 0
var _halo: MeshInstance3D
var trail: MeshInstance3D
const AREA_COL := [UI.MINT, UI.LEMON]
var _area_names: Array[Label3D] = []
var _im := ImmediateMesh.new()
var _pts: Array = []              # [pos, age]
var trail_col := Color(1, 1, 0.6)
var trail_pow := 0.0
var shadow: MeshInstance3D
var land: MeshInstance3D
var drop: MeshInstance3D               # outside the cage: from the ball down to the ground
var stand: MeshInstance3D              # and where to stand for it
var reticle: MeshInstance3D
var arrow: MeshInstance3D
var areas: Array[MeshInstance3D] = []  # the tutorial: where to land a kick smash, home and over either side

func _ready() -> void:
	_pool("spark", 6, 26, 0.32, 6.5, 0.9, Color(1, 0.95, 0.7), 0.030, -5.0, true)
	_pool("juice", 6, 30, 0.75, 4.2, 0.7, Color(1, 0.5, 0.2), 0.050, -11.0, false)
	_pool("dust", 8, 16, 0.6, 2.2, 0.95, Color(0.85, 0.78, 0.66, 0.55), 0.17, 0.25, false)
	_pool("glass", 4, 24, 0.4, 3.6, 0.95, Color(0.65, 0.95, 1.0), 0.022, -5.0, true)
	_pool("confetti", 3, 160, 3.2, 7.0, 0.5, Color(1, 1, 1), 0.07, -3.2, false)
	for i in 10:
		var m := _quad(0.16, "mark")
		m.visible = false
		_marks.append(m)
	for i in 4:
		var w := _quad(1.0, "wave")
		w.visible = false
		_waves.append(w)
	trail = MeshInstance3D.new()
	trail.mesh = _im
	var tm := ShaderMaterial.new()
	tm.shader = load("res://assets/shaders/trail.gdshader")
	trail.material_override = tm
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trail.custom_aabb = AABB(Vector3(-40, -2, -40), Vector3(80, 40, 80))
	add_child(trail)
	_halo = _quad(1.0, "halo")
	_halo.reparent(trail)              # shown and hidden with it
	_halo.extra_cull_margin = 1.0
	(_halo.material_override as ShaderMaterial).render_priority = -1
	shadow = _quad(0.34, "blob")
	land = _quad(1.1, "land")
	reticle = _quad(1.3, "reticle")
	arrow = _quad(2.2, "arrow")
	arrow.visible = false
	drop = _quad(1.0, "dots")
	stand = _quad(0.85, "stand")
	for i in 3:
		var a := _quad(1.0, "area")
		a.visible = false
		var l := Label3D.new()
		l.text = "BACK HOME" if i == 0 else "OVER THE SIDE"
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.fixed_size = true
		l.pixel_size = 0.0005
		l.font = UI.font(700, 80)
		l.font_size = 34
		l.outline_size = 12
		l.outline_modulate = Color(UI.INK, 0.8)
		l.modulate = AREA_COL[mini(i, 1)]
		add_child(l)
		areas.append(a)
		_area_names.append(l)
		(a.material_override as ShaderMaterial).set_shader_parameter("col", AREA_COL[mini(i, 1)])
	drop.extra_cull_margin = 4.0
	for x: MeshInstance3D in [drop, stand]:
		x.visible = false

## Shows the areas to aim a kick smash into (see MatchSim.kick_areas); none hides them. `side`: which end they are aimed from.
func show_areas(list: Array[Rect2], side: float) -> void:
	for i in 3:
		var on := i < list.size() and list[i].size.x > 0.0
		areas[i].visible = on
		_area_names[i].visible = on
		if on:
			var r := list[i]
			var c := r.get_center()
			areas[i].position = Vector3(c.x * side, 0.013, -c.y * side)
			areas[i].scale = Vector3(r.size.x, r.size.y, 1.0)
			(areas[i].material_override as ShaderMaterial).set_shader_parameter("size", r.size)
			_area_names[i].position = Vector3(c.x * side, 0.25, -r.end.y * side)

func _quad(size: float, mode: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	m.mesh = q
	var s := ShaderMaterial.new()
	var flat := mode not in ["wave", "halo", "dots", "disc"]
	s.shader = load("res://assets/shaders/%s.gdshader" % ("marker" if flat else mode))
	if flat:
		s.set_shader_parameter("mode", ["blob", "mark", "land", "reticle", "arrow", "stand", "area"].find(mode))
		m.rotation.x = -PI / 2
	m.material_override = s
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(m)
	return m

func _pool(n: String, cnt: int, amount: int, life: float, speed: float, spread: float, col: Color, size: float, grav: float, glow: bool) -> void:
	var list := []
	for i in cnt:
		var p := GPUParticles3D.new()
		p.one_shot = true
		p.emitting = false
		p.amount = amount
		p.lifetime = life
		p.explosiveness = 0.96
		var pm := ParticleProcessMaterial.new()
		pm.direction = Vector3(0, 0, 1)
		pm.spread = spread * 90.0
		pm.initial_velocity_min = speed * 0.35
		pm.initial_velocity_max = speed
		pm.gravity = Vector3(0, grav, 0)
		pm.scale_min = 0.5
		pm.scale_max = 1.3
		pm.damping_min = 0.5 if n != "dust" else 3.0
		pm.damping_max = 2.5 if n != "dust" else 5.0
		var c := Curve.new()
		c.add_point(Vector2(0, 1)); c.add_point(Vector2(0.6, 0.8)); c.add_point(Vector2(1, 0))
		if n == "dust":
			c.clear_points(); c.add_point(Vector2(0, 0.3)); c.add_point(Vector2(0.3, 1.0)); c.add_point(Vector2(1, 1.5))
		var ct := CurveTexture.new()
		ct.curve = c
		pm.scale_curve = ct
		pm.color = col
		if n == "confetti":
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			pm.emission_box_extents = Vector3(3, 0.2, 3)
		elif n == "dust":
			pm.emission_shape_offset = Vector3(0, 0, 0.09)       # clear of the floor, which would slice the puffs
			var g := Gradient.new()
			g.colors = PackedColorArray([Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
			var gt := GradientTexture1D.new()
			gt.gradient = g
			pm.color_ramp = gt
		p.process_material = pm
		var mesh: Mesh
		if n == "confetti":
			mesh = QuadMesh.new(); mesh.size = Vector2(size, size * 0.6)
		elif n == "juice":
			mesh = SphereMesh.new(); mesh.radius = size * 0.5; mesh.height = size * 2.0; mesh.radial_segments = 8; mesh.rings = 4
			p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
			pm.scale_min = 0.3
		elif glow:                          # streaks along the flight path
			mesh = QuadMesh.new(); mesh.size = Vector2(size, size * 7.0)
			p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
		else:
			mesh = QuadMesh.new(); mesh.size = Vector2(size, size)
		var sm := StandardMaterial3D.new()
		sm.vertex_color_use_as_albedo = true
		sm.roughness = 0.12
		if n != "juice":
			sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			sm.cull_mode = BaseMaterial3D.CULL_DISABLED
		if n in ["spark", "glass", "dust"]:
			sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES if not glow else BaseMaterial3D.BILLBOARD_DISABLED
			sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			sm.albedo_texture = _dot()
		if glow:
			sm.albedo_color = Color(2.6, 2.6, 2.6)
		mesh.surface_set_material(0, sm)
		if n == "confetti":
			var cm := ShaderMaterial.new()
			cm.shader = load("res://assets/shaders/confetti.gdshader")
			mesh.surface_set_material(0, cm)
		p.draw_pass_1 = mesh
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.visibility_aabb = AABB(Vector3(-8, -8, -8), Vector3(16, 16, 16))
		add_child(p)
		list.append(p)
	_pools[n] = {"list": list, "i": 0}

static var _dot_tex: GradientTexture2D
static func _dot() -> GradientTexture2D:
	if _dot_tex == null:
		_dot_tex = GradientTexture2D.new()
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0, 0.45, 1])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.6), Color(1, 1, 1, 0)])
		_dot_tex.gradient = g
		_dot_tex.fill = GradientTexture2D.FILL_RADIAL
		_dot_tex.fill_from = Vector2(0.5, 0.5)
		_dot_tex.fill_to = Vector2(0.5, 0.0)
		_dot_tex.width = 32
		_dot_tex.height = 32
	return _dot_tex

func burst(n: String, at: Vector3, dir := Vector3.UP, col := Color(0, 0, 0, 0), power := 1.0) -> void:
	var e: Dictionary = _pools[n]
	var p: GPUParticles3D = e.list[e.i]
	e.i = (e.i + 1) % e.list.size()
	p.global_position = at
	if dir.length() > 0.01:
		p.look_at(at - dir, Vector3.UP if absf(dir.normalized().y) < 0.95 else Vector3.RIGHT)
	if col.a > 0:
		(p.process_material as ParticleProcessMaterial).color = col
	elif n == "dust":                       # a clean court only gives up a little lint
		(p.process_material as ParticleProcessMaterial).color = Color(0.85, 0.78, 0.66, 0.55) if Opt.court == 0 else Color(0.9, 0.95, 1.0, 0.22)
	if n == "spark" and power > 0.72:
		wave(at, col, 1.1 * power)
	elif n == "dust" and power > 0.8:
		wave(at, Color((p.process_material as ParticleProcessMaterial).color, 0.35), 0.9, 0.0, true)
	p.speed_scale = 1.0
	p.amount_ratio = clampf(power, 0.15, 1.0)
	p.restart()

## Shock ring facing the camera, or lying on the floor. star = 1 adds the flash of a perfect hit.
func wave(at: Vector3, col: Color, size: float, star := 0.0, flat := false) -> void:
	var w := _waves[_wave_i]
	_wave_i = (_wave_i + 1) % _waves.size()
	w.visible = true
	w.global_position = Vector3(at.x, 0.016, at.z) if flat else at
	w.basis = Basis(Vector3.RIGHT, -PI / 2) if flat else get_viewport().get_camera_3d().global_basis
	w.scale = Vector3.ONE * size * 1.6
	w.set_meta("age", 0.0)
	var s := w.material_override as ShaderMaterial
	s.set_shader_parameter("col", col)
	s.set_shader_parameter("star", star)
	s.set_shader_parameter("age", 0.0)

func mark(at: Vector3, strong: float) -> void:
	var m := _marks[_mark_i]
	_mark_i = (_mark_i + 1) % _marks.size()
	m.visible = true
	m.position = Vector3(at.x, 0.006 + _mark_i * 0.0002, at.z)
	m.rotation.y = randf() * TAU
	m.scale = Vector3.ONE * (0.8 + strong * 0.6)
	m.set_meta("life", 5.0)
	(m.material_override as ShaderMaterial).set_shader_parameter("col", Color(0.92, 0.85, 0.62, 0.55) if Opt.court == 0 else Color(0.85, 0.92, 1.0, 0.20))      # pressed pile, no sand

## A dashed strip from a to b, turned to the camera.
func dots(m: MeshInstance3D, a: Vector3, b: Vector3, wide: float, col: Color, flow: float, amount := 0.45) -> void:
	var y := b - a
	var l := y.length()
	m.visible = l > 0.25
	if not m.visible:
		return
	y /= l
	var to := get_viewport().get_camera_3d().global_position - (a + b) * 0.5
	var x := y.cross(to).normalized()
	m.global_transform = Transform3D(Basis(x * wide, y * l, x.cross(y)), (a + b) * 0.5)
	var s := m.material_override as ShaderMaterial
	s.set_shader_parameter("len", l)
	s.set_shader_parameter("flow", flow)
	s.set_shader_parameter("col", col)
	s.set_shader_parameter("amount", amount)

## One of everything, so that its shader is compiled before the first rally.
func warm_up() -> void:
	dots(drop, global_position, global_position + Vector3.UP, 0.1, Color.WHITE, 0.0)
	for n: String in _pools:
		burst(n, global_position)
	for i in 3:
		draw_trail(global_position + Vector3(0, 0, i * 0.1), 0.0, Vector3.UP)

func reset_trail() -> void:
	_pts.clear()

func draw_trail(p: Vector3, dt: float, cam: Vector3) -> void:
	_halo.global_position = p
	for e: Array in _pts:
		e[1] += dt
	while not _pts.is_empty() and _pts[-1][1] > 0.32 + 0.10 * trail_pow:
		_pts.pop_back()
	if _pts.is_empty() or (_pts[0][0] as Vector3).distance_to(p) > 0.06:
		_pts.push_front([p, 0.0])
	_im.clear_surfaces()
	if _pts.size() < 3:
		return
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := _pts.size()
	var tc := trail_col.srgb_to_linear()          # vertex colours reach the shader as they are
	for i in n:
		var a: Vector3 = p if i == 0 else _pts[i][0]
		var b: Vector3 = _pts[mini(i + 1, n - 1)][0]
		var c: Vector3 = _pts[maxi(i - 1, 0)][0]
		var d := (c - b)
		var s := d.cross(cam - a).normalized() * (0.08 + 0.03 * trail_pow) * sqrt(1.0 - float(i) / n)
		var k := (1.0 - float(i) / n)
		var col := Color(tc.r, tc.g, tc.b, k * (k * 0.5 + 0.5) * (0.7 + 0.3 * trail_pow))      # the colour is information: soft shots show it too
		_im.surface_set_color(col); _im.surface_set_uv(Vector2(0, float(i) / n)); _im.surface_add_vertex(a + s)
		_im.surface_set_color(col); _im.surface_set_uv(Vector2(1, float(i) / n)); _im.surface_add_vertex(a - s)
	_im.surface_end()

func _process(dt: float) -> void:
	for w in _waves:
		if w.visible:
			var age: float = w.get_meta("age") + dt / 0.38
			w.set_meta("age", age)
			(w.material_override as ShaderMaterial).set_shader_parameter("age", minf(age, 1.0))
			w.visible = age < 1.0
	for m in _marks:
		if m.visible:
			var l: float = m.get_meta("life", 0.0) - dt
			m.set_meta("life", l)
			(m.material_override as ShaderMaterial).set_shader_parameter("amount", clampf(l * 0.4, 0, 1))
			m.visible = l > 0.0
