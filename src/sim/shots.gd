class_name Shots
## Finds the launch velocity that lands a spinning, dragging ball on a chosen spot.

static var hit_net_y := 0.0     # net clearance of the last solve, for tests

## Flies from p for tf seconds. Returns [end position, lowest obstacle clearance].
static func _fly(p: Vector3, v: Vector3, s: Vector3, tf: float) -> Array:
	var from_out := absf(p.x) > T.half_w         # only a save has to climb over the fence; from inside a wide ball just hits it
	var cnt := maxi(6, ceili(tf * 60.0))
	var h := tf / cnt
	var clear := 99.0
	for i in cnt:
		var a := v * (-T.DRAG * v.length()) + s.cross(v) * T.MAGNUS
		a.y -= T.G
		var q := p + v * h + a * (0.5 * h * h)
		if (p.z > 0.0) != (q.z > 0.0):
			var y := lerpf(p.y, q.y, p.z / (p.z - q.z))
			if absf(q.x) < T.half_w + 0.35:      # the post counts too
				clear = minf(clear, y - Ball.net_h(q.x))
		if from_out and absf(p.x) >= T.half_w and absf(q.x) < T.half_w and absf(q.z) > T.DOOR and absf(q.z) < T.HALF_L and i < cnt - 1:
			var over := minf(p.y, q.y) - Ball.wall_h(q.z) - 0.25      # over the fence is enough, the height a lob wants is for the net
			if over < 0.0:
				clear = minf(clear, over - 9.0)
		v += a * h
		p = q
	return [p, clear]

## Would this ball, left alone, bounce over there and come back over the net or leave over the walls?
static func escapes(p: Vector3, v: Vector3, s: Vector3, kick: float) -> bool:
	return back(p, v, s, kick) > 0.0

const OUT := 99.0
static var over_back := false   # of the last back(): it left over the back wall ...
static var corner := false      # ... it met the side glass after its bounce ...
static var door := false        # ... it left through the open doorway ...
static var top := 0.0           # ... and how high it climbed after it

## How high it comes back over the net after one bounce over there: 0 if it does not, OUT if it leaves over the walls.
static func back(p: Vector3, v: Vector3, s: Vector3, kick: float) -> float:
	var b := Ball.new()
	b.p = p; b.v = v; b.s = s; b.kick = kick
	var bn := 0
	over_back = false
	corner = false
	door = false
	top = 0.0
	for i in 360 * T.SUB:
		var e := b.step(T.DT / T.SUB)         # the same steps as the match, or it would judge another bounce
		if bn == 1:
			top = maxf(top, b.p.y)
			corner = corner or e == Ball.GLASS and absf(b.n.x) > 0.5
		if e == Ball.EXIT:
			over_back = absf(b.p.x) < T.half_w
			door = absf(b.p.z) <= T.DOOR
			return OUT if bn == 1 and absf(b.p.z) > T.DOOR else 0.0      # rolling out of the open doorway is anybody's shot
		if e == Ball.NET:
			return 0.0
		if e == Ball.FLOOR:
			bn += 1
			if bn == 2:
				return 0.0
		if bn == 1 and b.p.z * p.z > 0.0:
			return maxf(b.p.y, 0.1)
	return 0.0

## Where it first meets the floor.
static func lands(p: Vector3, v: Vector3, s: Vector3) -> Vector3:
	var b := Ball.new()
	b.p = p; b.v = v; b.s = s
	for i in 360 * T.SUB:
		var o := b.p
		if b.step(T.DT / T.SUB) == Ball.FLOOR:
			return b.p if o.y <= T.R else o.lerp(b.p, 0.5)
	return b.p

static func solve(p: Vector3, target: Vector3, top: float, side: float, pace: float, clearance: float, air := 99.0) -> Array:
	var d := target - p
	d.y = 0.0
	var dist := maxf(d.length(), 0.5)
	var dir := d / dist
	var s := Vector3.UP.cross(dir) * top + Vector3.UP * side
	var tf := minf(dist / pace, air)
	var v := Vector3(d.x / tf, (T.R - p.y) / tf + 0.5 * T.G * tf, d.z / tf)
	for i in 40:
		var r: Array
		for j in 3 if absf(top) < 15.0 else 9:      # a hard-dipping lob bends too much for three guesses
			r = _fly(p, v, s, tf)
			v += (target - r[0]) / tf
		hit_net_y = r[1]
		if r[1] >= clearance and v.length() <= T.TOP or tf >= air or tf > 3.0:
			break
		var tf2 := minf(tf * (1.07 if r[1] < clearance else clampf(v.length() / T.TOP * 1.001, 1.002, 1.07)), air)      # only just as much slower as the speed limit asks for
		v = Vector3(v.x * tf / tf2, v.y + 0.5 * T.G * (tf2 - tf), v.z * tf / tf2)
		tf = tf2
	return [v, s, tf]
