class_name Fruit extends Node3D
## A fruit athlete. All motion is procedural: planted gait, two-bone reach to the true contact point, springs for
## squash, leaves and lean. Model space: faces +Z, right hand on -X.

const SCALE := 1.12
const L1 := 0.27
const L2 := 0.25
const GRIP := 0.345            # grip to racket sweet spot
const EMOTES: Array[String] = ["", "Vamos!", "Come get it", "Slow clap", "Ha. Ha.", "Hips don't lie", "Boooring", "Kiss goodbye"]

var info: Dictionary
var skel: Skeleton3D
var mouth: MeshInstance3D
var racket: Node3D
var eye_mat: ShaderMaterial
var skin_mat: ShaderMaterial
var racket_pos := Vector3.ZERO       # world position of the sweet spot
var racket_dir := Vector3.UP
var step_cb := Callable()            # called on each footfall with (world pos, strength)

var _b := {}                         # bone name -> index
var _rest := {}                      # bone name -> model-space rest origin
var _par := {}
var _g := {}                         # bone name -> model-space pose this frame
var _phase := 0.0
var _yaw := 0.0
var _hand := Vector3(-0.2, 0.98, 0.36)
var _dir := Vector3(0.2, 0.8, 0.5).normalized()
var _lh := Vector3(0.12, 0.98, 0.36)
var _twist := 0.0
var _lean := Vector2.ZERO
var _vprev := Vector3.ZERO
var _sq := 0.0
var _sqv := 0.0
var _tuft := Vector2.ZERO
var _tuftv := Vector2.ZERO
var _crouch := 0.3
var _look := Vector2.ZERO
var _blink := 0.0
var _t := randf() * 10.0
var _shape := {"smile": 0.0, "grit": 0.0, "shout": 0.0, "frown": 0.0}
var _was_air := false
var _brow := 0.0
var _feet := [Vector3(0.14, 0, 0.03), Vector3(-0.14, 0, -0.03)]
var _flash := 0.0
var _foot_side := 0

static func make(char_i: int) -> Fruit:
	var f := Fruit.new()
	f.info = Looks.ch(char_i)
	f._build()
	return f

func _build() -> void:
	var m: Node3D = load("res://assets/models/char_%s.glb" % info.id).instantiate()
	m.scale = Vector3.ONE * SCALE
	add_child(m)
	skel = m.find_children("*", "Skeleton3D", true, false)[0]
	var own := Looks.dress(m, info)
	eye_mat = own.eye
	skin_mat = own.skin
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		if mi.name.begins_with("Mouth"):
			mouth = mi
		mi.extra_cull_margin = 1.0
	for i in skel.get_bone_count():
		var n := skel.get_bone_name(i)
		_b[n] = i
		_rest[n] = skel.get_bone_global_rest(i).origin
		var p := skel.get_bone_parent(i)
		_par[n] = skel.get_bone_name(p) if p >= 0 else ""
	racket = load("res://assets/models/racket.glb").instantiate()
	Looks.dress(racket, info)
	racket.scale = Vector3.ONE * SCALE
	add_child(racket)

func bump(v: float) -> void:
	_sqv += v

func flash(v := 1.0) -> void:
	_flash = v

static func _k(rate: float, dt: float) -> float:
	return 1.0 - exp(-rate * dt)

