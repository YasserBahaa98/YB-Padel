class_name Shots
## Finds the launch velocity that lands a spinning, dragging ball on a chosen spot.

static var hit_net_y := 0.0     # net clearance of the last solve, for tests

## Flies from p for tf seconds. Returns [end position, lowest obstacle clearance].
static func _fly(p: Vector3, v: Vector3, s: Vector3, tf: float) -> Array:
	var cnt := maxi(6, ceili(tf * 60.0))
	var h := tf / cnt
	var clear := 99.0
	for i in cnt:
		var a := v * (-T.DRAG * v.length()) + s.cross(v) * T.MAGNUS
		a.y -= T.G
		var q := p + v * h + a * (0.5 * h * h)
		if (p.z > 0.0) != (q.z > 0.0):
			var y := lerpf(p.y, q.y, p.z / (p.z - q.z))
			if absf(q.x) < T.HALF_W:
				clear = minf(clear, y - Ball.net_h(q.x))
		if (absf(p.x) < T.HALF_W) != (absf(q.x) < T.HALF_W) and absf(q.z) > T.DOOR and absf(q.z) < T.HALF_L and i < cnt - 1:
			clear = minf(clear, minf(p.y, q.y) - Ball.wall_h(q.z) - 0.15)
		v += a * h
		p = q
	return [p, clear]

static func solve(p: Vector3, target: Vector3, top: float, side: float, pace: float, clearance: float) -> Array:
	var d := target - p
	d.y = 0.0
	var dist := maxf(d.length(), 0.5)
	var dir := d / dist
	var s := Vector3.UP.cross(dir) * top + Vector3.UP * side
	var tf := dist / pace
	var v := Vector3(d.x / tf, (T.R - p.y) / tf + 0.5 * T.G * tf, d.z / tf)
	for i in 40:
		var r: Array
		for j in 3:
			r = _fly(p, v, s, tf)
			v += (target - r[0]) / tf
		hit_net_y = r[1]
		if r[1] >= clearance:
			break
		var tf2 := tf * 1.07
		v = Vector3(v.x * tf / tf2, v.y + 0.5 * T.G * (tf2 - tf), v.z * tf / tf2)
		tf = tf2
	return [v, s, tf]
