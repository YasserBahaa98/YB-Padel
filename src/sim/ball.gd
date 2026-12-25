class_name Ball extends RefCounted
## Ball flight and collision. Spin `s` is surface velocity (omega * radius), so it is in m/s.

enum { NONE, FLOOR, GLASS, MESH, NET, CORD, EXIT }

var p := Vector3(0, 1, 0)
var v := Vector3.ZERO
var s := Vector3.ZERO
var kick := 0.0
var n := Vector3.UP          # normal of the last collision

func copy_from(b: Ball) -> void:
	p = b.p; v = b.v; s = b.s; kick = b.kick

static func wall_h(z: float) -> float:
	return T.WALL_HIGH if absf(z) > 8.0 else T.WALL_LOW

static func glass_h(z: float) -> float:
	var a := absf(z)
	return 3.0 if a > 8.0 else (2.0 if a > 6.0 else 0.0)

static func net_h(x: float) -> float:
	return lerpf(T.NET_MID, T.NET_POST, minf(1.0, absf(x) / 5.0))

static func inside(q: Vector3) -> bool:
	return absf(q.x) < T.HALF_W and absf(q.z) < T.HALF_L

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

## One sub-step. Returns the collision type, at most one per call (floor wins).
func step(dt: float) -> int:
	var a := v * (-T.DRAG * v.length()) + s.cross(v) * T.MAGNUS
	a.y -= T.G
	var o := p
	p += v * dt + a * (0.5 * dt * dt)
	v += a * dt
	var ev := NONE
	# net
	if (o.z > 0.0) != (p.z > 0.0) and absf(p.x) < T.HALF_W:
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
	# side walls
	var lim := T.HALF_W
	var was_in := absf(o.x) < lim
	if was_in != (absf(p.x) < lim) and absf(p.z) < T.HALF_L + 0.2 and absf(p.z) > T.DOOR:
		if p.y < wall_h(p.z):
			var sx := signf(p.x)
			var gl := p.y < glass_h(p.z)
			p.x = sx * (lim - 0.03 if was_in else lim + 0.03)
			_surf(Vector3(-sx if was_in else sx, 0, 0), T.E_GLASS if gl else T.E_MESH, T.MU_GLASS if gl else T.MU_MESH)
			ev = GLASS if gl else MESH
		elif was_in:
			ev = EXIT
	elif was_in and absf(p.x) >= lim and absf(p.z) <= T.DOOR:
		ev = EXIT
	# back walls
	lim = T.HALF_L
	was_in = absf(o.z) < lim
	if was_in != (absf(p.z) < lim) and absf(p.x) < T.HALF_W + 0.05:
		if p.y < T.WALL_HIGH:
			var sz := signf(p.z)
			var gl2 := p.y < 3.0
			p.z = sz * (lim - 0.03 if was_in else lim + 0.03)
			var soak: float = 1.0 - T.GLASS_SOAK[2] * smoothstep(T.GLASS_SOAK[0], T.GLASS_SOAK[1], absf(v.z))
			_surf(Vector3(0, 0, -sz if was_in else sz), T.E_GLASS if gl2 else T.E_MESH, T.MU_GLASS if gl2 else T.MU_MESH)
			v *= soak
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
			v = Vector3(v.x * T.LOB_ON, clampf(sp * 0.55, 4.0, T.LOB_UP), v.z * T.LOB_ON)
			s *= 0.1
			kick = 0.0
		elif kick != 0.0:            # a kick smash jumps, a flat one skids
			v = Vector3(v.x * (1.0 - kick * 0.25), v.y * (1.0 + kick), v.z * (1.0 - kick * 0.25))
			kick = 0.0
		ev = FLOOR
	return ev
