extends RefCounted
## The kick smash by its quality, the rulo, the fence, and the lifted answer to a chiquita.
var h
const S := preload("res://tests/t_shots.gd")

static func strike(p: Vector3, b: int, c: float, err: int, aim: Vector2, machine := -1.0) -> MatchSim:
	var m := MatchSim.new()
	S.setup(m, {"to": Vector3(0, 0, 5), "at": Vector3(0, 0, 8.4)})
	m.bounces = 1
	m.ball.p = p
	var q := m.pl[0]
	q.p = Vector3(p.x, 0, p.z); q.charge = c; q.err = err; q.last_q = 1.0; q.ax = aim.x; q.az = aim.y; q.b = b; q.over = p.y > T.OVER_MIN
	m.machine = machine
	m._hit(0)
	return m

func test_kick_smash_scale() -> void:
	for p: Vector3 in [Vector3(0.4, 2.7, 2.5), Vector3(-1, 2.7, 4.0), Vector3(2, 2.7, 4.8)]:
		for az in [0.45, 0.7]:
			var ys := []
			for g in [0.3, 0.55, 0.62, 0.68, 0.76, 0.84, 1.0]:
				var b := strike(p, Inp.TOP, 1.0, 0, Vector2(0.1, az), g).ball
				ys.append(snappedf(Shots.back(b.p, b.v, b.s, b.kick), 0.1))
				h.ok(b.v.length() > 20.0, "always a smash: %.0f m/s at %d%%" % [b.v.length(), g * 100])
			var b2 := strike(p, Inp.TOP, 1.0, 0, Vector2(0.1, az), 0.5).ball
			var top := 0.0
			var bn := 0
			for k in 600:
				if b2.step(T.DT / T.SUB) == Ball.FLOOR:
					bn += 1
					if bn == 2: break
				if bn == 1: top = maxf(top, b2.p.y)
			h.ok(top < 3.4, "a poor one stays low: %.1f m" % top)
			print("    from %s aim %.2f: %s" % [p, az, ys])
			h.ok(ys[0] == 0.0 and ys[1] == 0.0 and ys[2] == 0.0, "a poor one stays over there: %s" % [ys])
			h.ok(ys[3] > 0.8 and ys[3] < 2.3 and ys[5] > 2.3 and ys[5] < 3.4, "a decent one comes back, higher the better: %s" % [ys])
			h.ok(ys[6] > 3.0, "a perfect one is over everybody: %s" % [ys])
	for i in 200:
		var b := strike(Vector3(-4 + 0.04 * i, 2.7, 1.5 + 0.02 * i), Inp.TOP, 1.0, 0, Vector2(sin(i * 1.7) * 0.79, 0.3 + 0.003 * i), 0.4 + 0.002 * i).ball
		h.ok(Shots.back(b.p, b.v, b.s, b.kick) < Shots.OUT, "only a great one leaves the court (%d)" % i)

func test_rulo_needs_a_good_hit() -> void:
	var why := {}
	for i in 200:
		var err: int = [0, 2, 3, 4, 6, -4, -6][i % 7]
		var m := strike(Vector3(-3.0 + 0.02 * i, 2.7, 2.0 + 0.01 * i), Inp.TOP, 1.0, err, Vector2(0.95 if i % 2 else -0.95, 0.3))
		if m.last_kind != T.K.RULO:
			continue
		var fence := false
		for k in 400:
			m.step([Inp.none(), Inp.none(), Inp.none(), Inp.none()])
			fence = fence or m.events.any(func(e: Dictionary) -> bool: return e.type == "ball" and e.hit == Ball.MESH and m.bounces == 1)
			m.events.clear()
			if m.ph != MatchSim.Ph.RALLY: break
		var good := absi(err) <= 3
		h.ok((m.winner == 0) == good and fence == good, "err %d: team %d, fence %s" % [err, m.winner, fence])
		var w: String = MatchSim.WHY_TXT[m.why]
		why[w] = why.get(w, 0) + 1
	print("    ", why)
	h.ok(why.get("Winner", 0) > 3 * (why.get("Por tres!", 0) + why.get("Por cuatro!", 0) + why.get("Came back over the net", 0)), "after the fence it usually stays in play: %s" % why)

func test_fence_is_wild_but_fair() -> void:
	for v: Vector3 in [Vector3(4, 0, -3), Vector3(12, 1, -12)]:
		var dead := 0
		var zs := []
		for i in 3000:
			var b := Ball.new()
			b.wild = true
			b.p = Vector3(4.95, 0.5 + 0.0005 * i, -3.5 - 0.0006 * i)
			b.v = v
			for k in 10:
				if b.step(T.DT / T.SUB) == Ball.MESH: break
			h.ok(b.v.x < 0.0, "off the fence, not into it")
			if b.v.length() < 1.8: dead += 1
			else: zs.append(rad_to_deg(atan2(b.v.z, -b.v.x)))
		var share := dead / 3000.0
		h.ok(share > 0.06 and share < 0.11, "about 1 in 12 drops dead: %.3f" % share)
		h.ok((zs.max() - zs.min() > 50.0) == (v.x > 8.0), "only a hard ball goes wild: %.0f degrees" % (zs.max() - zs.min()))

func test_good_chiquita_is_lifted() -> void:
	for y in [0.4, 0.9, 1.2]:
		var out := []
		for err in [0, 4]:
			var m := strike(Vector3(0.3, 0.8, 7.5), Inp.TOP | Inp.TOUCH, 0.8, err, Vector2(0, 0.4))
			m.bounces = 0; m.crossed = true
			m.ball.p = Vector3(0, y, -3.0)
			var q := m.pl[2]
			q.charge = 0.6; q.err = 0; q.last_q = 1.0; q.ax = 0.0; q.az = 0.85; q.b = Inp.FLAT; q.over = false
			m._hit(2)
			out.append(m.ball.v.length())
		h.ok(out[0] < out[1] - 1.0 if y < 1.0 else absf(out[0] - out[1]) < 0.5, "taken at %.1f m: %s m/s" % [y, out])
