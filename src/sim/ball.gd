class_name Ball extends RefCounted
## Ball flight and collision. Spin `s` is surface velocity (omega * radius), so it is in m/s.

enum { NONE, FLOOR, GLASS, MESH, NET, CORD, EXIT }

var p := Vector3(0, 1, 0)
var v := Vector3.ZERO
var s := Vector3.ZERO
var kick := 0.0
var tired := false           # it has met a glass since the floor or a racket: the next one takes far more
var n := Vector3.UP          # normal of the last collision
var wild := false            # the ball in play: a side fence does something nobody can foresee, look-aheads get the average

func copy_from(b: Ball) -> void:
	p = b.p; v = b.v; s = b.s; kick = b.kick; tired = b.tired

static func wall_h(z: float) -> float:
	return T.WALL_HIGH if absf(z) > 8.0 else T.WALL_LOW

static func glass_h(z: float) -> float:
	var a := absf(z)
	return 3.0 if a > 8.0 else (2.0 if a > 6.0 else 0.0)

static func net_h(x: float) -> float:
	return lerpf(T.NET_MID, T.NET_POST, minf(1.0, absf(x) / T.half_w))

static func inside(q: Vector3) -> bool:
	return absf(q.x) < T.half_w and absf(q.z) < T.HALF_L

func _surf(normal: Vector3, e: float, mu: float) -> void:
	n = normal
	var vn := v.dot(normal)
	var vt := v - normal * vn
	var slip := vt - s.cross(normal)
	var sl := slip.length()
	var k := 0.4
	if sl > 0.001:
		k = minf(0.4, mu * (1.0 + e) * absf(vn) / sl)
	var dv := slip * -k
	v = vt + dv - normal * (vn * e)
	s -= normal.cross(dv) * 1.5

## What the glass leaves of a ball that hits it with this speed. The side glass and the back glass are the same.
static func _soak(into: float) -> float:
	return 1.0 - T.GLASS_SOAK[2] * smoothstep(T.GLASS_SOAK[0], T.GLASS_SOAK[1], absf(into))

## Every glass costs pace, the second one in the same flight a lot more. That extra goes by how fast the ball is, not by how straight it meets
## the second wall: side then back and back then side cost the same.
func _glass(into: float) -> void:
	var pace := v.length()
	v *= _soak(into)
	if tired:
		var left := 1.0 - T.GLASS_TWICE[2] * smoothstep(T.GLASS_TWICE[0], T.GLASS_TWICE[1], pace)
		v *= left
		s *= left
	tired = true

static func _h(a: int, b: int) -> float:       # 0..1, the same on every computer
	var x := (a * 73856093) ^ (b * 19349663) ^ 0x5bd1e995
	x = (x ^ (x >> 13)) * 0x5bd1e995 & 0xFFFFFFFF
	return float((x ^ (x >> 15)) & 0xFFFF) / 65536.0

## The side fence is wire, not glass (the strip above the back glass bounces true, or no smash could be trusted). The harder and straighter the ball goes in, the less it knows where it comes out. Now and then it just drops. It always takes most of the pace. Look-aheads get the same without the luck.
func _fence(into: Vector3) -> void:
	var a := roundi(p.y * 1000.0) * 4099 + roundi(p.z * 1000.0) + roundi(p.x * 1000.0) * 31
	var b := roundi(into.x * 100.0) * 7919 + roundi(into.z * 100.0) + roundi(into.y * 100.0) * 17
	var straight := absf(into.dot(n))
	if wild and _h(a, b) < T.FENCE_DEAD:
		v = n * 0.7 + Vector3(v.x, 0, v.z).slide(n) * 0.12 + Vector3.DOWN * 0.8
		s = Vector3.ZERO
		return
	var w := smoothstep(T.FENCE_WILD[0], T.FENCE_WILD[1], straight * 0.6 + into.length() * 0.4) if wild else 0.0
	s *= 0.5
	v = v.rotated(Vector3.UP, (_h(a + 1, b) - 0.5) * 1.5 * w) * lerpf(T.FENCE_SOFT[0], T.FENCE_SOFT[1], _h(a + 2, b) if wild else 0.5)
	v.y += (_h(a + 3, b) * 3.6 - 1.0) * w
	v.y = minf(v.y, sqrt(2.0 * T.G * maxf(0.0, T.FENCE_TOP - p.y)))
	v += n * maxf(0.0, 1.2 - v.dot(n))               # always back into the court

