class_name Looks
## Characters' identities and the materials that replace the glTF placeholders.

const CHARS: Array[Dictionary] = [
	{"id": "mango", "name": "Don Mango", "tag": "Ripe, rich and never in a hurry.", "accent": Color(0.08, 0.42, 0.28), "racket": [Color(0.05, 0.10, 0.08), Color(1.0, 0.70, 0.15)], "lids": 0.42, "voice": 0.82},
	{"id": "melon", "name": "Big Melo", "tag": "Ninety percent water. Ten percent grudge.", "accent": Color(0.86, 0.10, 0.14), "racket": [Color(0.75, 0.06, 0.10), Color(0.08, 0.30, 0.12)], "lids": 0.30, "voice": 0.62},
	{"id": "pine", "name": "Colada", "tag": "Shows up late. Still tanned.", "accent": Color(0.95, 0.25, 0.55), "racket": [Color(0.98, 0.36, 0.60), Color(0.15, 0.85, 0.80)], "lids": 0.35, "voice": 1.05},
	{"id": "banana", "name": "Slim Peel", "tag": "Slips past everyone, mostly his exes.", "accent": Color(0.15, 0.22, 0.62), "racket": [Color(0.10, 0.14, 0.42), Color(1.0, 0.85, 0.20)], "lids": 0.48, "voice": 1.18},
	{"id": "berry", "name": "Bloody Berry", "tag": "Sweet for exactly one game.", "accent": Color(0.10, 0.10, 0.12), "racket": [Color(0.07, 0.07, 0.09), Color(0.95, 0.10, 0.22)], "lids": 0.34, "voice": 1.42},
	{"id": "lemon", "name": "Sourpuss", "tag": "Has filed a complaint about your serve.", "accent": Color(0.20, 0.55, 0.30), "racket": [Color(0.12, 0.40, 0.22), Color(1.0, 0.95, 0.35)], "lids": 0.38, "voice": 1.30},
	{"id": "avo", "name": "Avo Cardio", "tag": "Ripe for eleven minutes. This is one of them.", "accent": Color(0.98, 0.45, 0.10), "racket": [Color(0.98, 0.45, 0.10), Color(0.15, 0.24, 0.08)], "lids": 0.26, "voice": 0.95},
	{"id": "dragon", "name": "Draco Pitaya", "tag": "Looks lethal. Tastes of nothing.", "accent": Color(0.38, 0.88, 0.38), "racket": [Color(0.32, 0.06, 0.34), Color(0.45, 0.95, 0.40)], "lids": 0.32, "voice": 0.74},
	{"id": "guava", "name": "Guava Lova", "tag": "Smells amazing. Has been told.", "accent": Color(0.96, 0.36, 0.46), "racket": [Color(0.96, 0.36, 0.46), Color(0.98, 0.92, 0.45)], "lids": 0.40, "voice": 1.12},
	{"id": "orange", "name": "Big Juice", "tag": "Not from concentrate. Rarely concentrates.", "accent": Color(0.08, 0.36, 0.78), "racket": [Color(0.06, 0.22, 0.55), Color(1.0, 0.55, 0.10)], "lids": 0.30, "voice": 0.70},
	{"id": "apple", "name": "Granny Smash", "tag": "Knits between points. Takes no prisoners.", "accent": Color(0.50, 0.20, 0.56), "racket": [Color(0.42, 0.16, 0.48), Color(0.66, 0.88, 0.28)], "lids": 0.36, "voice": 1.36},
	{"id": "grape", "name": "Sour Grapes", "tag": "Did not want to win anyway.", "accent": Color(0.52, 0.76, 0.20), "racket": [Color(0.26, 0.06, 0.34), Color(0.70, 0.92, 0.25)], "lids": 0.44, "voice": 1.00},
]

static var _cache := {}

static func ch(i: int) -> Dictionary:
	return CHARS[posmod(i, CHARS.size())]

static func solid(c: Color, rough := 0.5, metal := 0.0, grain := 0.05, emit := 0.0, weave := 0.0) -> ShaderMaterial:
	var key := "%s|%s|%s|%s|%s|%s" % [c, rough, metal, grain, emit, weave]
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/shaders/solid.gdshader")
	m.set_shader_parameter("color", c)
	m.set_shader_parameter("rough", rough)
	m.set_shader_parameter("metal", metal)
	m.set_shader_parameter("grain", grain)
	m.set_shader_parameter("emit", emit)
	m.set_shader_parameter("weave", weave)
	_cache[key] = m
	return m

