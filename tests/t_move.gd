extends RefCounted
## Players have weight, drops stay low, and a volley is worth more than a block.
var h
const K := preload("res://tests/t_kick.gd")

## Ticks to get within `near` of p, starting from rest.
static func ticks(p0: Vector3, p: Vector3, near: float, dash: bool, v := Vector3.ZERO) -> int:
	var x := p0
	for k in 400:
		var d := p - x
		if d.length() <= near:
			return k
		if dash and k < T.DASH_T:
			v = d.normalized() * T.DASH_SPEED
		else:
			v = MatchSim.steer(v.limit_length(T.SPEED * (T.SPLIT_BOOST if k < T.SPLIT_T else 1.0)), d.normalized() * T.SPEED * (T.SPLIT_BOOST if k < T.SPLIT_T else 1.0))
		x += v * T.DT
	return 400

static func flight(b: Ball) -> Array:
	var out := []
	var n := 0
	for k in 400:
		for j in T.SUB:
			if b.step(T.DT / T.SUB) == Ball.FLOOR: n += 1
		if n > 1: break
		out.append([b.p, n])
	return out

func test_weight() -> void:
	var v := Vector3.ZERO
	var up := 0
	while v.length() < T.SPEED * 0.98:
		v = MatchSim.steer(v, Vector3(T.SPEED, 0, 0))
		up += 1
	var turn := 0
	while v.x > -T.SPEED * 0.98:
		v = MatchSim.steer(v, Vector3(-T.SPEED, 0, 0))
		turn += 1
	print("    full speed after %.2f s, turned round after %.2f s" % [up / 60.0, turn / 60.0])
	h.ok(up in range(20, 32) and turn > up + 8, "getting going takes a moment, turning longer")
	h.ok(ticks(Vector3.ZERO, Vector3(0.6, 0, 0), 0.1, false) <= 15, "small steps stay quick")

func test_corners_are_not_free() -> void:
	var rng := RandomNumberGenerator.new()
	for sh: Array in [["drive", Inp.FLAT, 1, 0.9, 8.0], ["vibora", Inp.SLICE, 0, 2.7, 4.0], ["bandeja", Inp.SLICE, 0, 2.7, 4.0], ["volley", Inp.FLAT, 0, 1.2, 2.8]]:
		for z in [3.0, 7.5]:
			var got := [0, 0]
			rng.seed = 5
			for i in 60:
				var side := 1.0 if i % 2 else -1.0
				var m := K.strike(Vector3(rng.randf_range(-3, 3), sh[3], sh[4]), sh[1], 0.3 if sh[0] == "bandeja" else 0.9, [0, 1, 2, 3, -2][i % 5], Vector2(side * rng.randf_range(0.6, 0.95), rng.randf_range(0.6, 0.95)))
				if sh[0] == "volley":
					m = MatchSim.new()
					m.ph = MatchSim.Ph.RALLY
					m.last_team = 1
					m.ball.p = Vector3(rng.randf_range(-3, 3), 1.2, 2.8)
					m.ball.v = Vector3(0, 0, 12)
					m.pl[0].charge = 0.5; m.pl[0].last_q = 1.0; m.pl[0].ax = side * 0.8; m.pl[0].az = 0.8; m.pl[0].b = Inp.FLAT
					m._hit(0)
				var f := flight(m.ball)
				var p0 := Vector3(-side * rng.randf_range(1.0, 3.0), 0, -z)       # drawn to the other side by the point so far
				for dash in 2:
					for k in range(22, f.size()):
						var p: Vector3 = f[k][0]
						if p.z < -0.4 and p.y < 2.8 and p.y > 0.3 and absf(p.x) < 5 and ticks(p0, Vector3(p.x, 0, p.z), 1.2, dash == 1) <= k - 21:
							got[dash] += 1
							break
			print("    %s, defender %.1f m from the net: reached %d%%, with a dash %d%%" % [sh[0], z, got[0] * 100 / 60, got[1] * 100 / 60])
			if sh[0] == "drive":
				h.ok(got[1] in range(14, 48), "a good drive into the open corner is no gift, and not hopeless: %d of 60" % got[1])

