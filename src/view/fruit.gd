class_name Fruit extends Node3D
## A fruit athlete. All motion is procedural: planted gait, two-bone reach to the true contact point, springs for
## squash, leaves and lean. Model space: faces +Z, right hand on -X.

const SCALE := 1.07
const SLIM := 0.90             # torso width and depth
const RACKET := 1.32           # racket scale
const GRIP := 0.345 * RACKET / SCALE            # grip to racket sweet spot, in body units
const ARM := 0.50              # comfortable reach; beyond it the body goes along
const EMOTES: Array[String] = ["", "Vamos!", "Come get it", "Slow clap", "Ha. Ha.", "Hips don't lie", "Boooring", "Kiss goodbye"]

## Damped springs (backward Euler, so stable at any frame rate). Overshoot and settle come for free.
class Sp:
	var x := 0.0
	var v := 0.0
	func _init(x0 := 0.0) -> void: x = x0
	func to(t: float, w: float, z: float, dt: float) -> float:
		v = (v + w * w * dt * (t - x)) / (1.0 + 2.0 * z * w * dt + w * w * dt * dt)
		x += v * dt
		return x

class Sp3:
	var x := Vector3.ZERO
	var v := Vector3.ZERO
	func _init(x0 := Vector3.ZERO) -> void: x = x0
	func to(t: Vector3, w: float, z: float, dt: float) -> Vector3:
		v = (v + (t - x) * (w * w * dt)) / (1.0 + 2.0 * z * w * dt + w * w * dt * dt)
		x += v * dt
		return x
	## Follow p exactly this frame but remember how fast it moved, so letting go looks natural.
	func pull(p: Vector3, k: float, dt: float) -> Vector3:
		var o := x
		k = 1.0 - pow(1.0 - k, dt * 60.0)
		x = x.lerp(p, k)
		v = v.lerp(((x - o) / dt).limit_length(9.0), k)
		return x

var info: Dictionary
var skel: Skeleton3D
var racket: Node3D
var eye_mat: ShaderMaterial
var mouth_mat: ShaderMaterial
var skin_mat: ShaderMaterial
var racket_pos := Vector3.ZERO       # world position of the sweet spot
var racket_dir := Vector3.UP
var left_pos := Vector3.ZERO         # world position of the free hand
var vel := Vector3.ZERO              # world velocity as shown
var step_cb := Callable()            # called on each footfall with (world pos, strength)

