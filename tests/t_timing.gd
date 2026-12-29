extends RefCounted
var h
const S := preload("res://tests/t_shots.gd")
## The settled moment, the few balls that want it exactly, mashing and the speed limit.

static func strike(z: float, speed: float, err: int, n: int, mash := 0, btn := Inp.FLAT, charge := 0.0, kind := T.K.SMASH, bite := 1.0) -> MatchSim:
	var m := MatchSim.new()
	m.replays = false
	m.ph = MatchSim.Ph.RALLY
	m.last_team = 1; m.last_slot = 2; m.rally = n; m.tick = n * 13; m.crossed = true
	m.last_kind = kind; m.bite = bite
	m.ball.p = Vector3(-2.0 + n % 20 * 0.2, 1.2, z)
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
		for n in 60:
			for err in [0]:
				var m := strike(z, 31.0, err, n)
				var sp := Vector2(m.ball.v.x, m.ball.v.z).length()
				pace.append(sp)
				h.ok(sp < 15.5, "a block is no counter-attack: %.1f" % sp)
				tops.append(lands(m))
			for err in [-2, -1, 1, 2]:
				h.ok(lands(strike(z, 31.0, err, n)) < 0.0, "not dead on time at %.1f m is lost" % z)
			h.ok(lands(strike(z, 31.0, 0, n, 2)) < 0.0, "mashing does not block it")
		tops.sort(); pace.sort()
		print("    from %.1f m: up to %.1f / %.1f / %.1f m, %.0f / %.0f / %.0f km/h (lowest, middle, highest)" % [z, tops[0], tops[30], tops[-1], pace[0] * 3.6, pace[30] * 3.6, pace[-1] * 3.6])
		h.ok(tops.min() > 0.0 and tops.max() - tops.min() > 1.5, "in, at any height: %.1f to %.1f" % [tops.min(), tops.max()])
	for err in [-4, 4]:
		h.ok(lands(strike(9.5, 31.0, err, 3)) > 0.0, "kinder at the back")
	h.ok(lands(strike(7.5, 25.0, 1, 3)) > 0.0 and lands(strike(7.5, 25.0, 3, 3)) < 0.0, "a frame of room right behind the service line")
	var hold := strike(3.0, 28.0, 0, 3, 0, Inp.FLAT, 0.8)
	var sp := hold.ball.v.length()
	h.ok(sp < 15.5 and lands(hold) > 0.0, "a prepared volley is a block too: %.1f" % sp)

## How precise you have to be depends on the shot and on how well it was hit, and on nothing else.
func test_who_wants_the_exact_moment() -> void:
	var fly := Vector3(0, -2, 28)
	var ok := func(k: int, q: float, z: float) -> int: return MatchSim.block_ok(k, q, fly, z, 1.0)
	print("    ticks of room for a smash hit 50 / 65 / 80 / 100 %%: at the net %s, behind the service line %s" % [[0.5, 0.65, 0.8, 1.0].map(func(q: float) -> int: return ok.call(T.K.SMASH, q, 3.0)), [0.5, 0.65, 0.8, 1.0].map(func(q: float) -> int: return ok.call(T.K.SMASH, q, 7.6))])
	h.ok(ok.call(T.K.SMASH, 1.0, 3.0) == 0 and ok.call(T.K.SMASH, 1.0, 7.6) == 1, "a good smash")
	h.ok(ok.call(T.K.VIBORA, 0.85, 3.0) == 4 and ok.call(T.K.VIBORA, 1.0, 7.6) == T.FREE, "a good vibora")
	h.ok(ok.call(T.K.VIBORA, 0.95, 3.0) == 2 and ok.call(T.K.VIBORA, 1.0, 3.0) == 2, "a great one at the net asks for more")
	h.ok(ok.call(T.K.SMASH, 0.35, 3.0) == T.FREE and ok.call(T.K.SMASH, 0.45, 3.0) < T.FREE and ok.call(T.K.VIBORA, 0.6, 3.0) == T.FREE, "a poor one is anybody's")
	for k in [T.K.FLAT, T.K.VOLLEY, T.K.BAJADA, T.K.LOB]:
		h.ok(ok.call(k, 1.0, 3.0) == T.FREE, "no other shot")
	h.ok(MatchSim.block_ok(T.K.SMASH, 1.0, Vector3(0, 0, -20), 8.0, 1.0) == T.FREE and MatchSim.block_ok(T.K.SMASH, 1.0, Vector3(0, 0, 10), 8.0, 1.0) == T.FREE, "nor off the glass, nor when it is spent")

## The ball is full green exactly when the rules let it through, for smashes flying at you in a live game, tapped at every moment around the right one.
func test_the_ball_tells_the_truth() -> void:
	var hard := 0
	var lied := 0
	var lost := 0
	for n in 12:
		for err in range(-4, 5):
			var m := MatchSim.new()
			m.replays = false
			m.ph = MatchSim.Ph.RALLY
			m.last_team = 1; m.last_slot = 2; m.rally = 4; m.crossed = false; m.last_kind = T.K.SMASH if n % 3 else T.K.VIBORA; m.bite = 1.0 - 0.04 * n
			var z := 1.5 + n * 0.45
			for i in [1, 3]: m.pl[i].on = false
			m.ball.p = Vector3(0, 2.6, -4.0)
			m.ball.v = Vector3(0, 0, z + 4.0).normalized() * (24.0 + n % 4 * 3.0) + Vector3(0, -2.0, 0)
			m.pl[0].p = Vector3(-0.7, 0, z)
			var green := false
			for t in 60:
				var k := m.best_contact(0, 90) if m.pl[0].meet > 0 and m.last_team == 1 else -1
				var btn := 0
				if k > 0 and m.pl[0].st in [Pl.IDLE, Pl.CHARGE]:
					green = m.cue(0, 1.0).y >= 1.0     # it is let go in the next tick, as the screen allows for too
					if k - T.LEAD > err and k - T.LEAD <= err + 4: btn = Inp.FLAT
				m.step([Inp.pack(Vector2.ZERO, Vector2(0, 0.6), btn), 0, 0, 0])
				for e in m.events:
					if e.type == "hit" and e.slot == 0:
						hard += 1
						lost += int(e.beaten)
						lied += int(e.beaten == green)
				m.events.clear()
				if m.last_team == 0: break
	print("    %d tapped, %d lost, %d not as the ball said" % [hard, lost, lied])
	h.ok(hard > 60 and lost > 30 and lost < hard - 20 and lied == 0, "full green is safe, anything else is not")

