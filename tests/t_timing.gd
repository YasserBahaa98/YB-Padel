extends RefCounted
var h
## The settled moment, hard balls, mashing and the speed limit.

static func strike(z: float, speed: float, err: int, n: int, mash := 0, btn := Inp.FLAT, charge := 0.0) -> MatchSim:
	var m := MatchSim.new()
	m.replays = false
	m.ph = MatchSim.Ph.RALLY
	m.last_team = 1; m.last_slot = 2; m.rally = n; m.tick = n * 13; m.crossed = true
	m.ball.p = Vector3(-2.0 + n * 0.2, 1.2, z)
	m.ball.v = Vector3(0, -1, speed)
	var q := m.pl[0]
	q.p = Vector3(m.ball.p.x - 0.7, 0, z + 0.4); q.b = btn; q.err = err; q.last_q = 1.0; q.az = 0.7; q.mash = mash; q.charge = charge
	m._hit(0)
	for w in m.pl: w.on = false
	return m

static func lands(m: MatchSim) -> float:        # its highest point, or -1 when it does not land in
	var top := 0.0
	while m.bounces == 0 and m.ph == MatchSim.Ph.RALLY and m.tick < 2000:
		m.step([0, 0, 0, 0])
		top = maxf(top, m.ball.p.y)
	return top if m.bounces == 1 else -1.0

func test_hard_balls_want_precision() -> void:
	for z in [1.5, 4.0, 6.9]:
		var tops := []
		var pace := []
		for n in 20:
			for err in [-1, 0, 1]:
				var m := strike(z, 31.0, err, n)
				var sp := Vector2(m.ball.v.x, m.ball.v.z).length()
				pace.append(sp)
				h.ok(sp < 14.5, "a block is no counter-attack: %.1f" % sp)
				tops.append(lands(m))
			for err in [-3, -2, 2, 3]:
				h.ok(lands(strike(z, 31.0, err, n)) < 0.0, "not dead on time at %.1f m is lost" % z)
			h.ok(lands(strike(z, 31.0, 0, n, 2)) < 0.0, "mashing does not block it")
		tops.sort(); pace.sort()
		print("    from %.1f m: up to %.1f / %.1f / %.1f m, %.0f / %.0f / %.0f km/h (lowest, middle, highest)" % [z, tops[0], tops[30], tops[-1], pace[0] * 3.6, pace[30] * 3.6, pace[-1] * 3.6])
		h.ok(tops.min() > 0.0 and tops.max() - tops.min() > 1.5, "in, at any height: %.1f to %.1f" % [tops.min(), tops.max()])
	for err in [-4, 4]:
		h.ok(lands(strike(9.3, 31.0, err, 3)) > 0.0, "kinder at the back")
	h.ok(lands(strike(3.0, 12.0, 3, 3)) > 0.0, "a normal ball is as easy as ever")
	var hold := strike(3.0, 28.0, 0, 3, 0, Inp.FLAT, 0.8)
	var sp := hold.ball.v.length()
	h.ok(sp > 12.0 and lands(hold) > 0.0, "a loaded volley still holds: %.1f" % sp)

func test_mashing_spoils_a_lob() -> void:
	var a := lands(strike(7.0, 10.0, 0, 4, 0, Inp.LOB))
	h.ok(a > 5.4 and a < 6.2 and lands(strike(7.0, 10.0, 0, 4, 3, Inp.LOB)) < a - 1.0, "perfect %.1f m, mashed lower" % a)

func test_presses_count() -> void:
	var m := MatchSim.new()
	m.ph = MatchSim.Ph.RALLY
	m.last_team = 1
	m.ball.p = Vector3(0, 30, -8)
	for k in 40: m.step([Inp.pack(Vector2.ZERO, Vector2.ZERO, Inp.FLAT if k % 6 < 2 else 0), 0, 0, 0])
	h.ok(m.pl[0].mash >= 3, "mashing is noticed: %d" % m.pl[0].mash)

## Exit saves used to be shot over the fence at up to 379 km/h.
func test_nothing_beats_the_limit() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var top := 0.0
	var fast := 0.0
	for i in 3000:
		var m := MatchSim.new()
		m.replays = false
		m.ph = MatchSim.Ph.RALLY
		m.last_team = 1; m.last_slot = 2; m.rally = i; m.crossed = true; m.bounces = 1; m.exited = 1
		m.ball.p = Vector3(rng.randf_range(5.4, 9.0) * (1 if i % 2 else -1), rng.randf_range(0.3, 2.4), rng.randf_range(-4.0, 9.0))
		m.ball.v = Vector3(signf(m.ball.p.x) * 6.0, -2, 2)
		var q := m.pl[0]
		q.p = m.ball.p * Vector3(1, 0, 1) + Vector3(0.7 * signf(m.ball.p.x), 0, 0.4)
		q.b = [Inp.FLAT, Inp.SLICE, Inp.TOP, Inp.LOB][i % 4]; q.err = rng.randi_range(-6, 6); q.last_q = 1.0; q.charge = rng.randf(); q.ax = rng.randf_range(-1, 1); q.az = rng.randf()
		m._hit(0)
		fast = maxf(fast, m.ball.v.length())
		var up := m.ball.p.y + maxf(m.ball.v.y, 0) ** 2 / (2.0 * T.G)
		top = maxf(top, up)
	print("    saves: fastest %.0f km/h, highest %.1f m" % [fast * 3.6, top])
	h.ok(fast <= T.TOP + 0.1 and top < 14.0, "no rockets")

func test_the_moment_stays() -> void:
	var m := MatchSim.new(false, 9, 1)
	m.replays = false
	var seen := [{}, {}, {}, {}]
	var shots := 0
	var moved := 0
	var fast := 0.0
	while m.tick < 60 * 60 * 5 and m.ph != MatchSim.Ph.OVER:
		var inp := []
		for i in 4: inp.append(Bot.think(m, i, 0.95))
		m.step(inp)
		fast = maxf(fast, m.ball.v.length())
		for e in m.events:
			if e.type == "hit":
				if not m.is_serve:
					shots += 1
					moved += int(seen[e.slot].get("moved", false))
				seen = [{}, {}, {}, {}]
		m.events.clear()
		for i in 4:
			var q := m.pl[i]
			if q.st in [Pl.IDLE, Pl.CHARGE] and q.meet > m.tick:
				var s: Dictionary = seen[i]
				if s.has("at") and s.at != q.meet and s.at > m.tick + 1:
					s.moved = true
				s.at = q.meet
	print("    moved on %d of %d shots, fastest ball %.0f km/h" % [moved, shots, fast * 3.6])
	h.ok(shots > 40 and moved < shots * 0.2 and fast < T.TOP + 0.5, "it stays where it was")