var _b := {}                         # bone name -> index
var _rest := {}                      # bone name -> model-space rest origin
var _par := {}
var _g := {}                         # bone name -> model-space pose this frame
var _t := randf() * 10.0
var _twirl := 0.0
var _own := {}
var _face_opt := 0
var _yaw := Sp.new()
var _seen := Vector3.ZERO            # position asked for last frame, and how fast it moved
var _pace := Vector3.ZERO
var _slip := Sp3.new()               # shown position minus the asked one
var _gait := false                   # running, as opposed to single steps
var _run := 0.0                      # the same, eased
var _mood := 0.0
var _pose := {}                      # last emote or mood pose, held while it fades
var _hold := 0.0                     # how firmly the hand follows the swing path
var _roll := Vector3.BACK            # racket face normal
var _girth := Vector3.ONE            # torso as an ellipsoid
var _mid := Vector3.ZERO
var _hip := Sp.new()                 # hip and chest turn separately: the hips lead every swing
var _chest := Sp.new()
var _lx := Sp.new()                  # lean: forward, sideways
var _lz := Sp.new()
var _crouch := Sp.new(0.3)
var _root := Sp3.new()               # weight shift
var _hand := Sp3.new(Vector3(-0.2, 0.9, 0.36))
var _dir := Sp3.new(Vector3(0.2, 0.8, 0.5))
var _lh := Sp3.new(Vector3(0.12, 0.9, 0.36))
var _sq := Sp.new()                  # squash (+) and stretch (-)
var _tufx := Sp.new()
var _tufz := Sp.new()
var _jx := Sp.new()                  # the top half wobbles after the bottom half
var _jz := Sp.new()
var _hx := Sp.new()                  # head
var _hy := Sp.new()
var _vprev := Vector3.ZERO
var _phase := 0.0
var _blink := 0.0
var _mouth := Vector3(0.6, 0.0, 0.44)
var _lid := 0.0
var _air := 0.0
var _hop := -1.0                     # seconds into a split-step hop
var _wide := 0.0                     # feet spread after landing
var _flinch := 0.0
var _flinch_d := Vector3.ZERO
var _flash := 0.0
var _fw := [Vector3.ZERO, Vector3.ZERO]      # planted feet, world space
var _fs := [Vector3.ZERO, Vector3.ZERO]      # where the current step started
var _ft := [Vector3.ZERO, Vector3.ZERO]      # and where it is going
var _fp := [1.0, 1.0]                        # step progress
var _fl := [0.0, 0.0]                        # step height
var _pit := [0.0, 0.0]
var _last_foot := 0
var _drag := 0.0                             # how far the standing foot has been left behind
var _placed := false
var _u_span := 9.0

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
	_own = own
	eye_mat = own.eye
	mouth_mat = own.mouth
	skin_mat = own.skin
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		if mi.name.begins_with("Mouth") or mi.name.begins_with("Eyes"):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 1.0
	for i in skel.get_bone_count():
		var n := skel.get_bone_name(i)
		_b[n] = i
		_rest[n] = skel.get_bone_global_rest(i).origin
		var p := skel.get_bone_parent(i)
		_par[n] = skel.get_bone_name(p) if p >= 0 else ""
	var lips: Mesh = (m.find_children("Mouth*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	_mid = Vector3(0, 0.22 + 0.5 * _rest["tuft"].y, 0)
	_girth = Vector3(_rest["armL"].x + 0.05, _mid.y - 0.42, lips.get_aabb().end.z + 0.03)
	racket = load("res://assets/models/racket.glb").instantiate()
	Looks.dress(racket, info)
	racket.scale = Vector3.ONE * RACKET
	_girth *= Vector3(SLIM, 1.0, SLIM)
	add_child(racket)

func bump(v: float) -> void:
	_sq.v += v

func flash(v := 1.0) -> void:
	_flash = v

## Little hop that lands as the opponent strikes, ready to push off either way.
func hop() -> void:
	if _hop < 0.0 and _air < 0.02:
		_hop = 0.0
		_sq.v -= 1.2

## The ball went past close and fast: lean away, hands up, eyes wide. `from` is the ball's world position.
func flinch(from: Vector3) -> void:
	if _flinch <= 0.0:
		_flinch = 0.45
		_flinch_d = Basis(Vector3.UP, -_yaw.x) * (global_position - from)
		_flinch_d.y = 0.0
		_flinch_d = _flinch_d.normalized()
		_sq.v += 1.6

static func _k(rate: float, dt: float) -> float:
	return 1.0 - exp(-rate * dt)

static func _ss(x: float, a: float, b: float) -> float:
	return smoothstep(a, b, x)

## The picture jumps (a replay starts or ends): take the next pose as it is.
func cut() -> void:
	_placed = false

## d: see still(). Everything below is in the fruit's own space: +z is where it faces, -x is its racket hand.
func drive(d: Dictionary, dt: float) -> void:
	# the match moves in 60 Hz steps and changes speed at once; a body takes a few hundredths to follow, then catches up
	dt = maxf(dt, 0.0005)
	var pace := (Vector3(d.pos) - _seen) / dt
	if not _placed or (pace.length() > 14.0 and _seen.distance_to(d.pos) > 0.8):      # first frame or a cut: arrive in place
		_placed = false
		pace = d.vel
		_pace = pace
		_vprev = pace
		_slip = Sp3.new()
		_yaw.x = d.yaw
	_seen = d.pos
	_slip.v += _pace - pace
	_pace = pace
	dt = minf(dt, 0.05)
	_t += dt
	position = _seen + _slip.to(Vector3.ZERO, 34.0, 1.0, dt)
	vel = pace + _slip.v
	_yaw.to(_yaw.x + wrapf(float(d.yaw) - _yaw.x, -PI, PI), 17.0, 0.9, dt)
	rotation.y = _yaw.x
	var inv := Basis(Vector3.UP, _yaw.x).inverse()
	var lv := inv * vel
	var acc := (inv * (vel - _vprev) / dt).limit_length(60.0)
	_vprev = vel
	var speed := lv.length()
	var st: int = d.st
	var over: bool = d.over
	var c: Vector3 = (inv * (Vector3(d.contact) - position)) / SCALE
	var hit_in: float = d.hit_in
	var mood: int = d.mood
	var emote: int = d.emote
	var et: float = d.emote_t
	var ch := clampf(float(d.charge), 0.0, 1.0)
	var stretch: float = d.reach if st in [Pl.SWING, Pl.RECOVER] else 0.0

	# --- swing pose first: it decides what hips, chest, feet and weight do
	var S := _swing(d, c, ch, hit_in, st, over, stretch, dt)
	_hold = minf(S.exact, _hold + dt * 30.0)             # a release heard late over the network joins the path, not jumps to it
	S.exact = _hold
	var E := _attitude(emote, et, mood, d)
	_mood = move_toward(_mood, E.w if st == Pl.IDLE else 0.0, dt * 6.0)
	if E.w > 0.0:
		_pose = E
	elif _mood > 0.0:
		E = _pose
	var ew := _mood
	var alert: float = 1.0 if mood == 0 and emote == 0 and d.live and not d.get("calm", false) else 0.0

	# --- off the ground: overhead jumps peak at contact, split-steps, celebrations
	var air := 0.0
	if over and st in [Pl.SWING, Pl.RECOVER] and hit_in < 90.0:
		var hgt := clampf(c.y - 1.80, 0.0, 1.5 if d.get("jump", false) else 0.8) * minf(_u_span / 8.0, 1.0)
		var u := hit_in / _u_span if hit_in > 0.0 else -hit_in / (21.0 if d.get("jump", false) else 12.0)
		if u < 1.0:
			air = hgt * (1.0 - _ss(u, 0.0, 1.0) if hit_in > 0.0 else 1.0 - u * u)
	if _hop >= 0.0:
		_hop += dt
		air = maxf(air, 0.105 * sin(PI * clampf(_hop / 0.20, 0.0, 1.0)))
		if _hop >= 0.20:
			_hop = -1.0
			_wide = 1.0
	air = maxf(air, float(E.air) * ew)
	if _air <= 0.03 and air > 0.03:
		_sq.v -= 1.5 + 5.0 * clampf(air, 0.0, 0.4)
	elif _air > 0.03 and air <= 0.03:
		_sq.v += 2.6
		_crouch.v += 5.0
		if step_cb.is_valid():
			step_cb.call(global_position, 0.8)
	_air = air
	_wide = maxf(0.0, _wide - dt * 2.6)
	_flinch = maxf(0.0, _flinch - dt)
	var fl := sin(PI * clampf(_flinch / 0.45, 0.0, 1.0))

	# --- running: quick feet, hips toward where we are going, chest still minding the ball
	var dirv := lv / speed if speed > 0.05 else Vector3.BACK
	var tc := lerpf(0.50, 0.30, clampf(speed / 7.5, 0.0, 1.0))
	var duty := lerpf(0.52, 0.36, clampf(speed / 7.0, 0.0, 1.0))
	var go := speed > (1.6 if _gait else 2.3)
	if go and not _gait and _run < 0.3:                      # set off on the foot that is already behind
		_phase = duty if (Vector3(_fw[0]) - Vector3(_fw[1])).dot(vel) < 0.0 else duty + 0.5
	_gait = go
	_run = move_toward(_run, float(_gait), dt * 9.0)
	var gw := _run
	var o_phase := _phase
	_phase = fposmod(_phase + dt / tc * _ss(speed, 0.6, 1.6) * (1.0 + 2.5 * _ss(_drag, 0.42, 0.80)), 1.0)      # quick steps while picking up speed
	if gw > 0.5 and int(_phase * 2.0) != int(o_phase * 2.0) and step_cb.is_valid() and air < 0.05:
		step_cb.call(global_position, clampf(speed / 7.5, 0.1, 1.0))
	var ang := atan2(lv.x, lv.z)
	if absf(ang) > 1.9:                                      # backpedal: hips square up the other way
		ang -= signf(ang) * PI
	var run_yaw := clampf(ang * 0.72, -1.05, 1.05) * gw
	var sw := sin(_phase * TAU)
	var hip_y := _hip.to(float(S.hip) + run_yaw * (1.0 - float(S.exact)) - sw * 0.16 * gw + float(E.yaw) * ew, 24.0, 0.72, dt)
	var chest_y := _chest.to(float(S.chest) + _hx.x * 0.25 * alert * (1.0 - float(S.exact)) + run_yaw * 0.28 * (1.0 - float(S.exact)) + sw * 0.20 * gw + float(E.yaw) * 0.4 * ew, 21.0, 0.62, dt)

	# --- weight
	var cr := lerpf(0.42 * alert + 0.10, 0.30, gw) + float(S.crouch) + _wide * 0.30 + fl * 0.35 + float(E.crouch) * ew
	_crouch.to(cr, 17.0, 0.62, dt)
	var lean_f := clampf(lv.z * 0.045 + acc.z * 0.0045, -0.42, 0.50) + float(S.lean) + float(E.pitch) * ew - fl * _flinch_d.z * -0.35
	var lean_s := clampf(-lv.x * 0.040 - acc.x * 0.0045, -0.45, 0.45) + float(S.tilt) - fl * _flinch_d.x * 0.45
	_lx.to(lean_f, 15.0, 0.60, dt)
	_lz.to(lean_s, 15.0, 0.60, dt)
	var sway := sw * 0.05 * gw + float(E.sway) * ew + sin(_t * 2.1) * 0.018 * (1.0 - gw)
	_root.to(Vector3(S.root) + Vector3(float(E.sway) * ew * 0.45 + sin(_t * 2.1) * 0.014 * (1.0 - gw), 0, 0), 22.0, 0.75, dt)

	# --- jelly: squash, wobble, leaves
	_sq.to(0.0, 19.0, 0.36, dt)
	_sq.x = clampf(_sq.x, -0.24, 0.26)
	_jx.to(clampf(-acc.z * 0.0045, -0.22, 0.22), 21.0, 0.24, dt)
	_jz.to(clampf(acc.x * 0.0045, -0.22, 0.22), 21.0, 0.24, dt)
	_tufx.v += _sq.v * dt * 3.0
	_tufx.to(clampf(-acc.z * 0.014, -0.8, 0.8), 14.0, 0.28, dt)
	_tufz.to(clampf(acc.x * 0.014, -0.8, 0.8), 14.0, 0.28, dt)

	# --- hands: free between swings, exact at contact
	var hand_t: Vector3 = S.hand
	var dir_t: Vector3 = S.dir
	var left_t: Vector3 = S.left
	if ew > 0.0:
		hand_t = hand_t.lerp(E.r, ew); dir_t = dir_t.lerp(E.rd, ew); left_t = left_t.lerp(E.l, ew)
	if fl > 0.0 and st == Pl.IDLE:
		hand_t = hand_t.lerp(Vector3(-0.16, 1.34, 0.40), fl); dir_t = dir_t.lerp(Vector3(0.4, 1, 0.1), fl); left_t = left_t.lerp(Vector3(0.18, 1.36, 0.40), fl)
	var ex: float = S.exact
	var w := 15.0 if st == Pl.IDLE else 30.0
	_hand.to(hand_t, w, 0.72, dt)
	_dir.to(dir_t.normalized(), w * 1.05, 0.66, dt)
	_lh.to(left_t, 15.0 if st == Pl.IDLE else 20.0, 0.68, dt)
	if ex > 0.0:
		_hand.pull(hand_t, ex, dt)
		_dir.pull(dir_t.normalized(), ex, dt)

	# --- hips, body, head
	var hop_y := absf(sin(_t * 8.4)) * 0.022 * alert * (1.0 - gw) * (1.0 if st == Pl.IDLE else 0.25)
	var bob := absf(sin(_phase * TAU + 0.6)) * (0.035 + 0.006 * speed) * gw - 0.03 * gw + hop_y
	var hy: float = _rest["hips"].y - 0.115 * _crouch.x + bob + air
	var lean_b := Basis.from_euler(Vector3(_lx.x, 0, _lz.x))
	var hipb := Basis.from_euler(Vector3(_lx.x * 0.45, 0, _lz.x * 0.55 + sway)) * Basis(Vector3.UP, hip_y)
	_g["root"] = Transform3D.IDENTITY
	_g["hips"] = Transform3D(hipb.scaled_local(Vector3(SLIM, 1.0, SLIM)), Vector3(_root.x.x + sway * 0.4, hy, _root.x.z - 0.03 * _crouch.x))
	var sq := _sq.x + sin(_t * 2.3) * 0.010
	var bb := Basis.from_euler(Vector3(_lx.x + 0.07 * _crouch.x, 0, _lz.x + sway * 0.4)) * Basis(Vector3.UP, lerpf(hip_y, chest_y, 0.72))
	var body_o: Vector3 = _g["hips"] * _off("body")
	_g["body"] = Transform3D(bb.scaled_local(Vector3((1.0 + sq * 0.55) * SLIM, 1.0 - sq, (1.0 + sq * 0.55) * SLIM)), body_o)
	var lk: Vector3 = inv * (Vector3(d.look) - (position + Vector3(0, 1.25 + air, 0)))
	var ly := clampf(wrapf(atan2(lk.x, lk.z) - chest_y, -PI, PI), -1.45, 1.45)          # over the shoulder if it has to be
	if absf(ly) > 1.0 and ly * _hx.x < 0.0 and absf(_hx.x) > 0.3:                        # right behind: keep looking over the same shoulder
		ly = 1.45 * signf(_hx.x)
	var lp := clampf(atan2(lk.y, Vector2(lk.x, lk.z).length()), -0.55, 1.0)
	if E.has("look") and ew > 0.4:
		ly = E.look.x; lp = E.look.y
	_hx.to(ly, 19.0, 0.72, dt)
	_hy.to(lp, 19.0, 0.72, dt)
	var tb := bb * Basis.from_euler(Vector3(-_hy.x * 0.34 - _lx.x * 0.45 + _jx.x, _hx.x * 0.46, float(E.tilt) * ew + _jz.x))
	_g["top"] = Transform3D(tb.scaled_local(Vector3((1.0 + sq * 0.4) * SLIM, 1.0 - sq * 0.9, (1.0 + sq * 0.4) * SLIM)), _g["body"] * _off("top"))
	_child("tuft", "top", Basis.from_euler(Vector3(_tufx.x * 0.6, 0, _tufz.x * 0.6)))
	_child("tuft2", "tuft", Basis.from_euler(Vector3(_tufx.x * 0.95, 0, _tufz.x * 0.95)))
	_face(d, dt, E, ew, st)

	_legs(d, dt, S, E, ew, gw, duty, tc, speed, dirv, hip_y, air, st, over)

	# --- arms: pose offsets ride along with the leaning, bobbing body
	var rest_o: Vector3 = _rest["body"]
	var carry := 1.0 - ex
	var hr := _hand.x.lerp(_clear(_hand.x), maxf(carry, _ss(-hit_in, 0.0, 4.0) if st == Pl.RECOVER else 0.0))
	var hl := body_o + lean_b * (_clear(_lh.x) - rest_o)
	hr = hr.lerp(body_o + lean_b * (hr - rest_o), carry)
	var sr: Vector3 = _g["body"] * _off("armR")
	var sl: Vector3 = _g["body"] * _off("armL")
	_limb("armR", "foreR", "handR", sr, hr, bb * _elbow((hr - sr) * bb, -1.0), Vector3.LEFT, Vector3.DOWN)
	_limb("armL", "foreL", "handL", sl, hl, bb * _elbow((hl - sl) * bb, 1.0), Vector3.RIGHT, Vector3.DOWN)
	# racket: Z along the head, Y the hitting face normal
	var z := _dir.x.normalized()
	var fn := Vector3(S.face)
	var y := fn - z * fn.dot(z)
	y = y.normalized() if y.length() > 0.05 else _roll
	if y.dot(_roll) < 0.0:                                   # a padel racket has two equal faces: use the nearer one
		y = -y
	_roll = _roll.lerp(y, _k(26.0, dt))
	y = (_roll - z * _roll.dot(z)).normalized()
	_roll = y
	var rb := Basis(y.cross(z), y, z)
	if _twirl > 0.0:                                         # the racket spin nobody can explain; hurried along when a swing starts
		_twirl += dt * (2.0 if st == Pl.IDLE else 9.0)
		_twirl = _twirl if _twirl < 1.0 else 0.0
		rb = rb * Basis(Vector3.BACK, TAU * _ss(_twirl, 0.0, 1.0))
	_g["handR"] = Transform3D(rb, _g["handR"].origin)
	racket.transform = Transform3D(rb.scaled(Vector3.ONE * RACKET), _g["handR"].origin * SCALE + rb * Vector3(-0.030, -0.030, 0.0) * SCALE)
	var gt := Transform3D(Basis(Vector3.UP, _yaw.x), position)
	racket_pos = gt * (racket.position + z * GRIP * SCALE)
	racket_dir = gt.basis * z
	left_pos = gt * (Vector3(_g["handL"].origin) * SCALE)

	_apply()
	_flash = maxf(0.0, _flash - dt * 5.0)
	skin_mat.set_shader_parameter("flash", _flash * 0.6)

# ------------------------------------------------------------------ feet

## A foot on the ground stays where it is in the world; a foot in the air travels from where it left to where it will land.
## Slow: it steps when the body has moved on. Fast: the run cycle says when.
func _legs(d: Dictionary, dt: float, S: Dictionary, E: Dictionary, ew: float, gw: float, duty: float, tc: float, speed: float, dirv: Vector3, hip_y: float, air: float, st: int, over: bool) -> void:
	var gt := Transform3D(Basis(Vector3.UP, _yaw.x), position)
	var gi := gt.affine_inverse()
	var hb := Basis(Vector3.UP, hip_y * 0.6)
	var busy := st == Pl.SWING or st == Pl.RECOVER
	var stride := minf(speed * tc * duty, 0.86)
	_drag = 0.0
	for i in 2:
		var sd := 1.0 if i == 0 else -1.0
		var n := "L" if i == 0 else "R"
		# where this foot would like to stand
		var home := hb * Vector3(sd * (0.145 + 0.075 * clampf(_crouch.x, 0.0, 1.2) + 0.07 * _wide), 0, 0.03 * sd) + Vector3(_root.x.x, 0, _root.x.z) * 0.6
		home += Vector3(S.fl if i == 0 else S.fr)
		if ew > 0.0:
			var e: Vector3 = E.fl if i == 0 else E.fr
			home += Vector3(e.x, 0, e.z) * ew
		var want := gt * (home * SCALE) + vel * 0.09
		want.y = 0.0
		if not _placed:
			_fw[i] = want
			_fs[i] = want
		var up: bool = _fp[i] < 1.0
		var ph := fposmod(_phase + 0.5 * i, 1.0)
		var s := (ph - duty) / (1.0 - duty)          # running: above zero while this foot is in the air
		if _gait:
			var land := gt * (hb * Vector3(sd * 0.106, 0, 0) + dirv * stride * 0.55) + vel * (1.0 - fmod(_fp[i], 1.0)) * (1.0 - duty) * tc
			if _fp[i] >= 1.0 and ((s > 0.0 and s < 0.5) or position.distance_to(_fw[i]) > 1.0):
				_fs[i] = _fw[i]
				_ft[i] = land
				_fp[i] = 0.0
				_fl[i] = 0.07 + 0.030 * speed
			if _fp[i] < 1.0:
				_ft[i] = Vector3(_ft[i]).lerp(land, _k(16.0, dt))
				_fp[i] = move_toward(_fp[i], s if s >= _fp[i] else 1.0, dt / 0.11)
				_fw[i] = Vector3(_fs[i]).lerp(_ft[i], _ss(_fp[i], 0.0, 1.0))
			else:
				_drag = maxf(_drag, position.distance_to(_fw[i]) if (position - Vector3(_fw[i])).dot(vel) > 0.0 else 0.0)
		elif _fp[i] >= 1.0:
			var err: float = (want - Vector3(_fw[i])).length()
			var other: float = _fp[1 - i]
			var limit := 0.075 if busy else 0.13
			if air < 0.03 and err > limit and ((other >= 1.0 and (_last_foot != i or err > limit * 1.8)) or err > 0.42):
				_fs[i] = _fw[i]
				_ft[i] = want
				_fp[i] = 0.0
				_fl[i] = clampf(0.035 + err * 0.22, 0.04, 0.13)
				_last_foot = i
		if _fp[i] < 1.0 and not _gait:
			_fp[i] = minf(1.0, _fp[i] + dt / (0.105 if busy or speed > 1.0 else 0.15))
			_ft[i] = Vector3(_ft[i]).lerp(want, _k(16.0, dt))
			_fw[i] = Vector3(_fs[i]).lerp(_ft[i], _ss(_fp[i], 0.0, 1.0))
			if _fp[i] >= 1.0:
				_crouch.v += 0.5
				if step_cb.is_valid() and gw < 0.5:
					step_cb.call(_fw[i], 0.15)
		var lift: float = sin(PI * _fp[i]) * _fl[i]
		var fp: Vector3 = (gi * Vector3(_fw[i])) / SCALE
		fp.y = 0.0
		if up:                                     # short legs: the foot waits for the body before it touches down
			fp = fp.limit_length(lerpf(1.0, 0.50, _ss(_fp[i], 0.0, 0.7)))
			if _fp[i] >= 1.0:
				_fw[i] = gt * (fp * SCALE)
		var pitch: float = sin(PI * _fp[i]) * 0.35 + float(S.heel_l if i == 0 else S.heel_r)
		if gw > 0.0:                               # roll over the toes, kick up behind, reach
			var gp: float = _ss(ph / duty, 0.55, 1.0) * 0.75 if _fp[i] >= 1.0 else lerpf(1.15, -0.30, _ss(_fp[i], 0.1, 0.95))
			pitch = lerpf(pitch, gp * (-0.35 if absf(atan2(dirv.x, dirv.z)) > 1.9 else 1.0), gw)
		if ew > 0.0:
			lift += float((E.fl if i == 0 else E.fr).y) * ew
		if air > 0.0:                              # tuck: trailing leg kicks back, scissors on the way down
			var a := clampf(air * 4.0, 0.0, 1.0)
			var body := hb * Vector3(sd * 0.13, 0, 0.0)
			if over:
				var late := _ss(-float(d.hit_in), -3.0, 5.0)
				body.z += lerpf(-0.24, 0.14, late) if i == 1 else lerpf(0.12, -0.14, late)
				lift += air * 0.9 + (0.10 if i == 1 else 0.02) * a * (1.0 - late)
				pitch = lerpf(pitch, 1.0 - 0.6 * late, a)
			else:
				lift += air
				pitch = lerpf(pitch, 0.45, a)
			if air > 0.03:
				fp = fp.lerp(body + Vector3(_root.x.x, 0, _root.x.z), _k(40.0 * a, dt))
				_fw[i] = gt * (fp * SCALE)
				_fw[i].y = 0.0
		_pit[i] = lerpf(_pit[i], pitch, _k(30.0, dt))
		var ank := fp + Vector3(0, float(_rest["footL"].y) + lift + 0.05 * sin(clampf(_pit[i], 0.0, 1.4)), 0)
		var hip: Vector3 = _g["hips"] * _off("thigh" + n)
		_limb("thigh" + n, "shin" + n, "foot" + n, hip, ank, hb * Vector3(sd * 0.22, 0.1, 1.0), Vector3.DOWN, Vector3.BACK)
		_g["foot" + n] = Transform3D(Basis(Vector3.UP, hip_y * 0.75 + sd * 0.20) * Basis(Vector3.RIGHT, _pit[i]), _g["foot" + n].origin)
	_placed = true

## Hands go around the torso, never through it.
func _clear(p: Vector3) -> Vector3:
	var q := (p - _mid) / _girth
	var l := q.length()
	return p if l >= 1.0 or l < 0.01 else _mid + q / l * _girth

## Which way the elbow points for an arm along u: down with the arm in front, carried around by the shortest turn.
## The only direction where that is undefined is back through the chest, where no arm goes.
func _elbow(u: Vector3, sd: float) -> Vector3:
	return Quaternion(Vector3(0.55 * sd, -0.15, 0.82).normalized(), u.normalized()) * Vector3(0.45 * sd, -0.86, -0.46)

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

## Full-body target for the current stroke. Order of events after letting go: front foot and hips at once,
## then chest, then the hand drops into the slot, and the racket head whips through last.
func _swing(d: Dictionary, c: Vector3, ch: float, hit_in: float, st: int, over: bool, stretch: float, dt: float) -> Dictionary:
	var sd: float = d.side
	var btn: int = d.btn
	var o := {"hand": Vector3(-0.22, 0.68, 0.38), "dir": Vector3(0.50, 0.24, 0.80), "left": Vector3(0.10, 0.73, 0.48), "face": Vector3(-0.2, -0.4, 1.0),
		"hip": 0.0, "chest": 0.0, "exact": 0.0, "lean": 0.0, "tilt": 0.0, "crouch": 0.0, "root": Vector3.ZERO,
		"fl": Vector3.ZERO, "fr": Vector3.ZERO, "heel_l": 0.0, "heel_r": 0.0}
	if st == Pl.IDLE:
		var spd := vel.length()
		if spd > 2.6 and d.mood == 0:                      # arms pump against the legs
			var s := sin(_phase * TAU) * clampf(spd / 6.0, 0.4, 1.0)
			o.hand = Vector3(-0.43, 0.70 - 0.10 * s + 0.10 * s * s, 0.12 - 0.26 * s); o.dir = Vector3(-0.60, 0.38, 0.62)
			o.left = Vector3(0.43 - 0.08 * s, 0.68 + 0.14 * s + 0.12 * s * s, 0.10 + 0.30 * s)
		elif d.serve:
			o.left = Vector3(-0.06, 0.88, 0.50); o.hand = Vector3(-0.42, 0.82, -0.10); o.dir = Vector3(-0.35, 0.10, -0.85)
			o.chest = -0.25; o.hip = -0.2; o.fl = Vector3(0, 0, 0.12); o.fr = Vector3(0, 0, -0.10)
		else:                                              # racket head floats from side to side
			o.hand += Vector3(sin(_t * 2.1) * 0.02, sin(_t * 8.4) * 0.010, 0)
			var up := (1.0 - _ss(spd, 0.4, 1.4)) if d.live and d.mood == 0 and d.emote == 0 and not d.get("calm", false) else 0.0
			if d.get("calm", false):                       # at ease: the weight wanders slowly, both feet stay down
				var s := sin(_t * 0.9)
				o.root = Vector3(s * 0.05, 0, 0); o.tilt = -s * 0.04; o.hip = s * 0.10; o.chest = -s * 0.06
				o.hand += Vector3(s * 0.03, sin(_t * 1.7) * 0.02, 0); o.left += Vector3(s * 0.03, sin(_t * 1.7 + 0.6) * 0.02, 0)
			if up > 0.0:                                   # on the toes: weight goes foot to foot, light heel up
				var s := sin(_t * 4.1) * up
				o.root = Vector3(s * 0.085, 0, 0); o.tilt = -s * 0.080; o.hip = s * 0.18; o.chest = -s * 0.12
				o.heel_r = maxf(0.0, s) * 0.55; o.heel_l = maxf(0.0, -s) * 0.55
				o.hand += Vector3(s * 0.045, absf(s) * 0.030, 0); o.left += Vector3(s * 0.045, absf(s) * 0.030, 0)
				if _twirl == 0.0 and _hop < 0.0 and randf() < dt * 0.18:
					_twirl = 0.01
		return o

	var tap := 1.0 if ch <= 0.0 else 0.0                       # reflex block: no backswing, just get there
	var big := lerpf(0.42 + 0.58 * ch, 0.16, tap)
	var rside := sd > 0.0                                      # forehand
	var back: Vector3; var bdir: Vector3; var fol: Vector3; var fdir: Vector3; var bl: Vector3
	if over:
		back = Vector3(-0.38, 1.36, -0.16); bdir = Vector3(0.05, 0.55, -0.80)
		fol = Vector3(0.26, 0.66, 0.40); fdir = Vector3(0.55, -0.65, 0.35)
		if btn & Inp.SLICE:
			fol = Vector3(0.16, 1.00, 0.52); fdir = Vector3(0.65, 0.05, 0.7)
		bl = Vector3(0.26, 1.62, 0.30)
		var tap_to: float = d.get("tap", 0.0)
		if tap_to != 0.0:                                      # a flick of the wrist to that side, no hammer
			fol = Vector3(0.34 * tap_to, 1.34, 0.46); fdir = Vector3(0.95 * tap_to, 0.12, 0.30)
		elif not rside:                                        # a jump on the backhand: from over the other shoulder, across and down
			back = Vector3(0.30, 1.34, -0.06); bdir = Vector3(0.45, 0.50, -0.70)
			fol = Vector3(-0.50, 0.80, 0.38); fdir = Vector3(-0.70, -0.45, 0.35)
			bl = Vector3(0.40, 1.15, 0.10)
	elif rside:
		back = Vector3(-0.30 - 0.34 * big, 1.04, 0.30 - 0.60 * big); bdir = Vector3(-0.35, 0.80, -0.60 * big)
		fol = Vector3(0.28, 1.26, 0.34); fdir = Vector3(0.45, 0.65, -0.45)
		bl = Vector3(0.18, 0.86, 0.46)
	else:
		back = Vector3(0.26 + 0.14 * big, 1.0, 0.20 - 0.30 * big); bdir = Vector3(0.55, 0.70, -0.55 * big)
		fol = Vector3(-0.62, 1.22, 0.18); fdir = Vector3(-0.60, 0.65, -0.35)
		bl = back + Vector3(0.10, 0.05, 0.03)
	if not over:
		if btn & Inp.LOB:
			back.y -= 0.36 * big; bdir.y = -0.35; fol = Vector3(-0.08 * sd, 1.66, 0.28); fdir = Vector3(0.1, 0.85, -0.5)
		elif btn & Inp.TOP:
			back.y -= 0.26 * big; fol.y += 0.16
		elif btn & Inp.SLICE:
			back.y += 0.32 * big; fol.y -= 0.46; fdir.y *= 0.1
	bdir = bdir.normalized(); fdir = fdir.normalized()
	# coil
	var hip0 := (-0.62 if rside else 0.58) * big
	var chest0 := (-1.15 if rside else 1.10) * big
	var fA := Vector3(0.02 * sd, 0, 0.17) * big                 # front foot
	var fB := Vector3(-0.03 * sd, 0, -0.17) * big               # back foot
	var foot0 := [fA, fB] if rside or over else [fB, fA]
	var root0 := Vector3(-0.03 * sd, 0, -0.09) * big
	if over:
		hip0 = -0.55 * sd; chest0 = -1.0 * sd; root0 = Vector3(0, 0, -0.06)
	if st == Pl.CHARGE:
		var trem := sin(_t * 46.0) * 0.008 * ch * ch
		o.hand = back + Vector3(trem, 0, trem); o.dir = bdir; o.left = bl; o.face = Vector3(sd * -0.6, -0.2, 0.7)
		o.hip = hip0; o.chest = chest0; o.crouch = 0.22 + 0.42 * ch; o.root = root0; o.lean = 0.04 - (0.10 if over else 0.0)
		o.fl = foot0[0]; o.fr = foot0[1]
		o.heel_l = 0.0 if foot0[1] == fB else 0.25; o.heel_r = 0.0
		return o

	if hit_in > 90.0:                                          # a whiff still swings at where the ball might have been
		c = Vector3(-0.62 * sd, 1.0, 0.45) if not over else Vector3(-0.25, 1.95, 0.35)
		hit_in = 9.0 - float(d.t) if st == Pl.SWING else -float(d.t) - 3.0
	var shoulder := Vector3(-0.28, 1.02 if not over else 1.25, 0.0)
	var cdir := c - shoulder
	cdir = Vector3(cdir.x * 0.35, 1.0, 0.20) if over else Vector3(cdir.x, cdir.y * 0.45 - 0.02, cdir.z * 0.7)
	cdir = cdir.normalized()
	var hand_c := c - cdir * GRIP
	# the body goes with a ball that is out of arm's reach
	var need := hand_c - shoulder
	var over_reach := maxf(0.0, need.length() - ARM)
	var go := Vector3(need.x, 0, need.z).normalized() * minf(over_reach, 0.45)
	var low := clampf(0.95 - c.y, -0.1, 0.6) if not over else 0.0
	var lunge := Vector3(c.x, 0, c.z).normalized() * stretch
	var face := Vector3(0, 0.0 if not over else 0.30, 1.0)

	if hit_in >= 0.0:
		if st == Pl.SWING:
			_u_span = maxf(float(d.t) + hit_in, 2.0)
		var u := clampf(1.0 - hit_in / _u_span, 0.0, 1.0)
		var uh := _ss(u, -0.25, 0.80)
		var uc := _ss(u, 0.0, 1.02)
		var whip := _ss(_u_span, 2.0, 8.0)                      # a rushed swing has no time to lag
		var ua := pow(u, 1.0 + 0.45 * whip)                     # hand: moving from the first frame, fastest at contact
		var ur := pow(u, 1.0 + 1.7 * whip)                      # racket head lags, then whips
		var slot := back + (Vector3(-0.05 * sd, -0.20 * big, -0.10 * big) if not over else Vector3(0.06, -0.14, -0.14))
		var pre := hand_c - (Vector3(0.16 * sd, 0.10 if btn & Inp.TOP else (-0.10 if btn & Inp.SLICE else 0.02), 0.26) if not over else Vector3(0.0, 0.10, 0.24)) * (0.4 + 0.6 * big)
		var a := back.lerp(slot, ua); var b := slot.lerp(pre, ua); var e := pre.lerp(hand_c, ua)
		o.hand = a.lerp(b, ua).lerp(b.lerp(e, ua), ua)
		var lag := (cdir + Vector3(-0.75 * sd, 0.0, -0.75)).normalized() if not over else Vector3(0.02, -0.80, -0.55).normalized()
		o.dir = bdir.slerp(lag, _ss(u, 0.0, 0.62) * whip).slerp(cdir, ur)
		o.left = bl.lerp(Vector3(0.38, 1.02, 0.02) if not over else Vector3(0.22, 1.0, 0.22), _ss(u, 0.15, 0.95))
		o.face = face
		o.hip = lerpf(hip0, 0.30 * sd, uh)
		o.chest = lerpf(chest0, 0.10 * sd, uc)
		o.exact = _ss(u, 0.0, 0.55)
		o.lean = lerpf(-0.10 if over else 0.04, 0.10 + 0.22 * low, uh) + lunge.z * 0.30
		if over:
			o.lean = lerpf(-0.30, 0.12, _ss(u, 0.35, 1.0))
		o.tilt = -lunge.x * 0.42 - need.x * 0.10
		o.crouch = lerpf(0.25 + 0.40 * ch, 0.30 + low * 1.1, uh) + stretch * 0.55
		o.root = root0.lerp(Vector3(0, 0, 0.12 * big) + go + lunge * 0.12, _ss(u, 0.0, 0.9))
		var plant := _ss(u, 0.0, 0.45)
		var f1 := Vector3(0.02 * sd, 0, 0.17).lerp(Vector3(0, 0, 0.27) + go * 0.8 + lunge * 0.38, plant)
		var f2 := Vector3(-0.03 * sd, 0, -0.17) * (0.5 + 0.5 * big)
		o.fl = f1 if rside else f2
		o.fr = f2 if rside else f1
		o.heel_r = 0.65 * uh if rside else 0.0
		o.heel_l = 0.0 if rside else 0.65 * uh
		return o
	var a2 := clampf(-hit_in / (9.0 + 5.0 * ch), 0.0, 1.0)
	var e2 := 1.0 - pow(1.0 - a2, 2.2)
	var short := lerpf(1.0, 0.35, tap)                          # a block stops short, a full swing wraps around
	fol = hand_c.lerp(fol, short); fdir = cdir.slerp(fdir, short)
	var mid := (hand_c + fol) * 0.5 + Vector3(0, 0.02, 0.24 * short)
	o.hand = hand_c.lerp(mid, e2).lerp(mid.lerp(fol, e2), e2)
	o.dir = cdir.slerp(fdir, e2)
	o.left = Vector3(0.42, 0.98, -0.08) if not (btn & Inp.TOP and rside) else Vector3(0.34, 1.18, 0.20)
	o.face = face.lerp(Vector3(sd * 0.8, 0, 0.3), e2)
	o.hip = lerpf(0.30, 0.62 * short, e2) * sd
	o.chest = lerpf(0.10, 0.95 * short, e2) * sd
	o.exact = clampf(1.0 - a2 * 1.1, 0.0, 1.0)
	o.lean = ((0.42 if over else 0.12) + lunge.z * 0.30) * (1.0 - a2 * 0.7)
	o.tilt = -lunge.x * 0.42 * (1.0 - a2 * 0.6)
	o.crouch = (0.30 + low * 0.8 + stretch * 0.6) * (1.0 - a2 * 0.6) + (0.35 * a2 if over else 0.0)
	o.root = (Vector3(0, 0, 0.12 * big) + go + lunge * 0.12) * (1.0 - a2 * 0.5)
	var f3 := Vector3(0, 0, 0.27) + go * 0.8 + lunge * 0.38
	var f4 := Vector3(-0.03 * sd, 0, -0.13)
	if over:                                                   # lands on the legs it scissored
		f3 = Vector3(0.02, 0, -0.10); f4 = Vector3(-0.02, 0, 0.16)
	o.fl = f3 if rside else f4
	o.fr = f4 if rside else f3
	o.heel_r = 0.9 if rside and not over else 0.0
	o.heel_l = 0.9 if not rside and not over else 0.0
	return o

# ------------------------------------------------------------------ attitude

## Emotes the player triggers, plus how each fruit takes winning and losing. d.style picks the variant.
func _attitude(id: int, tleft: float, mood: int, d: Dictionary) -> Dictionary:
	var e := {"w": 0.0, "r": Vector3(-0.2, 1, 0.4), "rd": Vector3.UP, "l": Vector3(0.2, 1, 0.4), "sway": 0.0, "yaw": 0.0, "pitch": 0.0, "tilt": 0.0, "crouch": 0.0, "air": 0.0,
		"fl": Vector3.ZERO, "fr": Vector3.ZERO, "face": "smile", "open": 0.25}
	var s := sin(_t * 10.0)
	if id == 0:
		if mood == 0:
			return e
		e.w = 1.0
		var v: int = posmod(d.style, 4)
		if mood > 0:
			match v:
				0:      # jumping, both arms up
					var p := absf(sin(_t * 7.0))
					e.air = p * 0.24; e.r = Vector3(-0.34, 1.50 + 0.14 * p, 0.14); e.rd = Vector3(-0.2, 1, 0.1); e.l = Vector3(0.36, 1.42 + 0.18 * p, 0.18)
					e.crouch = 0.6 * (1.0 - p); e.face = "shout"; e.look = Vector2(0, 0.35)
				1:      # low fist pumps, roaring
					var p := pow(absf(sin(_t * 6.0)), 0.6)
					e.l = Vector3(0.24, 0.78 + 0.34 * p, 0.42); e.r = Vector3(-0.44, 0.84, 0.04); e.rd = Vector3(-0.35, -0.5, 0.45)
					e.crouch = 0.75 - 0.25 * p; e.pitch = 0.22 - 0.25 * p; e.fl = Vector3(0.08, 0, 0.08); e.fr = Vector3(-0.08, 0, -0.06); e.face = "shout"; e.look = Vector2(0, 0.1)
				2:      # racket guitar solo
					var p := sin(_t * 17.0)
					e.r = Vector3(-0.18, 0.66 + 0.06 * p, 0.42); e.rd = Vector3(0.90, 0.26, 0.20); e.l = Vector3(0.42, 0.88 + 0.03 * sin(_t * 9.0), 0.36)
					e.sway = 0.10 * sin(_t * 5.0); e.pitch = -0.22 + 0.10 * sin(_t * 5.0); e.tilt = 0.18 * sin(_t * 5.0); e.fr = Vector3(-0.10, 0, 0.06); e.look = Vector2(0.25, 0.45); e.crouch = 0.35; e.open = -0.4
				3:      # arms wide to the stands, soaking it up
					var p := sin(_t * 3.4)
					e.l = Vector3(0.62, 1.10 + 0.14 * p, 0.12); e.r = Vector3(-0.62, 1.10 + 0.14 * p, 0.12); e.rd = Vector3(-0.8, 0.5, 0.1)
					e.yaw = 0.35 * sin(_t * 1.6); e.pitch = -0.20; e.sway = 0.08 * p; e.look = Vector2(0, 0.5); e.open = -0.35
		else:
			e.face = "frown"; e.open = -0.25
			match v:
				0:      # deflated
					e.r = Vector3(-0.36, 0.58, 0.10); e.rd = Vector3(-0.1, -0.9, 0.4); e.l = Vector3(0.38, 0.56, 0.06)
					e.pitch = 0.24; e.crouch = 0.15; e.look = Vector2(sin(_t * 1.7) * 0.4, -0.5); e.tilt = 0.06 * sin(_t * 1.7)
				1:      # hands on head, cannot believe it
					e.l = Vector3(0.20, 1.52, 0.10); e.r = Vector3(-0.22, 1.50, 0.08); e.rd = Vector3(-0.5, 0.8, -0.3)
					e.pitch = -0.16; e.tilt = 0.10 * sin(_t * 2.2); e.look = Vector2(0.2 * sin(_t * 2.2), 0.6); e.open = 0.5; e.crouch = 0.2
				2:      # blames the strings
					var p := absf(sin(_t * 6.0))
					e.r = Vector3(-0.10, 0.86, 0.46); e.rd = Vector3(0.12, 1.0, 0.10); e.l = Vector3(0.08, 1.14 + 0.05 * p, 0.58)
					e.look = Vector2(-0.05, -0.18); e.tilt = -0.14; e.open = 0.2
				3:      # hands on hips, foot tapping
					e.l = Vector3(0.36, 0.72, 0.04); e.r = Vector3(-0.36, 0.72, 0.04); e.rd = Vector3(-0.5, -0.8, -0.2)
					e.fr = Vector3(-0.05, maxf(0.0, sin(_t * 13.0)) * 0.05, 0.12); e.look = Vector2(0.5 * sin(_t * 1.3), 0.05); e.tilt = 0.08; e.open = -0.1
		return e
	var u := 130.0 - tleft
	e.w = smoothstep(0.0, 10.0, u) * smoothstep(0.0, 12.0, tleft)
	match id:
		1:      # Vamos: knee up, fist pump
			var p := absf(sin(_t * 8.0))
			e.l = Vector3(0.26, 0.92 + 0.30 * p, 0.42); e.r = Vector3(-0.44, 0.85, 0.05); e.rd = Vector3(-0.3, -0.6, 0.4)
			e.pitch = 0.20 - 0.26 * p; e.face = "shout"; e.fl = Vector3(0, 0.16 * p, 0.10); e.look = Vector2(0, 0.25); e.crouch = 0.4 * (1.0 - p)
		2:      # Come get it: beckon with the free hand
			e.l = Vector3(0.20, 1.02 + 0.10 * maxf(0, s), 0.52 - 0.14 * maxf(0, s)); e.r = Vector3(-0.42, 1.12, -0.12); e.rd = Vector3(-0.3, 0.6, -0.8)
			e.tilt = 0.18; e.sway = 0.07; e.look = Vector2(0, 0.1); e.pitch = -0.10; e.fr = Vector3(-0.06, 0, -0.10); e.open = -0.3
		3:      # Slow clap: hand against racket face
			var p := pow(maxf(0.0, sin(_t * 5.0)), 6.0)
			e.l = Vector3(0.26 - 0.19 * p, 1.05, 0.46); e.r = Vector3(-0.20, 0.86, 0.44); e.rd = Vector3(0.35, 0.9, 0.1)
			e.tilt = -0.14; e.face = "frown"; e.look = Vector2(0.1, 0); e.open = -0.3
		4:      # Point and laugh
			e.l = Vector3(0.30, 0.98, 0.66); e.r = Vector3(-0.20, 0.72, 0.34); e.rd = Vector3(0.8, 0.2, 0.3)
			e.pitch = -0.18 + 0.09 * sin(_t * 19.0); e.face = "shout"; e.look = Vector2(0, 0.22); e.crouch = 0.15 + 0.1 * sin(_t * 19.0); e.open = -0.45
		5:      # Hips don't lie
			e.sway = sin(_t * 8.0) * 0.28; e.yaw = cos(_t * 8.0) * 0.36
			e.l = Vector3(0.40, 1.25 + 0.16 * s, 0.10); e.r = Vector3(-0.40, 1.25 - 0.16 * s, 0.10); e.rd = Vector3(-0.3, 1, 0.1)
			e.fl = Vector3(0.03, maxf(0, s) * 0.05, 0); e.fr = Vector3(-0.03, maxf(0, -s) * 0.05, 0); e.tilt = -0.12 * s; e.crouch = 0.3; e.look = Vector2(0, 0.1); e.open = -0.3
		6:      # Boring: yawn, lean on the racket
			e.r = Vector3(-0.42, 0.52, 0.22); e.rd = Vector3(-0.15, -1, 0.05); e.l = Vector3(0.05, 1.12, 0.42)
			e.tilt = 0.26; e.sway = -0.13; e.look = Vector2(-0.3, 0.5); e.face = "shout"; e.open = -0.6; e.fl = Vector3(-0.10, 0, 0.10)
		7:      # Kiss goodbye: blow it, then bow
			var k := smoothstep(30.0, 48.0, u)
			var b := smoothstep(66.0, 84.0, u) * smoothstep(12.0, 30.0, tleft)
			e.l = Vector3(0.05, 1.08, 0.40).lerp(Vector3(0.42, 1.20, 0.55), k); e.r = Vector3(-0.42, 0.90, -0.05).lerp(Vector3(-0.52, 1.0, -0.22), b)
			e.rd = Vector3(-0.4, 0.4, -0.6); e.pitch = 0.80 * b; e.fr = Vector3(0, 0, -0.22) * b; e.crouch = 0.3 * b
	return e

## Mouth drawings: curve (+ smile), how far a face with cheeks opens it, width.
const MOUTH := {
	"rest": Vector3(0.69, 0.0, 0.44), "live": Vector3(0.39, 0.0, 0.40), "charge": Vector3(0.25, 0.0, 0.36), "run": Vector3(0.29, 0.0, 0.24),
	"hit": Vector3(0.24, 0.45, 0.38), "smile": Vector3(0.30, 0.65, 0.44), "shout": Vector3(0.24, 0.80, 0.44), "frown": Vector3(-0.80, 0.0, 0.36), "gasp": Vector3(0.0, 0.40, 0.20)}

func _face(d: Dictionary, dt: float, E: Dictionary, ew: float, st: int) -> void:
	_blink -= dt
	if _blink < -0.14:
		_blink = 1.6 + fposmod(_t * 7.31, 3.2)
	var m := "rest"
	var top := (float(info.lids) - 0.26) * 0.7           # how sleepy this fruit looks at rest
	if ew > 0.3:
		m = E.face
		top = maxf(0.0, -float(E.open)) * 0.6
	elif _flinch > 0.0:
		m = "gasp"; top = 0.0
	elif st == Pl.CHARGE:
		m = "charge"; top = 0.12
	elif st == Pl.SWING or (st == Pl.RECOVER and float(d.t) < 7.0):
		m = "hit"; top = 0.06
	elif vel.length() > 4.5:
		m = "run"; top = 0.0
	elif d.live:
		m = "live"; top *= 0.6
	if _face_opt != Opt.face:
		_face_opt = Opt.face
		Looks.face(self, _face_opt)
		mouth_mat.set_shader_parameter("cheeks", float(_face_opt == 1))
	var shape: Vector3 = MOUTH[m]
	if Opt.face != 1:               # shut, a grin needs the deeper curve
		shape = Vector3(shape.x * (2.1 if shape.y > 0.0 else 1.0), 0.0, shape.z)
	_mouth = _mouth.lerp(shape, _k(20.0, dt))
	_lid = lerpf(_lid, top, _k(18.0, dt))
	mouth_mat.set_shader_parameter("curve", _mouth.x)
	mouth_mat.set_shader_parameter("open", _mouth.y)
	mouth_mat.set_shader_parameter("wide", _mouth.z)
	eye_mat.set_shader_parameter("look", Vector2(clampf(_hx.x * 1.2, -1, 1), clampf(_hy.x * 1.1, -0.9, 0.9)))
	eye_mat.set_shader_parameter("top", _lid)
	eye_mat.set_shader_parameter("blink", sin(clampf(-_blink / 0.14, 0, 1) * PI) if _blink < 0.0 and _flinch <= 0.0 else 0.0)

## A neutral pose dictionary for menus and tests.
static func still(pos := Vector3.ZERO, yaw := 0.0) -> Dictionary:
	return {"pos": pos, "vel": Vector3.ZERO, "yaw": yaw, "st": Pl.IDLE, "t": 0.0, "charge": 0.0, "hit_in": 99.0, "over": false, "side": 1, "contact": Vector3.ZERO,
		"btn": Inp.FLAT, "look": pos + Vector3(0, 1.3, 0) + Basis(Vector3.UP, yaw) * Vector3(0, 0, 5), "emote": 0, "emote_t": 0.0, "mood": 0, "serve": false,
		"reach": 0.0, "style": 0, "live": false}