## Wherever you stand, the colour for a fast ball is there right away and stays. Further back it bounces first, and one who stands still does not get to it.
func test_the_colour_is_there_early() -> void:
	var worst := 99
	for n in 40:
		var z := 1.5 + n * 0.15
		var m := MatchSim.new()
		m.replays = false
		m.ph = MatchSim.Ph.RALLY
		m.last_team = 1; m.last_slot = 2; m.rally = 4
		for i in [1, 3]: m.pl[i].on = false
		m.ball.p = Vector3(0, 2.6, -4.0)
		m.ball.v = Vector3(0, 0, z + 4.0).normalized() * 24.0 + Vector3(0, -2.0, 0)
		m.pl[0].p = Vector3(-0.7, 0, z)
		for t in 3: m.step([0, 0, 0, 0])
		var due := m.pl[0].meet
		h.ok(due > 0, "nothing shown at %.2f m" % z)
		worst = mini(worst, due - m.tick)
		while m.tick < due - 1:
			m.step([0, 0, 0, 0])
			h.ok(m.pl[0].meet == due or z > 5.4, "it moved at %.2f m" % z)
	print("    settled at least %d ticks before the ball is there" % worst)

## The ball is about timing alone: it lights up at the moment from a spot a step off too.
func test_the_ball_lights_from_a_bad_spot() -> void:
	var m := MatchSim.new()
	S.setup(m, {"to": Vector3(0.7, 0, 5.2), "at": Vector3(-0.75, 0, 8.6), "pace": 12.0})
	var lit := false
	var foot := 1.0
	for k in 200:
		m.step([Inp.none(), Inp.none(), Inp.none(), Inp.none()])
		var c := m.cue(0)
		if c.y >= 1.0:
			lit = true
			foot = minf(foot, c.x)
	h.ok(lit and foot < 1.0, "lit %s at feet %.2f" % [lit, foot])

func test_mashing_spoils_a_lob() -> void:
	var q := [0, 1, 3].map(func(n: int) -> float: return strike(7.0, 10.0, 0, 4, n, Inp.LOB, 1.0, T.K.FLAT).events[0].q)
	h.ok(q[0] > T.FINE and q[1] < T.FINE and q[2] < q[1] - 0.2, "each press takes some of it: %s" % [q])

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

## Three quick presses at the net and the swing finds nothing; one is enough, and further back it still only gets worse.
func test_spamming_at_the_net_misses() -> void:
	for x: Array in [[3.0, 6, 0], [3.0, 12, 0], [3.0, 0, 1], [8.0, 6, 1]]:
		var hits := 0
		for ph: int in 12:
			var m := MatchSim.new()
			m.replays = false
			m.ph = MatchSim.Ph.RALLY; m.last_team = 1; m.last_slot = 2; m.last_kind = T.K.FLAT; m.rally = 5; m.crossed = false
			m.pl[1].on = false
			var r := Shots.solve(Vector3(0, 1.0, -8), Vector3(0.7, T.R, 9.0), 0.0, 0.0, 13.0, 0.9)
			m.ball.p = Vector3(0, 1.0, -8); m.ball.v = r[0]; m.traj += 1
			m.pl[0].p = Vector3(0, 0, x[0])
			for k in 160:
				var c := m.best_contact(0, 90)
				var on: bool = k >= ph and (k - ph) % x[1] < x[1] / 2 if x[1] > 0 else k >= 8 + ph and (c < 0 or c > T.LEAD)
				m.step([Inp.pack(Vector2.ZERO, Vector2(0, 0.7), Inp.FLAT if on else 0), 0, 0, 0])
				if m.last_team == 0 or m.ph != MatchSim.Ph.RALLY: break
			hits += int(m.last_team == 0)
		print("    %.0f m from the net, a press every %d ticks: hit %d of 12" % [x[0], x[1], hits])
		h.ok(hits > 5 if x[2] else hits == 0, "%s: %d" % [x, hits])

## More preparation is never a slower smash.
func test_a_smash_gets_faster() -> void:
	for z: float in [3.0, 5.0, 7.0]:
		var was := 0.0
		for c in 11:
			var m := MatchSim.new()
			m.ph = MatchSim.Ph.RALLY; m.last_team = 1; m.last_slot = 2; m.last_kind = T.K.LOB; m.crossed = true
			m.ball.p = Vector3(0.3, 2.6, z); m.ball.v = Vector3(0, -8, 5)
			var q := m.pl[0]
			q.p = Vector3(0, 0, z + 0.3); q.charge = c * 0.1; q.last_q = 1.0; q.az = 0.7; q.b = Inp.FLAT; q.over = true
			m._hit(0)
			h.ok(m.ball.v.length() > was - 0.15, "%.0f m, %d0%%: %.1f after %.1f" % [z, c, m.ball.v.length(), was])
			was = m.ball.v.length()
