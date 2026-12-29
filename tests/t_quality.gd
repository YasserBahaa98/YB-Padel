extends RefCounted
## What makes a shot good: preparation first, feet second, and how the ball comes. No timing, no dice.
var h
const S := preload("res://tests/t_shots.gd")
const B := preload("res://tests/t_balance.gd")

static func strike(p: Vector3, v: Vector3, c: float, foot: float, btn := Inp.FLAT, walled := false) -> Dictionary:
	var m := MatchSim.new()
	S.setup(m, {"to": Vector3(0, 0, 5), "at": Vector3(p.x - 0.7, 0, p.z + 0.4)})
	m.ball.p = p; m.ball.v = v; m.bounces = 1 if walled else 0; m.walled = walled; m.crossed = true
	var q := m.pl[0]
	q.charge = c; q.last_q = foot; q.b = btn; q.az = 0.7; q.over = p.y > T.OVER_MIN
	m._hit(0)
	var e: Dictionary = m.events.filter(func(x: Dictionary) -> bool: return x.type == "hit")[0]
	e.kmh = m.ball.v.length() * 3.6
	return e

func test_preparation_counts_most() -> void:
	var last := 0.0
	for c in [0.0, 0.25, 0.5, 0.75, 1.0]:
		var e := strike(Vector3(0.7, 0.9, 8.0), Vector3(0, 0, 9), maxf(c, 0.01), 1.0)
		h.ok(e.q > last, "longer is better")
		last = e.q
	h.ok(is_equal_approx(last, 1.0) and MatchSim.quality(0.0, 1.0) < MatchSim.quality(1.0, 0.0) - 0.1, "and it counts more than the feet")
	h.ok(absf(MatchSim.quality(1.0, 0.8) - 0.8) < 0.01, "a small step off costs a fifth")
	h.ok(MatchSim.quality(1.0, T.FOOT_OK) < 0.601 and MatchSim.quality(1.0, 0.0) > 0.5, "a bad spot leaves 60% at most")
	h.ok(MatchSim.placed(T.FOOT_OK + 0.001) - MatchSim.placed(T.FOOT_OK) < 0.01, "and there is no sudden step")

## The same perfect volley into the corner comes down somewhere else every time, but never out. Aimed anywhere else it is exact.
func test_corner_is_loose() -> void:
	for aim: Vector2 in [Vector2(1.0, 1.0), Vector2(-1.0, 1.0), Vector2(0.3, 1.0), Vector2(1.0, 0.6)]:
		var lo := Vector2(99, 99); var hi := -lo
		for n in 60:
			var m := MatchSim.new()
			S.setup(m, {"to": Vector3(0, 0, 5), "at": Vector3(0, 0, 2.8)})
			m.tick += n * 13
			m.ball.p = Vector3(0.7, 1.25, 2.5); m.ball.v = Vector3(0, -0.5, 13); m.bounces = 0; m.last_team = 1; m.last_kind = T.K.FLAT; m.crossed = true
			var q := m.pl[0]
			q.charge = 1.0; q.last_q = 1.0; q.err = 0; q.b = Inp.FLAT; q.ax = aim.x; q.az = aim.y
			m._hit(0)
			var e := 0
			while e == 0: e = m.ball.step(T.DT / T.SUB)
			h.ok(e == Ball.FLOOR, "never out")
			lo = lo.min(Vector2(m.ball.p.x, m.ball.p.z)); hi = hi.max(Vector2(m.ball.p.x, m.ball.p.z))
		var d := hi - lo
		if absf(aim.x) == 1.0 and aim.y == 1.0:
			h.ok(d.x > 0.25 and d.y > 0.25 and d.x < 0.6 and d.y < 0.6, "loose in the corner: %s" % d)
		else:
			h.ok(d.x < 0.15 and d.y < 0.15, "exact elsewhere: %s" % d)

## Waiting with the racket up is allowed, but it is their hit that starts the clock, at once.
func test_it_counts_from_their_hit() -> void:
	var got := []
	for early in [30, 0]:
		var m := MatchSim.new()
		S.setup(m, {"to": Vector3(0.7, 0, 5.2), "at": Vector3(0, 0, 8.6)})
		m.last_team = 0
		for k in early: m.step([Inp.pack(Vector2.ZERO, Vector2.ZERO, Inp.FLAT), 0, 0, 0])
		h.ok(m.pl[0].charge == 0.0, "nothing before it")
		m.last_team = 1; m.pt = 0
		for k in 12: m.step([Inp.pack(Vector2.ZERO, Vector2.ZERO, Inp.FLAT), 0, 0, 0])
		got.append(m.pl[0].charge)
	print("    12 ticks after their hit: %.2f for one who waited, %.2f for one who pressed then" % got)
	h.ok(got[0] > 0.25 and got[0] < 0.4 and got[1] < got[0], "%s" % [got])