static func skin(id: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/shaders/skin.gdshader")
	for k: String in ["albedo", "normal", "orm"]:
		m.set_shader_parameter(k + "_tex", load("res://assets/tex/%s_%s.png" % [id, k]))
	return m

## Swap every placeholder surface for a game material. Returns the {skin, eye, mouth} instances this character owns.
static func dress(root: Node, c: Dictionary) -> Dictionary:
	var own := {"skin": skin(c.id), "eye": ShaderMaterial.new(), "mouth": ShaderMaterial.new()}
	own.eye.shader = preload("res://assets/shaders/eye.gdshader")
	own.mouth.shader = preload("res://assets/shaders/mouth.gdshader")
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var b := mi.mesh.surface_get_material(s) as BaseMaterial3D
			if b == null:
				continue
			var col := b.albedo_color
			var m: Material
			match b.resource_name:
				"skin": m = own.skin
				"eye": m = own.eye
				"mouth": m = own.mouth
				"limb":
					m = solid(col, b.roughness, b.metallic)
				"accent": m = solid(c.accent, 0.8, 0.0, 0.10, 0.0, 0.8) if c.id != "dragon" and c.id != "grape" else solid(c.accent, 0.45)      # theirs are leaves, not towelling
				"white": m = solid(col, 0.75, 0.0, 0.05, 0.0, 0.4)
				"gold": m = solid(Color(1.0, 0.70, 0.20), 0.22, 0.85, 0.02)
				"lens":
					m = ShaderMaterial.new()
					m.shader = preload("res://assets/shaders/lens.gdshader")
				"r_face": m = racket_mat(c)
				"r_rim": m = solid(c.racket[1], 0.35)
				_: m = solid(col, b.roughness, b.metallic)
			mi.set_surface_override_material(s, m)
	for sk: Skeleton3D in root.find_children("*", "Skeleton3D", true, false):
		for b: Array in [["footL", 0.20], ["footR", 0.20], ["body", 0.52]]:
			_contact(sk, b[0], b[1])
	return own

## Soft shadow on the floor under one bone, so nobody floats when the floodlights cancel out each other's shadows.
static func _contact(sk: Skeleton3D, bone: String, r: float) -> void:
	var at := BoneAttachment3D.new()
	at.bone_name = bone
	sk.add_child(at)
	var mi := MeshInstance3D.new()
	if not _cache.has("ground"):
		var gm := ShaderMaterial.new()
		gm.shader = preload("res://assets/shaders/ground.gdshader")
		gm.render_priority = -2
		_cache["ground"] = QuadMesh.new()
		_cache["ground"].material = gm
	mi.mesh = _cache["ground"]
	mi.scale = Vector3(r, sk.get_bone_global_rest(sk.find_bone(bone)).origin.y, r)
	mi.extra_cull_margin = 2.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	at.add_child(mi)

## The "Faces" setting on a dressed character: 0 dot eyes and a line, 1 the same with cheeks, 2 nothing at all.
static func face(root: Node, style: int) -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.name.begins_with("Eyes") or mi.name.begins_with("Mouth"):
			mi.visible = style < 2
			continue
		var names := range(mi.mesh.get_surface_count()).map(func(s: int) -> String: return mi.mesh.surface_get_material(s).resource_name)
		for s: int in names.size():             # sunglasses need a face to sit on
			var n: String = names[s]
			var off := style == 2 and (n == "lens" or (n == "gold" and "lens" in names))
			if off and not mi.has_meta(n):
				mi.set_meta(n, mi.get_surface_override_material(s))
				mi.set_surface_override_material(s, gone())
			elif not off and mi.has_meta(n):
				mi.set_surface_override_material(s, mi.get_meta(n))
				mi.remove_meta(n)

static func gone() -> ShaderMaterial:
	if not _cache.has("gone"):
		_cache["gone"] = ShaderMaterial.new()
		_cache["gone"].shader = preload("res://assets/shaders/gone.gdshader")
	return _cache["gone"]

static func racket_mat(c: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/shaders/racket.gdshader")
	m.set_shader_parameter("col_a", c.racket[0])
	m.set_shader_parameter("col_b", c.racket[1])
	m.set_shader_parameter("style", CHARS.find(c))
	return m
