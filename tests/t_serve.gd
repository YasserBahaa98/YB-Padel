extends RefCounted
## The serve: a moment on the arc, three kinds, and a slice that has to be read early but is never an ace by itself.
var h

static func serve(btn: int, err: int, ax: float, az := 0.55, x := 1.6, duel := false) -> MatchSim:
	var m := MatchSim.new(duel)
	m.replays = false
	m._go(MatchSim.Ph.SERVE)
	var s := m.server()
	var sx := m.serve_x()
	m.pl[s].p.x = x * sx
	for k in 90:
		var on := k > 4 and k < 5 + T.SERVE_AT - err
		m.step([0, 1, 2, 3].map(func(j: int) -> int: return Inp.pack(Vector2.ZERO, Vector2(ax * -sx, az), btn if on else 0) if j == s else Inp.none()))
		if m.ph == MatchSim.Ph.RALLY: break
	return m

## [why it was a fault or NONE, landing depth, how high it bounces]
static func lands(m: MatchSim) -> Array:
	var up := 0.0
	var at := 0.0
	m.events.clear()
	for k in 160:
		m.step([0, 0, 0, 0])
		for e in m.events:
			if e.type == "fault": return [true, absf(m.ball.p.z), 0.0]
			if e.type == "ball" and e.hit == Ball.FLOOR and at == 0.0: at = absf(e.p.z)
		m.events.clear()
		if at > 0.0: up = maxf(up, m.ball.p.y)
		if m.ph != MatchSim.Ph.RALLY: break
	return [at == 0.0, at, up]

## The best footwork a receiver gets who starts `react` ticks after the hit, running straight to where they meet it. -1: not reached.
static func returned(m0: MatchSim, react: int, dash: bool) -> float:
	var best := -1.0
	var r := m0.receiver()
	var z := MatchSim.zs(MatchSim.team(r))
	var a := m0.save()
	for at in range(36, 110, 3):
		if m0.path_bounces(at) != 1 or m0.path_at(at).y < 0.06:
			continue
		var c := m0.path_at(at)
		var m := MatchSim.new(m0.duel)
		m.replays = false
		m.load(a)
		for k in at + 4:
			var q := m.pl[r]
			var to := Vector3(c.x - T.LAT * (1.0 if (c.x - q.p.x) * z > -0.12 else -1.0) * z, 0, c.z + T.FWD * z) - q.p
			var b := Inp.FLAT if k >= react and k < at - T.LEAD and k > at - T.LEAD - 9 else 0
			if dash and k == react: b |= Inp.DASH
			var mv := Vector2(to.x, to.z) * 3.0 if k >= react and to.length() > 0.1 else Vector2.ZERO
			m.step([0, 1, 2, 3].map(func(j: int) -> int: return Inp.pack(mv, Vector2(0, 0.6), b) if j == r else Inp.none()))
			for e in m.events:
				if e.type == "hit": best = maxf(best, e.foot)
			m.events.clear()
		if best >= 1.0: break
	return best

func test_the_moment() -> void:
	for btn in [Inp.FLAT, Inp.TOP, Inp.SLICE]:
		var perfect := serve(btn, 0, 0.6)
		var v := perfect.ball.v.length()
		h.ok(not lands(perfect)[0], "a perfect one is in")
		for err in [-3, 3]:
			var m := serve(btn, err, 0.6)
			h.ok(is_equal_approx(m.ball.v.length(), v) or absf(m.ball.v.length() - v) < 0.3, "anywhere in the green it is the same serve")
		for err in [30, 20, 12, 7]:
			var m := serve(btn, err, 0.6)
			h.ok(m.ball.v.length() < v * (0.96 if btn == Inp.SLICE else 0.92) and not lands(m)[0], "early is weak, but in")
		h.ok(lands(serve(btn, -14, 0.6))[0], "far too late is a fault")
	h.ok(serve(Inp.FLAT, -T.SERVE_AT, 0.6).ph != MatchSim.Ph.RALLY, "never let go is no serve")

func test_perfect_ones_are_in() -> void:
	for duel in [false, true]:
		for btn in [Inp.FLAT, Inp.TOP, Inp.SLICE]:
			for x in [0.5, 1.6, 4.3]:
				for ax in [0.0, 0.3, 0.7, 1.0]:
					for az in [0.3, 0.6, 1.0]:
						var l := lands(serve(btn, 0, ax, az, x, duel))
						h.ok(not l[0], "button %d from %.1f aimed %.1f/%.1f" % [btn, x, ax, az])

func test_a_slice_is_slow() -> void:
	var walk := 0
	var n := 0
	var worst := 1.0
	for x in [0.5, 1.6, 4.3]:
		for ax in [0.0, 0.35, 0.7, 1.0]:
			var m := serve(Inp.SLICE, 0, ax, 0.6, x)
			n += 1
			h.ok(returned(m, 12, false) >= 0.0, "started at once it can be run down")
			walk += int(returned(m, 24, false) > T.FOOT_OK)
			worst = minf(worst, returned(m, 18, true))
	print("    perfect slices: started 0.4 s late: reached in good shape without a dash %d of %d; 0.3 s late with one: worst footwork %.2f" % [walk, n, worst])
	h.ok(walk == n and worst > 0.8, "there is time to run to it")
	var v := serve(Inp.SLICE, 0, 0.5).ball.v
	h.ok(Vector2(v.x, v.z).length() * 3.6 < 60.0, "and it is a slow one: %.0f km/h" % (Vector2(v.x, v.z).length() * 3.6))
	print("    hops %.2f / %.2f m" % [lands(serve(Inp.SLICE, 0, 0.5))[2], lands(serve(Inp.SLICE, 12, 0.5))[2]])
	h.ok(lands(serve(Inp.SLICE, 0, 0.5))[2] < 0.56 and lands(serve(Inp.SLICE, 12, 0.5))[2] > lands(serve(Inp.SLICE, 0, 0.5))[2], "it stays low, a bad one hops higher")
	for btn in [Inp.FLAT, Inp.TOP]:
		for ax in [0.0, 1.0]:
			h.ok(returned(serve(btn, 0, ax), 15, false) > 0.0, "the others can be run down")

func test_spin_breaks_away() -> void:
	var m := serve(Inp.TOP, 0, 0.4, 0.6)
	var f := serve(Inp.FLAT, 0, 0.4, 0.6)
	var bend := func(a: MatchSim) -> float: return absf(a.path_at(48).x - a.path_at(24).x) - absf(a.path_at(24).x - a.path_at(0).x)      # more sideways the longer it flies
	h.ok(bend.call(m) > 0.3 and bend.call(f) < 0.0, "%.2f against %.2f" % [bend.call(m), bend.call(f)])

## A shot button held since the last point serves at once: from the hand, not from where that ball lies.
func test_a_held_button_serves_from_the_hand() -> void:
	for lies: Vector3 in [Vector3(-4, 0.04, -9), Vector3(3, 0.04, 2)]:
		var m := MatchSim.new()
		m.replays = false
		m._start_reset()
		m.ball.p = lies
		var s := m.server()
		for k in T.RESET_T + 10:
			m.step([0, 1, 2, 3].map(func(j: int) -> int: return Inp.pack(Vector2.ZERO, Vector2(0, 0.55), Inp.FLAT if j == s else 0)))
			if m.ph == MatchSim.Ph.TOSS: break
		var off := m.ball.p - m.pl[s].p
		h.ok(m.ph == MatchSim.Ph.TOSS and Vector2(off.x, off.z).length() < 0.7 and off.y > 0.8, "tossed %s from the server" % off)