## d: pos vel yaw st t charge hit_in over side contact btn kind look emote emote_t mood serve ball_hand dash speed_scale
func drive(d: Dictionary, dt: float) -> void:
	dt = minf(dt, 0.05)
	_t += dt
	position = d.pos
	var vel: Vector3 = d.vel
	_yaw = lerp_angle(_yaw, d.yaw, _k(12.0, dt))
	rotation.y = _yaw
	var inv := Basis(Vector3.UP, _yaw).inverse()
	var lv := inv * vel
	var acc := inv * (vel - _vprev) / maxf(dt, 0.001)
	_vprev = vel
	var speed := lv.length()
	var st: int = d.st
	var over: bool = d.over
	var c: Vector3 = (inv * (Vector3(d.contact) - Vector3(d.pos))) / SCALE

	# --- jump for overheads, timed so the peak is the contact
	var air := 0.0
	var hit_in: float = d.hit_in
	if over and st in [Pl.SWING, Pl.RECOVER] and hit_in < 90.0:
		var hgt := clampf((c.y - 1.86), 0.0, 0.75)
		var u := hit_in / 13.0
		if absf(u) < 1.0:
			air = hgt * (1.0 - u * u)
	var mood: int = d.mood
	var emote: int = d.emote
	var et: float = d.emote_t
	if emote == 0 and mood > 0:
		air = maxf(air, absf(sin(_t * 7.5)) * 0.20 * mood)
	if _was_air and air <= 0.02:
		_sqv += 3.2
		if step_cb.is_valid():
			step_cb.call(global_position, 1.0)
	_was_air = air > 0.06

	# --- gait
	var gw := smoothstep(0.25, 1.6, speed)
	var tc := lerpf(0.60, 0.40, clampf(speed / 8.0, 0.0, 1.0))
	var o_phase := _phase
	_phase = fposmod(_phase + dt / tc * gw, 1.0)
	if gw > 0.5 and (int(_phase * 2.0) != int(o_phase * 2.0)):
		if step_cb.is_valid():
			step_cb.call(global_position, clampf(speed / 9.0, 0.1, 1.0))
	var dirv := lv / speed if speed > 0.05 else Vector3.FORWARD
	var stride := speed * tc * 0.42
	var ready := 1.0 - gw
	var want_c := 0.32 if mood == 0 else 0.05
	if st == Pl.CHARGE:
		want_c = 0.5
	elif st == Pl.SWING and not over:
		want_c = clampf(1.15 - c.y, 0.25, 1.0)
	if mood < 0:
		want_c = 0.15
	_crouch = lerpf(_crouch, want_c, _k(11.0, dt))
	var bounce := sin(_t * 9.0) * 0.010 * ready * (1.0 if mood == 0 and emote == 0 else 0.3)
	var bob := -absf(sin(_phase * TAU)) * 0.045 * gw + bounce

	# --- springs
	_lean = _lean.lerp(Vector2(clampf(lv.z * 0.035 + acc.z * 0.0035, -0.38, 0.42), clampf(-lv.x * 0.035 - acc.x * 0.0035, -0.40, 0.40)), _k(9.0, dt))
	_sqv += (-_sq * 260.0 - _sqv * 15.0) * dt
	_sq = clampf(_sq + _sqv * dt, -0.22, 0.26)
	var tacc := Vector2(clampf(-acc.z * 0.012, -0.8, 0.8), clampf(acc.x * 0.012, -0.8, 0.8))
	_tuftv += ((tacc - _tuft) * 190.0 - _tuftv * 9.0) * dt
	_tuftv.x += _sqv * dt * 2.0
	_tuft = (_tuft + _tuftv * dt).clamp(Vector2(-0.9, -0.9), Vector2(0.9, 0.9))

	# --- swing
	var S := _swing(d, c, dt)
	var tw_t: float = S.twist
	var arm_exact: float = S.exact
	_twist = lerpf(_twist, tw_t, _k(26.0 if st in [Pl.SWING, Pl.RECOVER] else 9.0, dt))
	var lean_f: float = S.lean

	# --- emotes and moods override arms
	var E := _emote(emote, et, mood)
	var ew: float = E.w
	if ew > 0.0 and st == Pl.IDLE:
		S.hand = Vector3(S.hand).lerp(E.r, ew); S.dir = Vector3(S.dir).slerp(E.rd, ew); S.left = Vector3(S.left).lerp(E.l, ew)
	else:
		ew = 0.0
	if d.serve and st == Pl.IDLE:
		S.left = Vector3(0.20, 0.92, 0.40)
	var kh := _k(26.0 if st != Pl.IDLE else 11.0, dt)
	_hand = _hand.lerp(S.hand, maxf(kh, arm_exact))
	_dir = _dir.slerp(Vector3(S.dir).normalized(), maxf(kh, arm_exact)).normalized()
	_lh = _lh.lerp(S.left, _k(14.0, dt))

	# --- hips, body
	var hip_y: float = _rest["hips"].y - 0.10 * _crouch + bob + air
	var sway := sin(_phase * TAU) * 0.035 * gw + float(E.sway) * ew
	var hipb := Basis.from_euler(Vector3(_lean.x * 0.5, _twist * 0.35 + float(E.yaw) * ew, _lean.y * 0.6 + sway))
	_g["root"] = Transform3D(Basis.IDENTITY, Vector3.ZERO)
	_g["hips"] = Transform3D(hipb, Vector3(sway * 0.6, hip_y, -0.02 * _crouch))
	var sq := _sq + sin(_t * 2.3) * 0.008
	var bb := hipb * Basis.from_euler(Vector3(_lean.x * 0.5 + 0.10 * _crouch + lean_f + float(E.pitch) * ew, _twist * 0.65, _lean.y * 0.4))
	var body_t := Transform3D(bb, _g["hips"] * _off("body"))
	_g["body"] = Transform3D(bb.scaled_local(Vector3(1.0 + sq * 0.55, 1.0 - sq, 1.0 + sq * 0.55)), body_t.origin)
	# head follows the ball
	var lk: Vector3 = inv * (Vector3(d.look) - (Vector3(d.pos) + Vector3(0, 1.25, 0)))
	var ly := clampf(atan2(lk.x, maxf(lk.z, 0.05)) - _twist, -0.75, 0.75)
	var lp := clampf(atan2(lk.y, Vector2(lk.x, lk.z).length()), -0.5, 0.95)
	if mood < 0:
		lp = -0.45; ly = sin(_t * 1.7) * 0.35
	if ew > 0.5:
		lp = E.look.y; ly = E.look.x
	_look = _look.lerp(Vector2(ly, lp), _k(13.0, dt))
	var tb := bb * Basis.from_euler(Vector3(-_look.y * 0.32 - _lean.x * 0.4 - _tuft.x * 0.06, _look.x * 0.42, float(E.tilt) * ew - _tuft.y * 0.06))
	_g["top"] = Transform3D(tb.scaled_local(Vector3(1.0 + sq * 0.4, 1.0 - sq * 0.9, 1.0 + sq * 0.4)), _g["body"] * _off("top"))
	_child("tuft", "top", Basis.from_euler(Vector3(_tuft.x * 0.55, 0, _tuft.y * 0.55)))
	_child("tuft2", "tuft", Basis.from_euler(Vector3(_tuft.x * 0.9, 0, _tuft.y * 0.9)))

	_face(d, dt, mood, emote, ew, st)

	# --- legs
	for i in 2:
		var sd := 1.0 if i == 0 else -1.0
		var n := "L" if i == 0 else "R"
		var ph := fposmod(_phase + (0.0 if i == 0 else 0.5), 1.0)
		var fp := Vector3(sd * (0.135 + 0.055 * ready * (0.4 + _crouch)), 0, 0.02 * sd + 0.02)
		var lift := 0.0
		var pitch := 0.0
		if ph < 0.42:                                       # stance
			var s := ph / 0.42
			fp += dirv * stride * (0.5 - s) * gw
			pitch = smoothstep(0.7, 1.0, s) * 0.5 * gw
		else:
			var s := (ph - 0.42) / 0.58
			fp += dirv * stride * (-0.5 + (s * s * (3.0 - 2.0 * s))) * gw
			lift = sin(s * PI) * (0.06 + 0.022 * speed) * gw
			pitch = lerpf(0.9, -0.25, s) * gw
		if ready > 0.5 and (st == Pl.SWING or st == Pl.RECOVER) and not over:      # step into the ball
			fp.z += (0.16 if (sd > 0) == (int(d.side) > 0) else -0.12) * ready
		if ew > 0.0:
			fp += (E.fl if i == 0 else E.fr) * ew
		if air > 0.0:
			fp.y += air
			fp.z -= 0.16 * clampf(air * 3.0, 0, 1) * (1.0 if i == 0 else 0.3)
			pitch += 0.9 * clampf(air * 3.0, 0, 1)
		_feet[i] = _feet[i].lerp(fp, _k(40.0, dt))
		var ank: Vector3 = _feet[i] + Vector3(0, _rest["footL"].y + lift, 0)
		var hip: Vector3 = _g["hips"] * _off("thigh" + n)
		_limb("thigh" + n, "shin" + n, "foot" + n, hip, ank, Vector3(sd * 0.25, 0.1, 1.0), Vector3.DOWN, Vector3.BACK)
		_g["foot" + n] = Transform3D(Basis.from_euler(Vector3(pitch, sd * 0.22 + hipb.get_euler().y * 0.4, 0)), _g["foot" + n].origin)

	# --- arms
	var shR: Vector3 = _g["body"] * _off("armR")
	var hr := _hand + Vector3(0, (hip_y - _rest["hips"].y) * (1.0 - arm_exact) + (0.0 if arm_exact > 0 else 0.0), 0)
	_limb("armR", "foreR", "handR", shR, hr, Vector3(-0.35, -0.8, -0.5), Vector3.LEFT, Vector3.DOWN)
	var shL: Vector3 = _g["body"] * _off("armL")
	var hl := _lh + Vector3(0, hip_y - _rest["hips"].y, 0)
	_limb("armL", "foreL", "handL", shL, hl, Vector3(0.45, -0.8, -0.3), Vector3.RIGHT, Vector3.DOWN)
	# racket: Z along the head, Y the hitting face normal
	var z := _dir
	var fn := Vector3(S.face)
	var y := (fn - z * fn.dot(z))
	y = y.normalized() if y.length() > 0.05 else z.cross(Vector3.RIGHT).normalized()
	var rb := Basis(y.cross(z), y, z)
	_g["handR"] = Transform3D(rb, _g["handR"].origin)
	racket.transform = Transform3D(rb.scaled(Vector3.ONE * SCALE), (_g["handR"].origin + rb * Vector3(-0.085, -0.03, 0.0) * 0.0) * SCALE)
	racket.position += rb * Vector3(-0.030, -0.030, 0.0) * SCALE
	var gt := Transform3D(Basis(Vector3.UP, _yaw), position)
	racket_pos = gt * (racket.position + z * GRIP * SCALE)
	racket_dir = gt.basis * z

	_apply()
	_flash = maxf(0.0, _flash - dt * 5.0)
	skin_mat.set_shader_parameter("flash", _flash * 0.6)