## A dash with the racket up takes a flat 40% of a full preparation, also from a full arc, and it fills up again from there.
func test_a_dash_costs_its_share() -> void:
	for hold in [30, 48, 80]:
		var m := MatchSim.new()
		S.setup(m, {"to": Vector3(0.7, 0, 5.2), "at": Vector3(0, 0, 8.6)})
		m.last_team = 1; m.pt = 0; m.ball.v = Vector3(0, 0.1, 0.01); m.ball.p = Vector3(3, 90, 5)
		var q := m.pl[0]
		for k in hold: m.step([Inp.pack(Vector2.ZERO, Vector2.ZERO, Inp.FLAT), 0, 0, 0])
		var was := q.charge
		m.step([Inp.pack(Vector2(1, 0), Vector2.ZERO, Inp.FLAT | Inp.DASH), 0, 0, 0])
		m.step([Inp.pack(Vector2.ZERO, Vector2.ZERO, Inp.FLAT), 0, 0, 0])
		h.ok(absf(maxf(was - T.DASH_COST, 0.0) - q.charge) < 0.06, "after %d ticks from %.2f to %.2f" % [hold, was, q.charge])
		var low := q.charge
		for k in 12: m.step([Inp.pack(Vector2.ZERO, Vector2.ZERO, Inp.FLAT), 0, 0, 0])
		h.ok(q.charge > minf(low + 0.1, 0.95), "and it fills again: %.2f" % q.charge)

func test_it_fills_a_little_slower_towards_the_end() -> void:
	h.ok(MatchSim.fill(0.0) == 0.0 and MatchSim.fill(1.0) == 1.0, "from empty to full")
	var last := 1.0
	for i in 10:
		var step := MatchSim.fill(0.1 * (i + 1)) - MatchSim.fill(0.1 * i)
		h.ok(step < last and step > 0.07, "slower and slower, but never slow: %.3f" % step)
		last = step
		h.ok(absf(MatchSim.filled(MatchSim.fill(0.1 * i)) - 0.1 * i) < 0.001, "and back")

func test_quick_at_the_net() -> void:
	var net := MatchSim.prep_time(T.K.VOLLEY, Vector3(0, 1, -3), Vector3(0, 0, 20), Vector3(0, 0, 3))
	h.ok(net <= T.QUICK_T, "a volley between net players: %d ticks" % net)
	for x: Array in [[T.K.SMASH, 3.0], [T.K.VIBORA, 3.0], [T.K.FLAT, 9.2]]:
		h.ok(MatchSim.prep_time(x[0], Vector3(0, 1, -3), Vector3(0, 0, 20), Vector3(0, 0, x[1])) == T.CHARGE_T, "but not for %s" % T.K_NAME[x[0]])

## A slow ball between chest and head asks for it. A low or a fast one does not.
func test_height_and_direction() -> void:
	var up := strike(Vector3(0.7, 1.7, 3.0), Vector3(0, -1, 10), 1.0, 1.0)
	var low := strike(Vector3(0.7, 0.35, 3.0), Vector3(0, -1, 10), 1.0, 1.0)
	var fast := strike(Vector3(0.7, 1.7, 3.0), Vector3(0, -1, 24), 1.0, 1.0)
	print("    volley at head height %.0f km/h, at the feet %.0f, a fast one at head height %.0f" % [up.kmh, low.kmh, fast.kmh])
	h.ok(up.kmh > low.kmh * 1.2 and up.kmh > 95.0, "head height is a chance")
	var poor := strike(Vector3(0.7, 1.6, 3.0), Vector3(0, -1, 10), 0.05, 0.3)
	h.ok(poor.kmh < up.kmh * 0.7, "if you are ready for it: %.0f" % poor.kmh)
	var glass := strike(Vector3(0.7, 1.93, 7.5), Vector3(0, -1, -7), 1.0, 1.0, Inp.FLAT, true)
	var drive := strike(Vector3(0.7, 0.9, 7.5), Vector3(0, -1, 7), 1.0, 1.0)
	print("    off the glass at head height %s %.0f km/h, a drive %.0f" % [T.K_NAME[glass.kind], glass.kmh, drive.kmh])
	h.ok(glass.kind == T.K.BAJADA and glass.kmh > 100.0, "a lob off the back glass is a bajada")

