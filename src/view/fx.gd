class_name Fx extends Node3D
## Pooled particles, ground marks, the ball's trail and the on-court reading aids.

var _pools := {}
var _marks: Array[MeshInstance3D] = []
var _mark_i := 0
var trail: MeshInstance3D
var _im := ImmediateMesh.new()
var _pts: Array = []              # [pos, age]
var trail_col := Color(1, 1, 0.6)
var trail_pow := 0.0
var shadow: MeshInstance3D
var land: MeshInstance3D
var ring: MeshInstance3D
var reticle: MeshInstance3D
var arrow: MeshInstance3D

func _ready() -> void:
	_pool("spark", 6, 26, 0.35, 5.0, 0.9, Color(1, 0.95, 0.7), 0.035, -4.0, true)
	_pool("juice", 6, 30, 0.75, 4.2, 0.7, Color(1, 0.5, 0.2), 0.055, -11.0, false)
	_pool("dust", 8, 14, 0.55, 1.3, 0.35, Color(0.85, 0.78, 0.66, 0.55), 0.10, -1.0, false)
	_pool("glass", 4, 22, 0.5, 2.8, 0.8, Color(0.65, 0.95, 1.0), 0.03, -6.0, true)
	_pool("confetti", 3, 160, 3.2, 7.0, 0.5, Color(1, 1, 1), 0.07, -3.2, false)
	for i in 10:
		var m := _quad(0.16, "mark")
		m.visible = false
		_marks.append(m)
	trail = MeshInstance3D.new()
	trail.mesh = _im
	var tm := ShaderMaterial.new()
	tm.shader = load("res://assets/shaders/trail.gdshader")
	trail.material_override = tm
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trail.custom_aabb = AABB(Vector3(-40, -2, -40), Vector3(80, 40, 80))
	add_child(trail)
	shadow = _quad(0.34, "blob")
	land = _quad(1.1, "land")
	reticle = _quad(1.3, "reticle")
	arrow = _quad(2.2, "arrow")
	arrow.visible = false
	ring = _quad(1.9, "ring")
	(ring.material_override as ShaderMaterial).render_priority = 5

func _quad(size: float, mode: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	m.mesh = q
	var s := ShaderMaterial.new()
	s.shader = load("res://assets/shaders/marker.gdshader") if mode != "ring" else load("res://assets/shaders/ring.gdshader")
	if mode != "ring":
		s.set_shader_parameter("mode", ["blob", "mark", "land", "reticle", "arrow"].find(mode))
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
		pm.damping_min = 0.5
		pm.damping_max = 2.5
		var c := Curve.new()
		c.add_point(Vector2(0, 1)); c.add_point(Vector2(0.6, 0.8)); c.add_point(Vector2(1, 0))
		if n == "dust":
			c.clear_points(); c.add_point(Vector2(0, 0.5)); c.add_point(Vector2(1, 1.6))
		var ct := CurveTexture.new()
		ct.curve = c
		pm.scale_curve = ct
		pm.color = col
		if n == "confetti":
			var g := Gradient.new()
			g.offsets = PackedFloat32Array([0, 0.25, 0.5, 0.75, 1])
			g.colors = PackedColorArray([Color(1, 0.3, 0.4), Color(1, 0.8, 0.2), Color(0.3, 0.9, 0.5), Color(0.3, 0.7, 1), Color(0.9, 0.4, 1)])
			var gt := GradientTexture1D.new()
			gt.gradient = g
			pm.color_initial_ramp = gt
			pm.angle_max = 360
			pm.angular_velocity_max = 500
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			pm.emission_box_extents = Vector3(3, 0.2, 3)
		elif n == "dust":
			var g := Gradient.new()
			g.colors = PackedColorArray([Color(1, 1, 1, 0.6), Color(1, 1, 1, 0)])
			var gt := GradientTexture1D.new()
			gt.gradient = g
			pm.color_ramp = gt
		p.process_material = pm
		var mesh: Mesh
		if n == "confetti":
			mesh = QuadMesh.new(); mesh.size = Vector2(size, size * 0.6)
		elif n == "juice":
			mesh = SphereMesh.new(); mesh.radius = size * 0.5; mesh.height = size; mesh.radial_segments = 8; mesh.rings = 4
		else:
			mesh = QuadMesh.new(); mesh.size = Vector2(size, size)
		var sm := StandardMaterial3D.new()
		sm.vertex_color_use_as_albedo = true
		sm.roughness = 0.25
		if n != "juice":
			sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			sm.cull_mode = BaseMaterial3D.CULL_DISABLED
		if n in ["spark", "glass", "dust"]:
			sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			sm.albedo_texture = _dot()
		if glow:
			sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			sm.albedo_color = Color(2, 2, 2)
		mesh.surface_set_material(0, sm)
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
	p.speed_scale = 1.0
	p.amount_ratio = clampf(power, 0.15, 1.0)
	p.restart()

func mark(at: Vector3, strong: float) -> void:
	var m := _marks[_mark_i]
	_mark_i = (_mark_i + 1) % _marks.size()
	m.visible = true
	m.position = Vector3(at.x, 0.006 + _mark_i * 0.0002, at.z)
	m.rotation.y = randf() * TAU
	m.scale = Vector3.ONE * (0.8 + strong * 0.6)
	m.set_meta("life", 5.0)

## One of everything, so that its shader is compiled before the first rally. The ring ignores scale, so it is made clear.
func warm_up() -> void:
	(ring.material_override as ShaderMaterial).set_shader_parameter("amount", 0.0)
	for n: String in _pools:
		burst(n, global_position)
	for i in 3:
		draw_trail(global_position + Vector3(0, 0, i * 0.1), 0.0, Vector3.UP)

func reset_trail() -> void:
	_pts.clear()

func draw_trail(p: Vector3, dt: float, cam: Vector3) -> void:
	for e: Array in _pts:
		e[1] += dt
	while not _pts.is_empty() and _pts[-1][1] > 0.26 + 0.12 * trail_pow:
		_pts.pop_back()
	if _pts.is_empty() or (_pts[0][0] as Vector3).distance_to(p) > 0.06:
		_pts.push_front([p, 0.0])
	_im.clear_surfaces()
	if _pts.size() < 3:
		return
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := _pts.size()
	for i in n:
		var a: Vector3 = p if i == 0 else _pts[i][0]
		var b: Vector3 = _pts[mini(i + 1, n - 1)][0]
		var c: Vector3 = _pts[maxi(i - 1, 0)][0]
		var d := (c - b)
		var s := d.cross(cam - a).normalized() * (0.036 + 0.05 * trail_pow) * (1.0 - float(i) / n)
		var k := (1.0 - float(i) / n)
		var col := Color(trail_col.r, trail_col.g, trail_col.b, k * k * (0.35 + 0.65 * trail_pow))
		_im.surface_set_color(col); _im.surface_set_uv(Vector2(0, float(i) / n)); _im.surface_add_vertex(a + s)
		_im.surface_set_color(col); _im.surface_set_uv(Vector2(1, float(i) / n)); _im.surface_add_vertex(a - s)
	_im.surface_end()

func _process(dt: float) -> void:
	for m in _marks:
		if m.visible:
			var l: float = m.get_meta("life", 0.0) - dt
			m.set_meta("life", l)
			(m.material_override as ShaderMaterial).set_shader_parameter("amount", clampf(l * 0.4, 0, 1))
			m.visible = l > 0.0