func _off(n: String) -> Vector3:
	return _rest[n] - _rest[_par[n]]

func _child(n: String, p: String, b: Basis) -> void:
	_g[n] = Transform3D(_g[p].basis * b, _g[p] * _off(n))

func _apply() -> void:
	for n: String in _b:
		var g: Transform3D = _g.get(n, Transform3D.IDENTITY)
		if not _g.has(n):
			continue
		var p: String = _par[n]
		skel.set_bone_pose(_b[n], (_g[p].affine_inverse() * g) if p != "" else g)

## Two-bone reach. Stretches like a cartoon when the target is out of range.
func _limb(a: String, b: String, c: String, s: Vector3, t: Vector3, pole: Vector3, axis: Vector3, bend: Vector3) -> void:
	var l1: float = (_rest[b] - _rest[a]).length()
	var l2: float = (_rest[c] - _rest[b]).length()
	var dv := t - s
	var dist := maxf(dv.length(), 0.02)
	var k := clampf(dist / ((l1 + l2) * 0.995), 1.0, 1.7)
	l1 *= k; l2 *= k
	var u := dv / dist
	dist = clampf(dist, absf(l1 - l2) + 0.01, (l1 + l2) * 0.9999)
	var ca := clampf((l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist), -1.0, 1.0)
	var pp := pole - u * pole.dot(u)
	pp = pp.normalized() if pp.length() > 0.01 else Vector3.UP
	var e := s + (u * ca + pp * sqrt(1.0 - ca * ca)) * l1
	var endp := s + u * dist
	var rest_f := Basis(axis, bend, axis.cross(bend))
	_g[a] = Transform3D(_aim(e - s, -pp, k, rest_f, axis), s)
	_g[b] = Transform3D(_aim(endp - e, -pp, k, rest_f, axis), e)
	_g[c] = Transform3D(_g[b].basis.orthonormalized(), endp)