## A badly hit smash that comes at chest height goes back as a volley, with interest.
func test_a_poor_smash_is_punished() -> void:
	var out := []
	for x: Array in [[0.3, 1.0, 1.0], [0.3, 0.5, 0.5], [0.45, 1.0, 1.0], [0.45, 1.0, 1.0, 0]]:
		var m := MatchSim.new()
		S.setup(m, {"to": Vector3(0, 0, 5), "at": Vector3(0, 0, 3.4), "fk": T.K.SMASH})
		m.bite = x[0]; m.crossed = true
		m.ball.p = Vector3(0.7, 1.4, 3.0); m.ball.v = Vector3(0, -2, 14 if x[0] < 0.35 else 24)
		var q := m.pl[0]
		q.charge = x[1]; q.last_q = x[2]; q.err = 12 if x.size() == 3 else 0; q.b = Inp.FLAT; q.az = 0.8
		m._hit(0)
		out.append(-1.0 if m.events.any(func(e: Dictionary) -> bool: return e.type == "hit" and e.beaten) else m.ball.v.length() * 3.6)
	print("    a poor smash goes back at %.0f km/h, half prepared %.0f; a mediocre one off the moment: %.0f, on it: %.0f" % out)
	h.ok(out[0] > 80.0 and out[1] > 50.0 and out[1] < out[0] and out[2] < 0.0 and out[3] > 0.0 and out[3] < 60.0, "only a really poor one, anything better is blocked: %s" % [out])

## A slow ball that floats in just over the head is no stretched smash: a step later it is a volley at head height.
func test_a_floating_ball_is_a_volley() -> void:
	for to in [4.6, 5.0, 5.2, 5.6]:
		var r := S.scenario({"at": Vector3(0, 0, 2.7), "from": Vector3(0.4, 1, -8), "to": Vector3(0.75, 0, to), "pace": 10.5, "clr": 0.45, "btn": Inp.FLAT, "hold": 60})
		print("    lands at %.1f: %s at %.2f m, feet %.2f, %.0f km/h" % [to, T.K_NAME[r.hit.kind], r.hit.p.y, r.hit.foot, r.hit.power * 3.6])
		h.ok(r.hit.foot > 0.5, "well met")

## Against a hard attack a perfect drive from the back is slower, the lob is not. Off the glass at the chest it is not either.
func test_defending() -> void:
	var out := func(press: float, y: float, z: float, glass: bool, btn := Inp.FLAT) -> float:
		var m := MatchSim.new()
		m.ph = MatchSim.Ph.RALLY; m.last_team = 1; m.last_slot = 2; m.last_kind = T.K.VIBORA; m.bite = 0.9; m.rally = 4
		m.bounces = 1; m.walled = glass; m.attack = press
		m.ball.p = Vector3(0.3, y, z); m.ball.v = Vector3(0, -1, -8 if glass else 8)
		var q := m.pl[0]
		q.p = Vector3(0.3, 0, z); q.charge = 1.0; q.last_q = 1.0; q.az = 0.8; q.b = btn
		m._hit(0)
		return m.events[-1].power * 3.6
	var row := ""
	for y: float in [0.2, 0.3, 0.45, 0.7, 1.0, 1.25, 1.5]:
		row += "%.2f m: %.0f to %.0f  " % [y, out.call(0.0, y, 8.0, true), out.call(1.0, y, 8.0, true)]
	print("    off the glass, km/h: ", row)
	for y: float in [0.45, 0.7, 1.0]:
		h.ok(absf(out.call(1.0, y, 8.0, true) / out.call(0.0, y, 8.0, true) - (1.0 - T.PRESSED)) < 0.01, "15% slower")
	h.ok(absf(out.call(1.0, 1.5, 8.0, true) - out.call(0.0, 1.5, 8.0, true)) < 0.1, "up at the chest it is not")
	h.ok(absf(out.call(1.0, 0.7, 4.0, false) - out.call(0.0, 0.7, 4.0, false)) < 0.1, "nor at the net")
	h.ok(out.call(0.0, 0.2, 8.0, true) < 0.87 * out.call(0.0, 0.4, 8.0, true), "almost on the floor it is only scooped up")
	for y: float in [0.2, 0.7]:
		h.ok(absf(out.call(1.0, y, 8.0, true, Inp.LOB) - out.call(0.0, y, 8.0, true, Inp.LOB)) < 0.1, "a lob loses nothing")
	h.ok(MatchSim.pressing(24.0, 3.0) == 1.0 and MatchSim.pressing(17.0, 3.0) == 0.0 and MatchSim.pressing(28.0, 8.0) == 0.0, "only a hard ball from the net is an attack")