## One sub-step. Returns the collision type, at most one per call (floor wins).
func step(dt: float) -> int:
	var a := v * (-T.DRAG * v.length()) + s.cross(v) * T.MAGNUS
	a.y -= T.G
	var o := p
	v = v.limit_length(T.TOP)
	p += v * dt + a * (0.5 * dt * dt)
	v += a * dt
	var ev := NONE
	# net
	if (o.z > 0.0) != (p.z > 0.0) and absf(p.x) < T.half_w:
		var f := o.z / (o.z - p.z)
		var y := lerpf(o.y, p.y, f)
		var h := net_h(p.x)
		if y < h - T.R * 0.5:
			p.z = signf(o.z if o.z != 0.0 else -v.z) * 0.06
			p.y = maxf(y, T.R)
			v = Vector3(v.x * 0.3, v.y * 0.2, -v.z * 0.08)
			s *= 0.2
			ev = NET
		elif y < h + T.R:
			v = Vector3(v.x * 0.75, maxf(absf(v.y) * 0.4, 1.6), v.z * 0.5)
			s *= 0.5
			p.y = h + T.R * 1.5
			ev = CORD
	# light posts: above the fence they stand alone
	if maxf(o.y, p.y) > T.WALL_LOW and minf(o.y, p.y) < T.LAMP[2] and absf(absf(p.x) - T.half_w) < 0.6 and absf(absf(p.z) - T.LAMP[0]) < 0.6:
		var c := Vector2(signf(p.x) * (T.half_w + T.LAMP[1]), signf(p.z) * T.LAMP[0])
		var f := Vector2(o.x, o.z) - c
		var d := Vector2(p.x - o.x, p.z - o.z)
		var r: float = T.LAMP[3] + T.R
		var fd := f.dot(d)
		var disc := fd * fd - d.length_squared() * (f.length_squared() - r * r)
		if fd < 0.0 and disc >= 0.0:
			var t := maxf(0.0, (-fd - sqrt(disc)) / d.length_squared())
			var y := lerpf(o.y, p.y, t)
			if t <= 1.0 and y > T.WALL_LOW and y < T.LAMP[2]:
				p = Vector3(o.x + d.x * t, y, o.z + d.y * t)
				if absf(o.x) < T.half_w:      # it leaves the court with its next step, if it still does
					p.x = clampf(p.x, 0.001 - T.half_w, T.half_w - 0.001)
				_surf(Vector3(f.x + d.x * t, 0, f.y + d.y * t).normalized(), 0.6, 0.3)
				ev = MESH
	# side walls
	var lim := T.half_w
	var was_in := absf(o.x) < lim
	if was_in != (absf(p.x) < lim) and absf(p.z) < T.HALF_L + 0.2 and absf(p.z) > T.DOOR:
		if p.y < wall_h(p.z):
			var sx := signf(p.x)
			var gl := p.y < glass_h(p.z)
			var into := v
			p.x = sx * (lim - 0.03 if was_in else lim + 0.03)
			_surf(Vector3(-sx if was_in else sx, 0, 0), T.E_GLASS if gl else T.E_MESH, T.MU_GLASS if gl else T.MU_MESH)
			ev = GLASS if gl else MESH
			if gl:
				_glass(into.x)
			else:
				_fence(into)
		elif was_in:
			ev = EXIT
	elif was_in and absf(p.x) >= lim and absf(p.z) <= T.DOOR:
		ev = EXIT
	# back walls
	lim = T.HALF_L
	was_in = absf(o.z) < lim
	if was_in != (absf(p.z) < lim) and absf(p.x) < T.half_w + 0.05:
		if p.y < T.WALL_HIGH:
			var sz := signf(p.z)
			var gl2 := p.y < 3.0

			p.z = sz * (lim - 0.03 if was_in else lim + 0.03)
			var into := v.z
			_surf(Vector3(0, 0, -sz if was_in else sz), T.E_GLASS if gl2 else T.E_MESH, T.MU_GLASS if gl2 else T.MU_MESH)
			if gl2:
				_glass(into)
			else:
				v *= _soak(into)
			ev = GLASS if gl2 else MESH

		elif was_in:
			ev = EXIT
	# floor
	if p.y < T.R and v.y < 0.0:
		p.y = T.R
		var hv := Vector3(v.x, 0, v.z)
		var top := 0.0
		if hv.length_squared() > 0.01:
			top = s.dot(Vector3.UP.cross(hv.normalized()))
		var sp := -v.y
		var e := clampf(T.E_FLOOR + top * T.SPIN_E - maxf(0.0, sp - 6.0) * 0.006, 0.45, 0.9)
		_surf(Vector3.UP, e, T.MU_FLOOR)
		if kick <= T.LOB_BOUNCE:     # a lob drops from the sky: it jumps up and hardly travels, so the glass only nudges it back
			v = Vector3(v.x * T.tune.lob_on, clampf(sp * 0.55, minf(4.0, T.tune.lob_up), T.tune.lob_up), v.z * T.tune.lob_on)
			s *= 0.1
			kick = 0.0
		elif kick != 0.0:            # a kick smash jumps, a flat one skids
			v = Vector3(v.x * (1.0 - kick * 0.25), v.y * (1.0 + kick), v.z * (1.0 - kick * 0.25))
			kick = 0.0
		tired = false
		ev = FLOOR
	return ev