func _aim(d: Vector3, bend: Vector3, k: float, rest_f: Basis, _axis: Vector3) -> Basis:
	var x := d.normalized()
	var y := bend - x * bend.dot(x)
	y = y.normalized() if y.length() > 0.01 else x.cross(Vector3.UP).normalized()
	var th := 1.0 / sqrt(k)
	return Basis(x * k, y * th, x.cross(y) * th) * rest_f.inverse()

# ------------------------------------------------------------------ swings

static func _ease_in(x: float, p: float) -> float:
	return pow(clampf(x, 0.0, 1.0), p)

func _swing(d: Dictionary, c: Vector3, _dt: float) -> Dictionary:
	var st: int = d.st
	var rdy := {"hand": Vector3(-0.24, 0.80, 0.40), "dir": Vector3(0.42, 0.42, 0.80), "left": Vector3(0.12, 0.86, 0.50), "face": Vector3(-0.2, -0.4, 1.0), "twist": 0.0, "exact": 0.0, "lean": 0.0}
	if d.mood < 0:
		rdy.hand = Vector3(-0.36, 0.62, 0.10); rdy.dir = Vector3(-0.1, -0.8, 0.5); rdy.left = Vector3(0.40, 0.58, 0.05)
	if st == Pl.IDLE:
		if Vector3(d.vel).length() > 3.2 and d.mood == 0:      # pump the arms when sprinting
			var sw := sin(_phase * TAU)
			rdy.hand = Vector3(-0.34, 0.92 + 0.06 * sw, 0.16 + 0.22 * sw); rdy.dir = Vector3(-0.1, 0.75, 0.6)
			rdy.left = Vector3(0.38, 0.92 - 0.06 * sw, 0.10 - 0.24 * sw)
		return rdy
	var ch := clampf(float(d.charge), 0.0, 1.0)
	var big := 0.45 + 0.55 * ch
	var sd: float = d.side
	var btn: int = d.btn
	var back: Vector3; var bdir: Vector3; var fol: Vector3; var fdir: Vector3; var left := rdy.left as Vector3; var tw: float
	if d.over:
		back = Vector3(-0.36, 1.42, -0.20); bdir = Vector3(0.05, 0.35, -0.95)
		fol = Vector3(0.20, 0.72, 0.42); fdir = Vector3(0.45, -0.55, 0.6)
		if btn & Inp.SLICE:
			fol = Vector3(0.12, 1.05, 0.50); fdir = Vector3(0.5, 0.1, 0.8)
		left = Vector3(0.24, 1.62, 0.30)
		tw = -0.85
	elif sd > 0:
		back = Vector3(-0.30 - 0.32 * big, 1.0, 0.10 - 0.34 * big); bdir = Vector3(-0.45, 0.65, -0.55 * big)
		fol = Vector3(0.24, 1.24, 0.40); fdir = Vector3(0.55, 0.75, -0.1)
		left = Vector3(0.10, 1.05, 0.46)
		tw = -0.95 * big
	else:
		back = Vector3(0.24 + 0.12 * big, 0.98, 0.22 - 0.24 * big); bdir = Vector3(0.6, 0.6, -0.5 * big)
		fol = Vector3(-0.58, 1.22, 0.26); fdir = Vector3(-0.55, 0.75, 0.0)
		left = back + Vector3(0.10, 0.04, 0.02)
		tw = 0.90 * big
	if not d.over:
		if btn & Inp.SLICE:
			back.y += 0.30 * big; fol.y -= 0.42; fdir.y *= 0.2
		elif btn & Inp.TOP:
			back.y -= 0.20 * big; fol.y += 0.14
		elif btn & Inp.LOB:
			back.y -= 0.34 * big; bdir.y = -0.3; fol = Vector3(-0.10 * sd, 1.62, 0.30); fdir = Vector3(0.1, 0.9, -0.4)
	bdir = bdir.normalized(); fdir = fdir.normalized()
	if st == Pl.CHARGE:
		var trem := sin(_t * 46.0) * 0.008 * ch
		return {"hand": back + Vector3(trem, 0, trem), "dir": bdir, "left": left, "face": Vector3(sd * -0.6, -0.2, 0.7), "twist": tw, "exact": 0.0, "lean": 0.05}

	var hit_in: float = d.hit_in
	if hit_in > 90.0:                     # a whiff still swings at where the ball might have been
		c = Vector3(-0.62 * sd, 1.0, 0.45)
		hit_in = 9.0 - float(d.t) if st == Pl.SWING else -float(d.t) - 3.0
	var shoulder := Vector3(-0.30, (1.02 if not d.over else 1.25), 0.0)
	var cdir := (c - shoulder)
	if d.over:
		cdir = Vector3(cdir.x * 0.35, 1.0, 0.18)
	else:
		cdir = Vector3(cdir.x, cdir.y * 0.45 - 0.02, cdir.z * 0.7)
	cdir = cdir.normalized()
	var hand_c := c - cdir * GRIP
	var face := Vector3(0, 0.0 if not d.over else 0.25, 1.0)
	if hit_in >= 0.0:
		var span := maxf(float(d.t) + hit_in, 2.0)
		var u := clampf(1.0 - hit_in / span, 0.0, 1.0)
		var e := _ease_in(u, 2.1)
		var ctrl := back.lerp(hand_c, 0.5) + (Vector3(-0.10 * sd, -0.10, -0.05) if not d.over else Vector3(-0.12, 0.10, -0.10))
		var hp := back.lerp(ctrl, e).lerp(ctrl.lerp(hand_c, e), e)
		return {"hand": hp, "dir": bdir.slerp(cdir, _ease_in(u, 3.0)), "left": left.lerp(Vector3(0.36, 1.0, 0.05), e), "face": face,
			"twist": lerpf(tw, 0.12 * sd, e), "exact": _ease_in(u, 1.5), "lean": 0.16 * e if d.over else 0.06}
	var a := clampf(-hit_in / (9.0 + 4.0 * ch), 0.0, 1.0)
	var e2 := 1.0 - pow(1.0 - a, 2.4)
	var mid := (hand_c + fol) * 0.5 + Vector3(0, 0.0, 0.26)
	var hp2 := hand_c.lerp(mid, e2).lerp(mid.lerp(fol, e2), e2)
	return {"hand": hp2, "dir": cdir.slerp(fdir, e2), "left": Vector3(0.40, 0.95, -0.02), "face": face.lerp(Vector3(sd * 0.8, 0, 0.3), e2),
		"twist": lerpf(0.12 * sd, 0.75 * sd, e2), "exact": 1.0 - a * 0.8, "lean": (0.30 if d.over else 0.08) * (1.0 - a)}