func test_drops_stay_low() -> void:
	for b in [Inp.SLICE | Inp.TOUCH, Inp.TOP | Inp.TOUCH]:
		for z in [2.5, 5.0, 8.5, 9.6]:
			var s := []
			for e in range(-8, 9, 2):
				var m := K.strike(Vector3(0.5, 0.8, z), b, 0.5, e, Vector2(0.3, 0.2))
				var top := 0.0
				var land := 0.0
				for x in flight(m.ball):
					if x[1] == 0: top = maxf(top, x[0].y)
					elif land == 0.0: land = -x[0].z
				s.append("%.1f>%.1f" % [top, land])
				h.ok(top < 2.3, "a drop is no lob: %.1f m high, %d off from %.1f" % [top, e, z])
				if e == 0: h.ok(z > 9.0 or land > 0.5 and land < 3.5, "a good one is over and short: %.1f" % land)
			print("    %d from %.1f, high > lands: %s" % [b, z, s])

func test_volley_beats_block() -> void:
	var sp := func(c: float, e: int) -> float:
		var m := MatchSim.new()
		m.ph = MatchSim.Ph.RALLY
		m.last_team = 1
		m.ball.p = Vector3(0.5, 1.2, 2.5)
		m.ball.v = Vector3(0, 0, 12)
		var q := m.pl[0]
		q.p = Vector3(0, 0, 2.9); q.charge = c; q.err = e; q.last_q = 1.0; q.ax = 0.5; q.az = 0.8; q.b = Inp.FLAT
		m._hit(0)
		return m.ball.v.length()
	print("    block %.1f; volley light %.1f, half %.1f, full %.1f; light and off %.1f" % [sp.call(0.0, 0), sp.call(0.15, 0), sp.call(0.5, 0), sp.call(1.0, 0), sp.call(0.15, 4)])
	h.ok(sp.call(0.15, 4) > sp.call(0.0, 0) * 1.1 and sp.call(0.15, 0) > sp.call(0.0, 0) * 1.4, "any real volley beats a perfect block")
	h.ok(sp.call(1.0, 0) < 29.5, "the best one is as hard as before")

## Late costs a volley pace and direction, step by step; early keeps what it had.
func test_late_volley_is_weak_and_wide() -> void:
	for c in [0.35, 1.0]:
		var sp := []
		var off := []
		for err in [0, -2, -3, -4, -6, -8]:
			var m := MatchSim.new()
			m.ph = MatchSim.Ph.RALLY
			m.last_team = 1
			m.ball.p = Vector3(0.0, 1.3, 2.8)
			m.ball.v = Vector3(0, 0, 14)
			var q := m.pl[0]
			q.p = Vector3(-0.7, 0, 3.2); q.charge = c; q.err = err; q.last_q = 1.0; q.ax = 0.0; q.az = 0.8; q.b = Inp.FLAT
			m._hit(0)
			sp.append(snappedf(m.ball.v.length(), 0.1))
			off.append(snappedf(rad_to_deg(absf(atan2(m.ball.v.x, -m.ball.v.z))), 0.1))
		print("    load %.2f, 0 to 8 ticks late: %s m/s, %s degrees off" % [c, sp, off])
		h.ok(sp[0] == sp[1] and sp[2] < sp[0] * 0.95 and sp[3] < sp[0] * 0.87 and sp[5] < sp[0] * 0.65, "later is weaker: %s" % [sp])
		h.ok(off[2] > off[1] and off[3] > off[2] and off[5] > off[4] and off[5] > 6.0, "later is wider: %s" % [off])

## A dash is worth a real step more at any moment, standing or already at full speed.
func test_dash_is_felt_on_the_run() -> void:
	for run_up in [0, 60]:
		var x := []
		for dash in [0, Inp.DASH]:
			var m := MatchSim.new()
			m.ph = MatchSim.Ph.POINT
			var q := m.pl[0]
			q.p = Vector3(-4.0 if run_up == 0 else -4.5, 0, 6)
			q.v = Vector3(T.SPEED if run_up else 0.0, 0, 0)
			for k in 40:
				m.pt = 0
				m.step([Inp.pack(Vector2.RIGHT, Vector2.ZERO, dash if k == 2 else 0), Inp.none(), Inp.none(), Inp.none()])
			x.append(q.p.x)
			h.ok(q.v.length() < T.SPEED + 0.01, "back to normal speed: %.1f" % q.v.length())
		print("    %s: a dash gains %.2f m" % ["running" if run_up else "standing", x[1] - x[0]])
		h.ok(x[1] - x[0] > 0.6 and x[1] - x[0] < 1.4, "a step, no teleport")