## After a bounce a ball at head height is no smash, a waited-out lob gives no pace, and only a bajada stays hard.
func test_after_the_bounce() -> void:
	for btn: int in [Inp.FLAT, Inp.TOP]:
		for x: Array in [[2.1, 1, false, [T.K.FLAT]], [2.5, 1, false, [T.K.SMASH, T.K.KICK]], [2.1, 0, false, [T.K.SMASH, T.K.KICK]], [2.1, 1, true, [T.K.BAJADA]], [1.8, 1, true, [T.K.BAJADA]], [1.7, 1, true, [T.K.FLAT]]]:
			var m := MatchSim.new()
			S.setup(m, {"to": Vector3(0, 0, 5), "at": Vector3(0, 0, 8)})
			m.ball.p = Vector3(0.3, x[0], 8.0); m.bounces = x[1]; m.walled = x[2]
			var q := m.pl[0]
			q.charge = 1.0; q.last_q = 1.0; q.b = btn; q.az = 0.8; q.over = x[0] > T.OVER_MIN
			h.ok(m.shot_kind(q, 0, false) in x[3], "%.1f m, bounced %d, glass %s" % x.slice(0, 3))
	var v := []
	for bite: float in [0.0, 0.5, 1.0]:
		for walled: bool in [false, true]:
			var m := MatchSim.new()
			S.setup(m, {"to": Vector3(0, 0, 5), "at": Vector3(0, 0, 8)})
			m.ball.p = Vector3(0.3, 1.93 if walled else 1.4, 8.0); m.ball.v = Vector3(0, 0, -2); m.bounces = 1; m.walled = walled; m.last_kind = T.K.LOB; m.bite = bite
			var q := m.pl[0]
			q.charge = 1.0; q.last_q = 1.0; q.b = Inp.FLAT; q.az = 0.8
			m._hit(0)
			v.append(m.ball.v.length())
	h.ok(v[0] > v[2] and v[2] > v[4] and v[1] > v[4] * 1.2 and absf(v[1] - v[5]) < 0.5, "drives slower the better the lob, bajadas not: %s" % [v])

## A smash gets its pace from the backswing.
func test_backswing() -> void:
	var v := [0.0, 0.5, 1.0].map(func(c: float) -> float: return strike(Vector3(0.3, 2.6, 5.0), Vector3(0, -2, 8), c, 1.0).kmh)
	h.ok(v[0] < 65.0 and v[1] > v[0] + 15.0 and v[2] > 115.0, "%s" % [v])

## An easy ball at the net gives a volley its extra only as far as it is prepared; and from 60% of a preparation on it is a vibora.
func test_an_easy_volley_is_prepared() -> void:
	var v := []
	for x: Array in [[Inp.FLAT, 0.02, 1.7], [Inp.FLAT, 1.0, 1.7], [Inp.SLICE, 0.59, 2.6], [Inp.SLICE, 0.6, 2.6]]:
		var m := MatchSim.new()
		m.ph = MatchSim.Ph.RALLY; m.last_team = 1; m.last_slot = 2; m.last_kind = T.K.SLICE; m.rally = 4; m.crossed = true
		m.ball.p = Vector3(0.6, x[2], 2.5); m.ball.v = Vector3(0, -2, 9)
		var q := m.pl[0]
		q.p = Vector3(0, 0, 2.9); q.charge = x[1]; q.last_q = 1.0; q.az = 0.7; q.b = x[0]; q.over = x[2] > T.OVER_MIN
		m._hit(0)
		v.append([m.ball.v.length() * 3.6, m.last_kind])
	h.ok(v[0][0] < 74.0 and v[1][0] > 108.0, "volleys %s" % [v])
	h.ok(v[2][1] == T.K.BANDEJA and v[3][1] == T.K.VIBORA and v[3][0] > v[2][0] + 6.0, "bandeja, vibora %s" % [v])