# ------------------------------------------------------------------ attitude

func _emote(id: int, tleft: float, mood: int) -> Dictionary:
	var e := {"w": 0.0, "r": Vector3(-0.2, 1, 0.4), "rd": Vector3.UP, "l": Vector3(0.2, 1, 0.4), "sway": 0.0, "yaw": 0.0, "pitch": 0.0, "tilt": 0.0, "look": Vector2.ZERO,
		"fl": Vector3.ZERO, "fr": Vector3.ZERO, "face": "smile"}
	if id == 0:
		if mood > 0:
			var p := absf(sin(_t * 7.5))
			e.w = 1.0
			e.r = Vector3(-0.34, 1.52 + 0.12 * p, 0.16); e.rd = Vector3(-0.2, 1, 0.1).normalized()
			e.l = Vector3(0.36, 1.40 + 0.16 * p, 0.20); e.face = "shout"; e.look = Vector2(0, 0.3)
		return e
	var u := 130.0 - tleft
	e.w = smoothstep(0.0, 10.0, u) * smoothstep(0.0, 12.0, tleft)
	var s := sin(_t * 10.0)
	match id:
		1:      # Vamos: knee up, fist pump
			var p := absf(sin(_t * 8.0))
			e.l = Vector3(0.26, 0.95 + 0.26 * p, 0.42); e.r = Vector3(-0.42, 0.85, 0.05); e.rd = Vector3(-0.3, -0.6, 0.4).normalized()
			e.pitch = 0.18 - 0.22 * p; e.face = "shout"; e.fl = Vector3(0, 0.12 * p, 0.10); e.look = Vector2(0, 0.25)
		2:      # Come get it: beckon with the free hand
			e.l = Vector3(0.20, 1.02 + 0.09 * maxf(0, s), 0.50 - 0.12 * maxf(0, s)); e.r = Vector3(-0.40, 1.12, -0.12); e.rd = Vector3(-0.3, 0.6, -0.8).normalized()
			e.tilt = 0.16; e.sway = 0.06; e.look = Vector2(0, 0.1); e.pitch = -0.08
		3:      # Slow clap: hand against racket face
			var p := pow(maxf(0.0, sin(_t * 5.0)), 6.0)
			e.l = Vector3(0.24 - 0.17 * p, 1.05, 0.46); e.r = Vector3(-0.20, 0.86, 0.44); e.rd = Vector3(0.35, 0.9, 0.1).normalized()
			e.tilt = -0.12; e.face = "frown"; e.look = Vector2(0.1, 0)
		4:      # Point and laugh
			e.l = Vector3(0.14, 1.12, 0.72); e.r = Vector3(-0.16, 0.76, 0.34); e.rd = Vector3(0.8, 0.2, 0.3).normalized()
			e.pitch = -0.16 + 0.07 * sin(_t * 19.0); e.face = "smile"; e.look = Vector2(0, 0.22)
		5:      # Hips don't lie
			e.sway = sin(_t * 8.0) * 0.26; e.yaw = cos(_t * 8.0) * 0.30
			e.l = Vector3(0.40, 1.25 + 0.14 * s, 0.10); e.r = Vector3(-0.40, 1.25 - 0.14 * s, 0.10); e.rd = Vector3(-0.3, 1, 0.1).normalized()
			e.fl = Vector3(0.03, maxf(0, s) * 0.05, 0); e.fr = Vector3(-0.03, maxf(0, -s) * 0.05, 0); e.tilt = -0.10 * s
		6:      # Boring: yawn, lean on the racket
			e.r = Vector3(-0.40, 0.52, 0.22); e.rd = Vector3(-0.15, -1, 0.05).normalized(); e.l = Vector3(0.05, 1.12, 0.42)
			e.tilt = 0.24; e.sway = -0.12; e.look = Vector2(-0.3, 0.5); e.face = "shout"
		7:      # Kiss goodbye: blow it, then bow
			var k := smoothstep(30.0, 48.0, u)
			var b := smoothstep(66.0, 84.0, u) * smoothstep(12.0, 30.0, tleft)
			e.l = Vector3(0.05, 1.08, 0.40).lerp(Vector3(0.40, 1.20, 0.55), k); e.r = Vector3(-0.42, 0.90, -0.05).lerp(Vector3(-0.50, 1.0, -0.20), b)
			e.rd = Vector3(-0.4, 0.4, -0.6).normalized(); e.pitch = 0.75 * b; e.face = "smile"
	return e

func _face(d: Dictionary, dt: float, mood: int, emote: int, ew: float, st: int) -> void:
	_blink -= dt
	if _blink < -0.12:
		_blink = 1.2 + fposmod(_t * 7.31, 3.2)
	var want := {"smile": 0.0, "grit": 0.0, "shout": 0.0, "frown": 0.0}
	var brow := 0.0
	var open := 0.0
	if ew > 0.3:
		want[_emote(emote, d.emote_t, mood).face] = 1.0
		open = 0.25 if emote != 6 else -0.5
		brow = 0.35
	elif mood < 0:
		want.frown = 1.0; brow = 0.6; open = -0.25
	elif st == Pl.CHARGE:
		want.grit = 0.5 + 0.5 * float(d.charge); brow = -0.8; open = -0.05
	elif st == Pl.SWING or (st == Pl.RECOVER and d.t < 7.0):
		want.shout = 0.55 + 0.45 * float(d.charge); brow = -0.5; open = 0.5
	elif Vector3(d.vel).length() > 4.5:
		want.grit = 0.6; open = 0.35; brow = 0.2
	for k: String in _shape:
		_shape[k] = lerpf(_shape[k], want[k], _k(18.0, dt))
		if mouth:
			mouth.set("blend_shapes/" + k, _shape[k])
	_brow = lerpf(_brow, brow, _k(14.0, dt))
	var lid := lerpf(-0.15, -0.95, clampf(1.0 - float(info.lids) + open, 0.0, 1.0)) - _look.y * 0.25
	if _blink < 0.0:
		lid = lerpf(lid, 1.15, sin(clampf(-_blink / 0.12, 0, 1) * PI))
	for n: String in ["L", "R"]:
		var sd := 1.0 if n == "L" else -1.0
		_child("lid" + n, "top", Basis(Vector3.RIGHT, lid))
		_child("brow" + n, "top", Basis(Vector3.BACK, sd * _brow * 0.38))
		_g["brow" + n].origin += _g["top"].basis * Vector3(0, _brow * 0.018 + maxf(0.0, open) * 0.03, 0)
	eye_mat.set_shader_parameter("look", Vector2(clampf(_look.x * 1.2, -1, 1), clampf(_look.y * 1.1, -0.9, 0.9)))
	eye_mat.set_shader_parameter("pupil", 0.17 - 0.03 * float(st == Pl.CHARGE) + 0.02 * maxf(0.0, float(mood)))

## A neutral pose dictionary for menus and tests.
static func still(pos := Vector3.ZERO, yaw := 0.0) -> Dictionary:
	return {"pos": pos, "vel": Vector3.ZERO, "yaw": yaw, "st": Pl.IDLE, "t": 0.0, "charge": 0.0, "hit_in": 99.0, "over": false, "side": 1, "contact": Vector3.ZERO,
		"btn": Inp.FLAT, "look": pos + Vector3(0, 1.3, 0) + Basis(Vector3.UP, yaw) * Vector3(0, 0, 5), "emote": 0, "emote_t": 0.0, "mood": 0, "serve": false}
