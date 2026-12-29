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
		for az: float in [MatchSim.kick_best(p.z) / 10.0 - 0.03, MatchSim.kick_best(p.z) / 10.0 + 0.02]:
			var ys := []
			for g in [0.3, 0.55, 0.62, 0.68, 0.76, 0.84, 1.0]:
				var b := strike(p, Inp.TOP, 1.0, 0, Vector2(0.1, az), g).ball
				ys.append(snappedf(Shots.back(b.p, b.v, b.s, b.kick), 0.1))
				h.ok(b.v.length() > 20.0 if g > 0.35 else b.v.length() < 16.0, "a smash, unless it is a really bad one: %.0f m/s at %d%%" % [b.v.length(), g * 100])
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
			h.ok(ys[3] > 0.8 and ys[3] < 2.3 and ys[5] > 2.0 and ys[5] < 3.4, "a decent one comes back, higher the better: %s" % [ys])
			h.ok(ys[6] > 3.0, "a perfect one is over everybody: %s" % [ys])
	for i in 200:
		var b := strike(Vector3(-4 + 0.04 * i, 2.7, 1.5 + 0.02 * i), Inp.TOP, 1.0, 0, Vector2(sin(i * 1.7) * 0.79, 0.3 + 0.003 * i), 0.4 + 0.002 * i).ball
		h.ok(Shots.back(b.p, b.v, b.s, b.kick) < Shots.OUT, "only a great one leaves the court (%d)" % i)

func test_rulo_needs_a_good_hit() -> void:
	var why := {}
	for i in 200:
		var c: float = [1.0, 0.9, 0.8, 0.7, 0.3, 0.1, 0.0][i % 7]
		var m := strike(Vector3(-3.0 + 0.02 * i, 2.7, 2.0 + 0.01 * i), Inp.TOP, c, 0, Vector2(0.95 if i % 2 else -0.95, 0.3))
		if m.last_kind != T.K.RULO:
			continue
		var fence := false
		for k in 400:
			m.step([Inp.none(), Inp.none(), Inp.none(), Inp.none()])
			fence = fence or m.events.any(func(e: Dictionary) -> bool: return e.type == "ball" and e.hit == Ball.MESH and m.bounces == 1)
			m.events.clear()
			if m.ph != MatchSim.Ph.RALLY: break
		var good := MatchSim.quality(c, 1.0) >= T.RULO_GOOD
		h.ok((m.winner == 0) == good and fence == good, "prepared %.1f: team %d, fence %s" % [c, m.winner, fence])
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
			if absf(b.v.x) < 0.9: dead += 1
			else: zs.append(rad_to_deg(atan2(b.v.z, -b.v.x)))
		var share := dead / 3000.0
		h.ok(share > 0.06 and share < 0.11, "about 1 in 12 drops dead: %.3f" % share)
		h.ok((zs.max() - zs.min() > 50.0) == (v.x > 8.0), "only a hard ball goes wild: %.0f degrees" % (zs.max() - zs.min()))

func test_good_chiquita_is_lifted() -> void:
	for y in [0.4, 0.9, 1.2]:
		var out := []
		for c in [1.0, 0.1]:
			var m := strike(Vector3(0.3, 0.8, 7.5), Inp.TOP | Inp.TOUCH, c, 0, Vector2(0, 0.4))
			m.bounces = 0; m.crossed = true
			m.ball.p = Vector3(0, y, -3.0)
			var q := m.pl[2]
			q.charge = 0.6; q.err = 0; q.last_q = 1.0; q.ax = 0.0; q.az = 0.85; q.b = Inp.FLAT; q.over = false
			m._hit(2)
			out.append(m.ball.v.length())
		h.ok(out[0] < out[1] - 1.0 if y < 1.0 else out[0] > out[1] * 0.93, "taken at %.1f m: %s m/s" % [y, out])

## Slice does not have to lift a chiquita or a drop shot: at a normal height, slowly, where flat sends it up.
func test_slice_pushes_a_chiquita_back() -> void:
	for touch: int in [Inp.TOP, Inp.SLICE]:
		for y: float in [0.4, 0.6, 0.8]:
			var up := []
			for btn: int in [Inp.FLAT, Inp.SLICE]:
				var m := strike(Vector3(0.3, 0.8, 7.5), touch | Inp.TOUCH, 1.0, 0, Vector2(0, 0.3))
				m.bounces = 0; m.crossed = true
				m.ball.p = Vector3(0, y, -2.0)
				var q := m.pl[2]
				q.charge = 0.6; q.err = 0; q.last_q = 1.0; q.ax = 0.0; q.az = 0.7; q.b = btn; q.over = false
				m._hit(2)
				var top := 0.0
				while m.ball.step(T.DT / T.SUB) != Ball.FLOOR: top = maxf(top, m.ball.p.y)
				up.append(top)
				h.ok(m.ball.p.z > 3.0 and m.ball.p.z < 8.0, "it lands in: %.1f" % m.ball.p.z)
			h.ok(up[1] < 1.6 and up[0] > up[1] + 0.4, "met at %.1f m: flat %.2f m high, slice %.2f" % [y, up[0], up[1]])

## Green spot, a full preparation near the net: that has to be a finisher. A shorter one is worth less, and the event says how much it was.
func test_perfect_from_the_spot_is_a_great_one() -> void:
	for x in [[14, 0.45, 0.65], [28, 0.65, 0.86], [58, 0.98, 1.0]]:
		for pace in [5.0, 6.0, 7.0]:
			var o := {"to": Vector3(0.3, 0, 4.9), "from": Vector3(0, 1, -8), "pace": pace, "clr": 2.0, "at": Vector3.ZERO, "btn": Inp.TOP, "hold": x[0], "aim": Vector2(0.1, 0.68)}
			var m := MatchSim.new()
			S.setup(m, o.duplicate())
			o.at = m.smash_spot(0)[1] + Vector3(0.2, 0, 0.3)
			var e: Dictionary = S.scenario(o).hit
			h.ok(e.kind == T.K.KICK and e.perfect == (e.grade > T.FINE) and e.grade >= x[1] and e.grade <= x[2], "held %d ticks: %d%%, loaded %d%%" % [x[0], e.grade * 100, e.load * 100])

## The further back it is struck, the closer to their glass it has to land; distance alone costs nothing.
func test_kick_smash_is_judged_by_where_it_lands() -> void:
	for z in [2.0, 3.5, 5.0, 6.5, 8.0]:       # near the net, the middle, the back
		var row := []
		var best := 0.0
		var at := 0.0
		for d in [4.0, 5.0, 6.0, 6.5, 7.0, 7.5, 8.0, 8.5, 9.0]:
			var m := strike(Vector3(0.3, 2.7, z), Inp.TOP, 1.0, 0, Vector2(0.05, d / 10.0))
			var g: float = m.events[-1].grade
			var b := m.ball
			var y := Shots.back(b.p, b.v, b.s, b.kick)
			row.append("%.0f: %d%% %s" % [d * 10, g * 100, "out" if y == Shots.OUT else "%.1f m" % y])
			if g > best:
				best = g
				at = d
			h.ok((g >= T.tune.kick_cross) == (y > 0.0), "from %.1f aimed %.1f: %d%% but %.1f" % [z, d, g * 100, y])
		print("    from %.1f m, best %.1f: %s" % [z, MatchSim.kick_best(z), row])
		h.ok(best > 0.99 and absf(at - MatchSim.kick_best(z)) <= 1.0, "full marks from %.1f m" % z)
	var box: float = strike(Vector3(0.3, 2.7, 8.0), Inp.TOP, 1.0, 0, Vector2(0.05, 0.5)).events[-1].grade
	h.ok(box < 0.8, "from the back into the box is a gift at best: %.2f" % box)

## A great one aimed wide still leaves over the side.
func test_great_kick_smash_over_the_side() -> void:
	var n := {}
	for z in [2.5, 4.0, 5.5, 7.0]:
		for x in [-3.0, 0.0, 3.0]:
			for ax in [-0.75, -0.6, 0.6, 0.75]:
				var m := strike(Vector3(x, 2.7, z), Inp.TOP, 1.0, 0, Vector2(ax, MatchSim.kick_best(z) / 10.0))
				var out := 0
				for k in 300:
					m.step([Inp.none(), Inp.none(), Inp.none(), Inp.none()])
					if m.exited: out = m.exited
					if m.ph != MatchSim.Ph.RALLY: break
				n["%.1f:%d" % [z, out]] = n.get("%.1f:%d" % [z, out], 0) + 1
	print("    distance:exit (1 side, 2 back) ", n)
	h.ok(n.keys().any(func(x: String) -> bool: return x.ends_with(":1")), "over the side is still there: %s" % n)

## The fence takes far more pace than the glass, and nothing ever climbs out of the court off it.
func test_fence_is_much_softer_than_glass() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var sum := [0.0, 0.0]
	var n := 0
	for i in 4000:
		var v := Vector3(rng.randf_range(4, 24), rng.randf_range(-6, 9), rng.randf_range(-18, 18))
		var out := []
		for y in [1.0, 2.0]:                 # at |z| 7: glass up to 2 m, the fence above
			var b := Ball.new()
			b.wild = i % 2 == 0
			b.p = Vector3(4.99, y + rng.randf_range(0.1, 0.8), -7.0)
			b.v = v
			b.s = Vector3(rng.randf_range(-11, 11), 0, rng.randf_range(-11, 11))
			var e := b.step(T.DT / T.SUB)
			if e != (Ball.GLASS if y < 2.0 else Ball.MESH):
				break
			out.append(b.v.length())
			if y == 2.0:
				h.ok(b.v.length() < v.length() * 0.8 + 1.0, "%.1f m/s in, %.1f out" % [v.length(), b.v.length()])
				for k in 500:
					e = b.step(T.DT / T.SUB)
					if e == Ball.EXIT:
						h.ok(false, "over the wall off the fence, in at %s" % v)
					if e == Ball.FLOOR or e == Ball.EXIT: break
		if out.size() == 2:
			n += 1
			sum[0] += out[0]
			sum[1] += out[1]
	print("    %d pairs, off the glass %.1f m/s, off the fence %.1f" % [n, sum[0] / n, sum[1] / n])
	h.ok(n > 2000 and sum[1] < sum[0] * 0.6, "much weaker")

## The same ball into the side glass and into the back glass comes off exactly the same.
func test_side_glass_is_the_back_glass() -> void:
	for sp in [4.0, 9.0, 13.0, 17.0, 26.0]:
		var side := Ball.new()
		side.p = Vector3(4.99, 1.5, -9.0)
		side.v = Vector3(sp, -1.0, 2.0)
		var back := Ball.new()
		back.p = Vector3(0, 1.5, -9.99)
		back.v = Vector3(2.0, -1.0, -sp)
		h.ok(side.step(T.DT / T.SUB) == Ball.GLASS and back.step(T.DT / T.SUB) == Ball.GLASS, "both hit glass")
		h.ok(absf(side.v.x + back.v.z) < 0.001 and absf(side.v.y - back.v.y) < 0.001 and absf(side.v.z - back.v.x) < 0.001, "%.0f m/s: side %s, back %s" % [sp, side.v, back.v])

## The second glass in one flight takes far more than the first, a floor in between makes it fresh again.
func test_second_glass_costs_more() -> void:
	for sp in [6.0, 10.0, 16.0]:
		var out := []
		for tired in [false, true]:
			var b := Ball.new()
			b.p = Vector3(0, 1.5, -9.99)
			b.v = Vector3(2.0, 1.0, -sp)
			b.tired = tired
			h.ok(b.step(T.DT / T.SUB) == Ball.GLASS and b.tired, "glass")
			out.append(b.v.length())
			b.p.y = 0.03
			b.v.y = -2.0
			h.ok(b.step(T.DT / T.SUB) == Ball.FLOOR and not b.tired, "fresh after the floor")
		h.ok(out[1] < out[0] * (0.96 if sp < 8.0 else 0.82), "%.0f m/s in: %s out" % [sp, out])

## Aimed at the side glass it is a normal kick smash and meets the glass, aimed at the fence in front of it a rulo.
func test_rulo_only_into_the_fence() -> void:
	for x in [-2.5, 0.0, 2.0]:
		for z in [2.0, 3.5, 5.0]:
			var row := ""
			for d in [2.5, 3.0, 3.5, 4.0, 4.5, 5.0, 5.5, 6.0, 7.0]:
				var m := strike(Vector3(x, 2.7, z), Inp.TOP, 1.0, 0, Vector2(0.95, d / 10.0))
				m.ball.wild = false
				var first := 0
				for k in 300:
					var e := m.ball.step(T.DT / T.SUB)
					if e == Ball.GLASS or e == Ball.MESH or e == Ball.EXIT:
						first = e
						break
				var rulo := m.last_kind == T.K.RULO
				row += "%.1f %s%s  " % [d, "rulo" if rulo else "kick", {Ball.GLASS: ">glass", Ball.MESH: ">fence", Ball.EXIT: ">out", 0: ">none"}[first]]
				h.ok(not rulo or first == Ball.MESH, "a rulo meets the fence first")
				h.ok(d < 5.5 or not rulo, "aimed %.1f m deep it is no rulo" % d)
				h.ok(d > 2.5 or rulo, "aimed short and wide it is a rulo, from %s" % [[x, z]])
			print("    from x %.1f z %.1f: %s" % [x, z, row])

## A great kick smash met on its way up only pops up, high and slow; on its way down, or off a lesser one, it is a shot.
func test_a_rising_great_kick_only_pops_up() -> void:
	for c: Array in [[0.8, 3.0, true], [0.8, -3.0, false], [0.5, 3.0, false]]:
		var m := MatchSim.new()
		m.replays = false
		m.ph = MatchSim.Ph.RALLY; m.last_team = 1; m.last_slot = 2; m.rally = 5; m.last_kind = T.K.KICK; m.bite = c[0]; m.bounces = 1
		m.ball.p = Vector3(0.3, 1.4, 7.0); m.ball.v = Vector3(0, c[1], 6.0)
		var q := m.pl[0]
		q.p = Vector3(-0.4, 0, 7.4); q.charge = 1.0; q.last_q = 1.0; q.b = Inp.FLAT; q.az = 0.75; q.side = 1
		m._hit(0)
		var up := m.ball.v
		var apex := 0.0
		for k in 600:
			apex = maxf(apex, m.ball.p.y)
			if m.ball.step(T.DT / T.SUB) == Ball.FLOOR: break
		h.ok((q.last_k == T.K.LOB) == c[2], "bite %.1f vy %.0f: %s" % [c[0], c[1], T.K_NAME[q.last_k]])
		if c[2]:
			h.ok(apex > T.POP_UP[0] - 0.4 and apex < T.POP_UP[1] + 0.4 and up.length() < 16.0 and m.ball.p.z < -3.0, "high %.1f m, slow %.0f km/h, lands at %.1f" % [apex, up.length() * 3.6, m.ball.p.z])

## Two walls take the jump out of it: into the side glass no kick smash comes home, leaves or climbs.
func test_side_glass_keeps_it_in() -> void:
	var n := 0
	var high := 0
	var door := 0
	for g in [0.66, 0.8, 0.95, 1.0]:
		for z in [2.5, 4.0, 5.5]:
			for x in [-2.0, 0.0, 2.0]:
				for ax in [0.5, 0.65, 0.79, 0.9, 1.0]:
					for d in [5.0, 6.0, 7.0, 8.0]:
						var m := strike(Vector3(x, 2.7, z), Inp.TOP, 1.0, 0, Vector2(ax, d / 10.0), g)
						var b := m.ball
						if m.last_kind != T.K.KICK or not m.events[-1].corner:
							h.ok(m.last_kind != T.K.KICK or Shots.back(b.p, b.v, b.s, b.kick) >= 0.0 and not Shots.corner, "said so")
							continue
						n += 1
						h.ok(Shots.back(b.p, b.v, b.s, b.kick) == 0.0 and Shots.top < 5.0, "stays in: up to %.1f m" % Shots.top)
						high += int(Shots.top > T.CORNER_TOP + 0.05)
						door += int(Shots.door)
	print("    %d into the side glass, %d a little higher, %d roll out of the door" % [n, high, door])
	h.ok(n > 100 and high < n * 0.05 and door < n * 0.03, "%d into the side glass, %d high, %d door" % [n, high, door])

## The x4: from right at the net, tapped down right under you, and a great one. Nothing else leaves over the back.
func test_x4_is_tapped_down_at_the_net() -> void:
	for z in [0.7, 1.0, 1.3, 1.45, 1.6, 2.4, 4.0, 6.0]:
		for d in [0.5, 1.4, 1.8, 2.2, 2.5, 3.2, 4.4, 5.7, 7.0]:
			for g in [0.6, 0.8, 0.89, 0.9, 1.0]:
				var b := strike(Vector3(0.3, 2.7, z), Inp.TOP, 1.0, 0, Vector2(0.0, d / 10.0), g).ball
				var y := Shots.back(b.p, b.v, b.s, b.kick)
				var want: bool = z <= T.X4_FROM and d <= T.X4_DEEP and g >= T.X4_NEED
				h.ok((y == Shots.OUT) == want, "from %.1f aimed %.1f at %d%%: %.1f" % [z, d, g * 100, y])
				h.ok(not want or Shots.over_back and Shots.top > 4.2, "over the back wall: %.1f" % Shots.top)
				h.ok(z > T.X4_FROM or d > T.X4_DEEP or b.v.length() <= T.X4_TOP + 0.01, "slow enough to be seen: %.1f" % b.v.length())
	h.ok(strike(Vector3(0.3, 2.7, 1.0), Inp.TOP, 1.0, 0, Vector2(0.05, 0.16)).events[-1].grade > 0.99, "full marks right under you")

## It is a shot of its own: the numbers of the kick smash change nothing about it.
func test_x4_has_its_own_rule() -> void:
	var seen := []
	for need: float in [0.7, 0.88, 0.99]:
		T.tune.kick_finish = need
		T.tune.kick_high = need
		var all := []
		for z in [0.8, 1.2, 1.45]:
			for c in [0.6, 0.88, 0.92, 1.0]:
				for btn in [Inp.FLAT, Inp.TOP]:
					var m := strike(Vector3(0.3, 2.7, z), btn, c, 0, Vector2(0.1, 0.18))
					all.append([m.ball.v, m.ball.s, m.ball.kick, m.events[-1].grade])
		seen.append(all)
	T.tune = T.defaults()
	h.ok(seen.all(func(a: Array) -> bool: return a == seen[0]), "the same ball every time")

func test_x4_with_the_flat_button_too() -> void:
	for z in [0.8, 1.4, 1.6, 4.0]:
		for d in [1.6, 2.4, 3.2, 6.0]:
			var out := []
			for btn in [Inp.FLAT, Inp.TOP]:
				var m := strike(Vector3(0.3, 2.7, z), btn, 1.0, 0, Vector2(0.0, d / 10.0))
				out.append([m.last_kind == T.K.KICK, Shots.back(m.ball.p, m.ball.v, m.ball.s, m.ball.kick) == Shots.OUT and Shots.over_back])
			var x4: bool = z <= T.X4_FROM and d <= T.X4_DEEP
			h.ok(out[0][0] == x4 and (not x4 or out[0] == out[1]), "from %.1f aimed %.1f: %s" % [z, d, out])

## An x4 is at its best right at the net and gets worse with every step away from it.
func test_x4_wants_the_net() -> void:
	var g := []
	for z in [0.5, 1.0, 1.4, 1.6, 2.3]:
		var m := strike(Vector3(0.2, 2.7, z), Inp.TOP, 1.0, 0, Vector2(0.0, 0.16))
		g.append(m.events.back().grade)
		h.ok((Shots.back(m.ball.p, m.ball.v, m.ball.s, m.ball.kick) > 0.0 and Shots.over_back) == (z <= T.X4_FROM), "%.1f m from the net: %.2f" % [z, g[-1]])
	print("    ", g)
	h.ok(g[0] == 1.0 and g[1] == 1.0 and g[2] < 1.0 and g[3] < g[2], "%s" % [g])

## Their kick smash of quality g flies home; slot 0 stands under it at the net and lets go `err` ticks off.
## `after`: it holds on this many ticks longer still.
static func jump(g: float, err: int, side := 0.0, with := Inp.LOB, aim := 0.2, after := 0, back := 0.0) -> Dictionary:
	var m := MatchSim.new()
	m.replays = false
	m.ph = MatchSim.Ph.RALLY
	m.last_team = 0; m.last_slot = 0; m.rally = 4; m.bounces = 1; m.crossed = true; m.machine = g
	m.pl[1].on = false
	m.ball.p = Vector3(0.4, 2.7, -3.0)
	var o := m.pl[2]
	o.p = Vector3(0.4, 0, -3.3); o.charge = 1.0; o.last_q = 1.0; o.ax = 0.05; o.az = MatchSim.kick_best(3.0) / T.HALF_L; o.b = Inp.TOP; o.over = true
	m._hit(2)
	m.machine = -1.0
	var out := {"y": 0.0, "hit": false, "gone": false, "won": -1, "in": false, "spot": false, "side": 0, "door": false, "way": 0.0, "v": 0.0, "why": "", "at": 0.0, "other": "", "feet": 0.0}
	var held := false
	for k in 500:
		var js := m.jump_spot(0)
		var btn := 0
		if js[0] >= 0:
			out.spot = true
			out.y = js[2].y
			if m.pl[0].st == Pl.IDLE and not out.hit: m.pl[0].p = js[3] + Vector3(side, 0, back * signf(js[3].z))
			btn = with if m.bounces == 1 and js[0] > T.LEAD + 1 + err and js[0] < T.LEAD + 40 else 0
		if after > 0 and btn == 0 and held:
			after -= 1
			btn = with
		if held and btn == 0 and m.pl[0].st == Pl.CHARGE: out.feet = absf(m.pl[0].p.z)
		held = btn != 0
		m.step([Inp.pack(Vector2.ZERO, Vector2(aim, 0.6), btn), Inp.none(), Inp.none(), Inp.none()])
		for e in m.events:
			if e.type == "swing" and e.slot == 0 and not e.ok and out.why == "": out.why = e.why
			if e.type == "hit" and e.slot == 0 and e.kind == T.K.JUMP:
				out.hit = true
				out.side = e.side
				out.v = m.ball.v.length()
				out.at = absf(e.p.z)
				out.y = m.pl[0].hy
			elif e.type == "hit" and e.slot == 0:
				out.other = T.K_NAME[e.kind]
			elif e.type == "exit" and out.hit:
				out.gone = e.kind == 2
				out.door = e.kind == 1
				out.way = signf(e.p.x)
			elif e.type == "ball" and e.hit == Ball.FLOOR and out.hit and not out["in"]: out["in"] = Ball.inside(e.p) and e.p.z < 0.0
			elif e.type == "point": out.won = e.team
		m.events.clear()
		if m.ph != MatchSim.Ph.RALLY: break
	return out

## Perfect timing leaves over the back, worse only saves the point, too far off or too high is lost.
func test_jump_smash() -> void:
	for g in [0.7, 0.74, 0.78, 0.82, 0.85, 0.9, 0.93, 1.0]:
		var row := []
		for err in [-6, -4, -3, -2, -1, 0, 1, 2, 3, 4, 6, 10, 14]:
			var r := jump(g, err)
			row.append("%d:%s" % [err, "x4" if r.gone else ("side" if r.door else ("in" if r["in"] else ("out!" if r.hit else "-")))])
			h.ok(not r.hit or r["in"], "a touch lands in")
			if g >= T.tune.kick_high: h.ok(not r.hit, "the best ones are out of reach")
			elif r.spot and err == 0: h.ok(r.won == 0 and (r.door if r.y > T.TAP_HIGH else r.gone), "perfect is an x4, or sideways from high up: %s" % r)
			if err >= 14: h.ok(not r.hit, "far too early is a miss")
			if err in [6, 10] and r.spot and g < T.tune.kick_high: h.ok(r.hit and r["in"], "0.2 s early and less is still a touch: %d" % err)
			if err > T.JUMP_OK[0] or err < -T.JUMP_OK[1]: h.ok(not r.gone and not r.door, "only a well timed one leaves")
			elif r.spot and g < T.tune.kick_high: h.ok(r.gone or r.door, "%d off still leaves: %s" % [err, r])
		print("    %d%%, comes at %.1f m: %s" % [g * 100, jump(g, 0).y, " ".join(row)])
	for err in [-6, -5, -4]:              # 0.1 s late and less: only just, and only a touch
		var late := jump(0.78, err)
		h.ok(late.hit and late["in"] and not late.gone, "%d late is still a touch: %s" % [-err, late])
	h.ok(jump(0.78, 0).v <= T.X4_TOP + 0.01, "no faster than 75 km/h")
	for off in [-1.1, -0.7, 0.7, 1.1]:
		h.ok(jump(0.78, 0, off).gone, "near it is good enough")
	for off in [-1.8, -1.4, 1.4, 1.8]:
		for err in [-2, 0, 2]:
			var r := jump(0.78, err, off)
			h.ok(r.hit and r["in"] and not r.gone, "a leap from %.1f m saves the point and no more: %s" % [off, r])
	h.ok(not jump(0.78, 0, 2.4).hit, "nobody leaps further")
	h.ok(jump(0.78, 0, 0.35).side == -1 and jump(0.78, 0, -0.35).side == 1, "backhand and forehand")

## A mistimed swing from the right place says so: "out of reach" is only for a ball they cannot get to.
func test_a_mistimed_jump_says_why() -> void:
	var said := [jump(0.78, 16).why, jump(0.78, -6, 0.0, Inp.LOB, 0.2, 6).why, jump(0.78, 0, 2.4).why]
	h.ok(said == ["TOO EARLY", "TOO LATE", "OUT OF REACH"], str(said))

## Further back it is met over their head, and under one on its way home there is no other shot to get lucky with.
func test_jump_where_you_stand() -> void:
	for back: float in [0.0, 1.0, 1.8]:
		var r := jump(0.78, 0, 0.0, Inp.LOB, 0.2, 0, back)
		h.ok(r.hit and r["in"] and r.gone == (back == 0.0) and not r.door and absf(r.at - (T.JUMP_Z + back)) < 0.5, "from %.1f m back it is struck %.1f m from the net: %s" % [back, r.at, r])
	for err in [18, 24, 30]:
		for back: float in [0.0, 1.5]:
			var early := jump(0.78, err, 0.0, Inp.FLAT, 0.2, 0, back)
			h.ok(not early.hit and early.other == "" and early.why == "TOO EARLY", "%d ticks early, %.1f m back: %s" % [err, back, early])

## The feet decide: within 1.5 m of the net it wins, a step further back it only saves the point.
func test_a_tap_wins_only_near_the_net() -> void:
	for g: float in [0.78, 0.86]:
		for back: float in [-0.4, 0.0, 0.2, 0.5, 0.6, 0.65, 0.7, 0.8, 1.5]:      # from about 0.85 m
			var r := jump(g, 0, 0.0, Inp.FLAT, 0.4, 0, back)
			h.ok(r.hit and (r.gone or r.door) == (r.feet <= T.TAP_NEAR), "%.2f m from the net at %d%%: %s" % [r.feet, g * 100, r])
	for b: int in [Inp.FLAT, Inp.TOP, Inp.SLICE, Inp.LOB]:
		h.ok(jump(0.78, 0, 0.0, b).gone and jump(0.88, 0, 0.0, b).door, "every button does the same")

## A jump right at the net, struck: the match goes on from here.
static func tapped(x: float, y: float, aim: Vector2, rally := 4) -> MatchSim:
	var m := MatchSim.new()
	m.replays = false
	m.ph = MatchSim.Ph.RALLY
	m.last_team = 1; m.last_slot = 2; m.last_kind = T.K.KICK; m.bounces = 1; m.crossed = true; m.rally = rally
	m.ball.p = Vector3(x, y, T.JUMP_Z); m.ball.v = Vector3(0, 0, -9)
	var q := m.pl[0]
	q.jump = true; q.over = true; q.last_q = 1.0; q.b = Inp.FLAT; q.ax = aim.x; q.az = aim.y; q.p = Vector3(x, 0, 0.7); q.hx = x; q.hy = y; q.hz = T.JUMP_Z
	m._hit(0)
	return m

## Too high to hammer down it leaves over the side it is aimed at, anywhere between the doorway and the last side glass, and nobody inside touches it.
func test_sideways_tap() -> void:
	var ats := []
	var n := 4
	for x: float in [-4.6, -3.0, 0.0, 1.0, 4.6]:
		for y: float in [2.95, 3.25, T.JUMP_TOP]:
			for ax: float in [-1.0, -0.4, 0.0, 0.4, 1.0]:
				for rep in 3:
					n += 1
					var m := tapped(x, y, Vector2(ax, 0.6), n)
					var at := Vector3.ZERO
					var kind := 0
					for t in 400:
						m.pl[2].p = Vector3(m.ball.p.x + 0.5, 0, minf(m.ball.p.z, -0.5) - 0.3)      # always right there
						m.pl[2].p.x = clampf(m.pl[2].p.x, -4.5, 4.5)
						m.step([0, 0, Inp.pack(Vector2.ZERO, Vector2.ZERO, Inp.FLAT if t % 14 < 4 else 0), 0])
						for e in m.events:
							if e.type == "exit": at = e.p; kind = e.kind
							h.ok(e.type != "hit" or m.exited > 0 or e.slot != 2, "touched inside the court")
						m.events.clear()
						if m.ph != MatchSim.Ph.RALLY or kind > 0: break
					h.ok(kind == 1 and at.z < -T.DOOR and at.z > -T.HALF_L, "from %.1f, %.1f m high, aimed %.1f: kind %d at %s" % [x, y, ax, kind, at])
					h.ok(signf(at.x) == (signf(ax) if ax != 0.0 else (1.0 if x >= 0.0 else -1.0)), "over the wrong side")
					ats.append(-at.z)
	ats.sort()
	print("    leaves %.1f to %.1f m from the net, middle %.1f" % [ats[0], ats[-1], ats[ats.size() / 2]])
	h.ok(ats[0] < 3.0 and ats[-1] > 7.0 and ats[-1] < 8.2, "from the doorway to the end of the first side glass")

## Hammered down, not dropped: quick to the floor, from just over the fence to 3 m above it, and never twice as far outside.
func test_a_sideways_tap_is_quick() -> void:
	var overs := []
	for x: float in [-3.0, 0.0, 3.0]:
		var outs := []
		var pace := []
		for n in 40:
			var b := tapped(x, 3.1, Vector2(0.9, 0.6), 4 + n).ball
			pace.append(b.v.length() * 3.6)
			var bn := 0
			var down := 0.0
			var top := 0.0
			var wall := 3.0
			for i in 600:
				var e := b.step(T.DT / T.SUB)
				if bn == 1: top = maxf(top, b.p.y)
				if e == Ball.EXIT: wall = Ball.wall_h(b.p.z)
				if e == Ball.FLOOR:
					bn += 1
					if bn == 2: break
					down = i * T.DT / T.SUB
			outs.append(snappedf(absf(b.p.x) - T.half_w, 0.1))
			overs.append(top - wall)
			h.ok(down < 0.42 and top - wall < T.TAP_OVER + 0.6, "%.2f s to the floor, %.1f m high" % [down, top])
		outs.sort(); pace.sort()
		print("    from x %.0f it lands %.1f to %.1f m outside, tapped at %.0f / %.0f / %.0f km/h" % [x, outs[0], outs[-1], pace[0], pace[20], pace[-1]])
		h.ok(outs[0] > 0.5 and outs[-1] < 9.5 and outs[-1] - outs[0] > 0.5, "different every time: %s" % [outs])
	overs.sort()
	print("    climbs %.1f to %.1f m above the fence, middle %.1f" % [overs[0], overs[-1], overs[60]])
	h.ok(overs[0] < 0.8 and overs[-1] > 2.2, "low and high ones")

## Whoever is right at that door and starts at once can save some. From the back of the court nobody can.
func test_a_sideways_tap_can_be_run_after() -> void:
	var got := [0, 0]
	for j in 2:
		for x: float in [-3.0, -1.0, 1.0, 3.0]:
			for n in 9:
				var m := tapped(x, 3.2, Vector2(1.0, [0.26, 0.5, 0.95][n % 3]), 4 + n)
				var r := m.pl[2]
				for i in [1, 3]: m.pl[i].on = false
				r.p = [Vector3(4.3, 0, -1.6), Vector3(2.5, 0, -8.5)][j]
				for t in 300:
					var mv := Vector2.ZERO
					var b := 0
					if t > 12:
						var cs := m.chase_spot(2)
						var to: Vector3 = cs[1] if cs[0] >= 0 and absf(r.p.x) > T.half_w + 0.35 else Vector3(T.half_w + 0.5, 0, -1.2)
						var d := to - r.p
						if d.length() > 0.12: mv = Vector2(d.x, d.z).normalized()
						if d.length() > 1.5 and r.dash_cd == 0: b = Inp.DASH
						var k := m.best_contact(2, 90)
						if m.exited > 0 and k > T.LEAD + 1 and k < 40: b |= Inp.LOB
					m.step([0, 0, Inp.pack(mv, Vector2(0, 0.6), b), 0])
					got[j] += int(m.last_slot == 2)
					m.events.clear()
					if m.last_slot == 2 or m.ph != MatchSim.Ph.RALLY: break
	print("    saved from near the door %d of 36, from the back %d of 36" % got)
	h.ok(got[0] >= 4 and got[0] < 26 and got[1] <= 4, "sometimes: %s" % [got])

## A perfect x4 is out: neither the jump nor the smash tapped down can be touched on its way, and a rewound match still knows it.
func test_nobody_touches_an_x4() -> void:
	for way in 2:
		for x: float in [-1.5, 0.0, 1.5]:
			for at: float in [-0.8, -1.8, -2.6, -3.6]:
				var m := tapped(x, 2.6, Vector2(0, 0.6)) if way == 0 else strike(Vector3(x, 2.6, 0.7), Inp.TOP, 1.0, 0, Vector2(x / 5.0, 0.16))
				h.ok(m.sure, "it is out for sure (%d)" % way)
				var gone := 0
				for t in 300:
					m.pl[2].p = Vector3(x + 0.5, 0, at)
					m.step([0, 0, Inp.pack(Vector2.ZERO, Vector2.ZERO, Inp.FLAT if t % 8 < 4 else 0), 0])
					if t == 5:
						var c := MatchSim.new()
						c.load(m.save())
						h.ok(c.sure and c.save() == m.save(), "saved and loaded")
					for e in m.events:
						h.ok(e.type != "hit" or e.slot != 2, "touched from %.1f m" % at)
						if e.type == "exit": gone = e.kind
					m.events.clear()
					if m.ph != MatchSim.Ph.RALLY: break
				h.ok(gone == 2 and m.winner == 0, "over the back wall")

## Right at the net a drop shot goes up higher and hangs longer; from 5 m back it is as it always was.
func test_a_drop_shot_from_the_net_hangs_longer() -> void:
	for c: Array in [[1.0, 0.82, 0.90], [7.0, 1.12, 1.18]]:
		var m := strike(Vector3(0.3, 1.0, c[0]), Inp.SLICE | Inp.TOUCH, 1.0, 0, Vector2(0, 0.2))
		var t := 0.0
		while m.ball.step(T.DT / T.SUB) != Ball.FLOOR: t += T.DT / T.SUB
		h.ok(m.last_kind == T.K.DROP and t > c[1] and t < c[2] and m.ball.p.z < -1.5 and m.ball.p.z > -2.6, "from %.0f m: %.2f s in the air, lands %.1f" % [c[0], t, -m.ball.p.z])

## Only a drop shot of 95% or more may roll out through their side door.
func test_only_a_great_drop_shot_leaves_by_the_door() -> void:
	var great := 0
	for c: float in [0.75, 0.85, 0.9, 0.92, 0.94, 1.0]:
		for x: float in [-4.0, -2.0, 0.0, 2.0, 4.0]:
			for z: float in [1.0, 2.5, 4.0, 6.0]:
				for ax: float in [-1.0, -0.5, 0.5, 1.0]:
					var m := strike(Vector3(x, 1.0, z), Inp.SLICE | Inp.TOUCH, c, 0, Vector2(ax, 0.15))
					var pct := 0
					for e in m.events:
						if e.type == "hit": pct = roundi(e.pct * 100.0)
					Shots.back(m.ball.p, m.ball.v, m.ball.s, m.ball.kick)
					var door := Shots.door
					great += int(door and pct >= 95)
					h.ok(m.last_kind == T.K.DROP and (pct >= 95 or not door), "%d%% from %.0f, %.1f aimed %.1f stays in" % [pct, x, z, ax])
					h.ok(Shots.lands(m.ball.p, m.ball.v, m.ball.s).z < 0.0, "and still gets over")
	h.ok(great > 5, "great ones still leave: %d" % great)

## The touch back goes over whoever waits right at the net, however long they held or how fast they press.
func test_the_jump_save_goes_over_them() -> void:
	for y: float in [2.0, 2.3, 2.8, 3.4]:
		for oz: float in [1.0, 1.5]:
			for how in 2:
				var m := MatchSim.new()
				m.replays = false
				m.ph = MatchSim.Ph.RALLY; m.last_team = 1; m.last_slot = 2; m.last_kind = T.K.KICK; m.rally = 5; m.crossed = true; m.bounces = 1
				m.pl[1].on = false; m.pl[3].on = false
				var o := m.pl[2]
				o.p = Vector3(0.2, 0, -oz); o.st = Pl.CHARGE; o.b = Inp.FLAT; o.charge = 1.0; o.t = 60
				m.ball.p = Vector3(0, y, 0.6); m.ball.v = Vector3(0, -1, -6)
				var q := m.pl[0]
				q.p = Vector3(0, 0, 0.9); q.jump = true; q.over = true; q.last_q = 1.0; q.err = 5; q.az = 0.6; q.b = Inp.LOB
				m._hit(0)
				var hit := false
				var land := Vector3.ZERO
				for k in 140:
					var c := m.best_contact(2, 90)
					m.step([0, 0, Inp.pack(Vector2.ZERO, Vector2(0.1, 0.7), Inp.FLAT if (c < 0 or c > T.LEAD if how == 0 else k % 6 < 3) else 0), 0])
					for e in m.events:
						hit = hit or e.type == "hit" and e.slot == 2
						if e.type == "ball" and e.hit == Ball.FLOOR and land == Vector3.ZERO: land = e.p
					m.events.clear()
					if hit or land != Vector3.ZERO: break
				h.ok(not hit and Ball.inside(land) and land.z < -3.5, "met at %.1f, them %.1f m off, %s: hit %s, lands %s" % [y, oz, ["held", "hammered"][how], hit, land])

## In the air a kick smash wants the same moment as a flat one, everywhere on the court, and goes back slowly. Once it has bounced any moment will do.
func test_who_stops_a_kick_smash() -> void:
	for z: float in [1.5, 3.0, 6.5, 7.6, 9.0, 9.8]:
		for g: float in [0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0]:
			var v := Vector3(0, -2, 24)
			h.ok(MatchSim.block_ok(T.K.KICK, g, v, z, 1.0) == MatchSim.block_ok(T.K.SMASH, g, v, z, 1.0), "%.0f%% at %.1f m" % [g * 100, z])
			h.ok(MatchSim.block_ok(T.K.KICK, g, v, z, 1.0, true) == T.FREE, "after the bounce")
	for c: Array in [[0.3, 3.0, 8, true], [0.9, 3.0, 0, true], [0.9, 3.0, 1, false], [0.9, 3.0, -1, false], [0.9, 9.4, 3, true]]:
		for load: float in [0.0, 1.0]:
			var m := MatchSim.new()
			m.replays = false
			m.ph = MatchSim.Ph.RALLY; m.last_team = 1; m.last_slot = 2; m.rally = 5; m.last_kind = T.K.KICK; m.bite = c[0]
			m.ball.p = Vector3(0.7, 1.2, c[1] - 0.4); m.ball.v = Vector3(0, -3, 19)
			var q := m.pl[0]
			q.p = Vector3(0, 0, c[1]); q.charge = load; q.err = c[2]; q.last_q = 1.0; q.b = Inp.FLAT; q.az = 0.7; q.side = 1
			m._hit(0)
			var speed := m.ball.v.length()
			var over := false
			for i in 600:
				var e := m.ball.step(T.DT / T.SUB)
				if e != Ball.NONE and e != Ball.CORD:
					over = e == Ball.FLOOR and m.ball.p.z < 0.0
					break
			h.ok(over == c[3], "%d%% met %.1f m from the net, %d off, load %.0f: back %s" % [c[0] * 100, c[1], c[2], load, over])
			if c[3] and c[0] > 0.4: h.ok(speed < 16.0, "only a block: %.0f m/s" % speed)

## The jump goes by the quality, the rest is flight: straight home as high as it has earned, lower and lower on a wider line, then out over the side.
## Nothing under 93% ever flies home out of reach, nothing under 86% ever leaves.
func test_a_kick_smash_flies_as_it_must() -> void:
	for z: float in [2.8, 4.0, 5.5]:
		for g: float in [0.7, 0.8, 0.86, 0.9, 0.93, 1.0]:
			var row := []
			for i in range(-8, 9):
				var m := strike(Vector3(0, 2.7, z), Inp.TOP, 1.0, 0, Vector2(i * 0.1, MatchSim.kick_best(z) / 10.0), g)
				var y := Shots.back(m.ball.p, m.ball.v, m.ball.s, m.ball.kick) if m.last_kind == T.K.KICK else -1.0
				row.append(y)
			print("    from %.1f m, %d%%, left to right: %s" % [z, g * 100, " ".join(row.map(func(y: float) -> String: return "rulo" if y < 0.0 else ("x3" if y >= Shots.OUT else ("-" if y == 0.0 else "%.1f" % y))))])
			h.ok(row[8] > 0.8 and row[8] < 7.0, "straight it comes home")
			h.ok(row[4] < row[8] - 0.1, "to the left it comes home lower: %.1f, straight %.1f" % [row[4], row[8]])
			h.ok(row.has(Shots.OUT) == (g > 0.95) or g > MatchSim.x3_need(z) - 0.01 and g <= 0.95, "over the side takes %.3f" % MatchSim.x3_need(z))
	for i in 600:
		var g := 0.66 + 0.26 * fmod(i * 0.618, 1.0)
		var m := strike(Vector3(-3.0 + 0.01 * i, 2.7, 0.8 + fmod(i * 0.37, 6.0)), Inp.TOP, 1.0, 0, Vector2(sin(i * 1.7) * 0.78, 0.3 + 0.6 * fmod(i * 0.77, 1.0)), g)
		var y := Shots.back(m.ball.p, m.ball.v, m.ball.s, m.ball.kick)
		if m.last_kind == T.K.KICK and y < Shots.OUT:
			h.ok(y < T.JUMP_TOP, "%d%% from %.1f m aimed %.1f comes home %.1f m high" % [g * 100, m.pl[0].p.z, m.pl[0].az * 10, y])

## A little more or a little less drift every time.
func test_the_drift_is_never_the_same() -> void:
	var xs := []
	for n in 60:
		var m := MatchSim.new()
		S.setup(m, {"to": Vector3(0, 0, 5), "at": Vector3(0, 0, 8.4)})
		m.bounces = 1; m.tick = 100 + n * 7
		m.ball.p = Vector3(0, 2.7, 3.5)
		var q := m.pl[0]
		q.p = Vector3(0, 0, 3.5); q.charge = 0.8; q.last_q = 1.0; q.az = 0.6; q.b = Inp.TOP; q.over = true
		m._hit(0)
		var gone := 0
		while gone < 2 and m.ball.p.z <= 3.6 and (gone == 0 or m.ball.p.z < 0.0): gone += int(m.ball.step(T.DT / T.SUB) == Ball.FLOOR)
		xs.append(m.ball.p.x)
	xs.sort()
	print("    drifts %.1f to %.1f m to the right on its way to the net, middle %.1f" % [xs[0], xs[-1], xs[30]])
	h.ok(xs[0] > 0.2 and xs[-1] - xs[0] > 0.3 and xs[-1] < xs[30] * 1.6, "a slight range")

## A missed swing is over after 0.4 s, every quick press more makes it longer, and none of them misses by itself.
func test_a_miss_takes_time() -> void:
	for late in 2:
		var m := MatchSim.new()
		m.replays = false
		m.ph = MatchSim.Ph.RALLY; m.last_team = 1; m.last_slot = 2; m.rally = 4
		m.ball.p = Vector3(0, 30, -8)
		m.step([Inp.pack(Vector2.ZERO, Vector2.ZERO, Inp.FLAT), 0, 0, 0])
		if late: m.pl[0].mash = 2
		var n := 0
		for i in 80:
			m.step([0, 0, 0, 0])
			n += 1
			if m.pl[0].st == Pl.IDLE: break
		h.ok(absi(n - (24 + late * 10)) <= 1, "ready again after %d ticks" % n)

## Everybody is right handed: off their back glass it drifts to the hitter's right, from both ends, and hardly bends before.
func test_kick_smash_drifts_right() -> void:
	for z: float in [1.0, -1.0]:
		for ax: float in [-0.3, 0.0, 0.3]:
			var m := MatchSim.new()
			S.setup(m, {"to": Vector3(0, 0, 5), "at": Vector3(0, 0, 8.4)})
			var i := 0 if z > 0.0 else 2
			m.last_team = 1 - i / 2; m.bounces = 1
			m.ball.p = Vector3(0, 2.7, 3.0 * z)
			var q := m.pl[i]
			q.p = Vector3(0, 0, 3.0 * z); q.charge = 0.9; q.last_q = 1.0; q.ax = ax; q.az = 0.65; q.b = Inp.TOP; q.over = true
			m._hit(i)
			var b := m.ball
			var way := Vector2(b.v.x, b.v.z).normalized()
			var bend := 0.0
			var slope := way.x / absf(way.y)
			for t in 600:
				var e := b.step(T.DT / T.SUB)
				if e == Ball.GLASS: break
				if e != Ball.FLOOR and b.kick != 0.0: bend = maxf(bend, absf(Vector2(b.p.x, b.p.z - 3.0 * z).cross(way)))
			h.ok(b.v.x * z / absf(b.v.z) > slope * z + 0.02, "off the glass to the right: %.2f after %.2f" % [b.v.x * z / absf(b.v.z), slope * z])
			h.ok(bend < 0.3, "straight before: %.2f m" % bend)

## A flat smash may come back over the net, but only just.
func test_a_flat_smash_comes_back_low() -> void:
	var n := 0
	for c: float in [0.5, 0.8, 1.0]:
		for z: float in [1.5, 2.5, 3.5, 5.0]:
			for ax: float in [-0.5, 0.0, 0.5]:
				for az: float in [0.3, 0.45, 0.6, 0.75]:
					var m := strike(Vector3(0.3, 2.7, z), Inp.FLAT, c, 0, Vector2(ax, az))
					if m.last_kind != T.K.SMASH: continue
					var y := Shots.back(m.ball.p, m.ball.v, m.ball.s, m.ball.kick)
					n += int(y > 0.0)
					h.ok(y <= T.NET_MID + T.FLAT_OVER + 0.01, "%.2f m high" % y)
	h.ok(n > 0, "some do")

## Any tap stops a bajada, but it only floats back.
func test_a_tap_blocks_a_bajada() -> void:
	for err: int in [-3, 0, 5, 10]:
		for sp: float in [22.0, 27.0, 32.0]:
			var m := MatchSim.new()
			m.replays = false
			m.ph = MatchSim.Ph.RALLY; m.last_team = 1; m.last_slot = 2; m.rally = 5; m.last_kind = T.K.BAJADA; m.bite = 1.0
			m.ball.p = Vector3(0.7, 1.2, 2.2); m.ball.v = Vector3(0, -1, sp)
			var q := m.pl[0]
			q.p = Vector3(0, 0, 2.6); q.err = err; q.last_q = 1.0; q.b = Inp.FLAT; q.az = 0.7; q.side = 1
			m._hit(0)
			var v := m.ball.v.length()
			for t in 600:
				if m.ball.step(T.DT / T.SUB) == Ball.FLOOR: break
			h.ok(m.last_kind == T.K.BLOCK and m.ball.p.z < -1.0 and v < 15.5, "%s, %.0f m/s, lands %.1f" % [T.K_NAME[m.last_kind], v, m.ball.p.z])

## How high and how deep a pop-up goes nobody can tell.
func test_a_pop_up_is_a_lottery() -> void:
	var tops := []
	var deep := []
	for n in 60:
		var m := MatchSim.new()
		m.replays = false; m.tick = 500 + n * 37
		m.ph = MatchSim.Ph.RALLY; m.last_team = 1; m.last_slot = 2; m.rally = 5 + n % 7; m.last_kind = T.K.KICK; m.bite = 0.8; m.bounces = 1
		m.ball.p = Vector3(0.3, 1.0 + 0.1 * (n % 8), 5.0 + n % 5); m.ball.v = Vector3(0, 3, 6)
		var q := m.pl[0]
		q.p = Vector3(-0.4, 0, m.ball.p.z + 0.4); q.charge = 0.4 + 0.12 * (n % 6); q.last_q = 1.0; q.b = Inp.FLAT; q.az = 0.75; q.side = 1
		m._hit(0)
		var top := 0.0
		while m.ball.step(T.DT / T.SUB) != Ball.FLOOR: top = maxf(top, m.ball.p.y)
		tops.append(top); deep.append(-m.ball.p.z)
	tops.sort(); deep.sort()
	print("    %.1f to %.1f m high, lands %.1f to %.1f m deep" % [tops[0], tops[-1], deep[0], deep[-1]])
	h.ok(tops[0] > 3.2 and tops[0] < 4.2 and tops[-1] > 5.8 and tops[-1] < 6.8, "any height")
	h.ok(deep[0] > 3.0 and deep[0] < 4.5 and deep[-1] > 7.0 and deep[-1] < 8.5, "any depth")

## Pushed at without preparation it ends in the net, whoever does it and wherever they stand.
func test_a_pop_up_wants_preparation() -> void:
	for n in 40:
		var m := MatchSim.new()
		m.replays = false; m.tick = 500 + n * 37
		m.ph = MatchSim.Ph.RALLY; m.last_team = 1; m.last_slot = 2; m.rally = 5; m.last_kind = T.K.KICK; m.bite = 0.8; m.bounces = 1
		m.ball.p = Vector3(-2.0 + 0.1 * n, 0.8 + 0.15 * (n % 9), 2.0 + n % 7); m.ball.v = Vector3(0, 3, 6)
		var q := m.pl[0]
		q.p = m.ball.p * Vector3(1, 0, 1) + Vector3(-0.7, 0, 0.4); q.charge = [0.0, 0.2, 0.39, 0.41, 1.0][n % 5]; q.last_q = 1.0; q.b = [Inp.FLAT, Inp.LOB, Inp.SLICE][n % 3]; q.az = 0.75; q.side = 1
		m._hit(0)
		var e := Ball.NONE
		while e not in [Ball.NET, Ball.CORD, Ball.FLOOR]: e = m.ball.step(T.DT / T.SUB)
		h.ok((e == Ball.FLOOR and m.ball.p.z < 0.0) == (q.charge >= T.POP_PREP), "%d%% from %.0f m: %d at %.1f" % [q.charge * 100, m.pl[0].p.z, e, m.ball.p.z])

## A flat smash climbs higher than it did by its bounce alone.
func test_a_flat_smash_bounces_up() -> void:
	var tops := []
	for z: float in [1.5, 2.5, 3.5, 5.0]:
		for az: float in [0.3, 0.45, 0.6, 0.75, 0.9]:
			var m := strike(Vector3(0.2, 2.7, z), Inp.FLAT, 1.0, 0, Vector2(0.1, az))
			if m.last_kind != T.K.SMASH: continue
			Shots.back(m.ball.p, m.ball.v, m.ball.s, m.ball.kick)
			tops.append(Shots.top)
	tops.sort()
	print("    a full one climbs %.1f m in the middle, %.1f at most" % [tops[tops.size() / 2], tops[-1]])
	h.ok(tops[tops.size() / 2] > 2.4 and tops[-1] < 6.5, "%s" % [tops])

## Inside its zones a smash is worth all it has, outside less and less; it lands where it was aimed.
func test_kick_smash_zones() -> void:
	h.ok(is_equal_approx(T.tune.kick_finish, 0.88) and is_equal_approx(T.tune.kick_high, 0.925), "it asks for 88% and 93%")
	for i in 5:
		var d := 1.0 + 2.0 * i
		for wide: float in [0.0, 1.0]:
			var z: Array = (T.ZONES_SIDE if wide > 0.5 else T.ZONES_HOME)[i]
			h.ok(MatchSim.zone_loss(d, z[1], wide) == 0.0 and MatchSim.zone_loss(d, minf(z[2], 9.3), wide) == 0.0, "nothing lost in the zone from %.0f m" % d)
			h.ok(is_equal_approx(MatchSim.zone_loss(d, z[0], wide), T.ZONE_LOSS) and MatchSim.zone_loss(d, z[0] - 1.0, wide) > T.ZONE_LOSS, "too short from %.0f m" % d)
		var mid: float = minf((T.ZONES_HOME[i][1] + T.ZONES_HOME[i][2]) * 0.5, 9.0)
		for c: Array in [[mid, 0.6, 0.0, 0.1], [mid, 0.7, 0.8, 2.6], [mid, 1.0, T.JUMP_TOP, 7.0], [9.25, 1.0, T.JUMP_TOP if i == 4 else 2.0, 7.0 if i == 4 else T.JUMP_TOP]]:      # in front of the glass it only goes over everybody from the back, where that is the zone
			var m := strike(Vector3(0, 2.7, d), Inp.TOP, 1.0, 0, Vector2(0, c[0] / 10.0), c[1])
			var y := Shots.back(m.ball.p, m.ball.v, m.ball.s, m.ball.kick)
			h.ok(y >= c[2] and y <= c[3], "%.0f%% from %.0f m to %.1f comes home %.1f m high" % [c[1] * 100, d, c[0], y])
			h.ok(absf(-Shots.lands(m.ball.p, m.ball.v, m.ball.s).z - c[0]) < 0.25, "and lands where it was aimed")
		var low := strike(Vector3(0, 2.7, d), Inp.TOP, 1.0, 0, Vector2(0, mid / 10.0), 0.92)
		h.ok(Shots.back(low.ball.p, low.ball.v, low.ball.s, low.ball.kick) < T.JUMP_TOP, "92%% from %.0f m can still be reached" % d)
		var dep: float = minf((T.ZONES_SIDE[i][1] + T.ZONES_SIDE[i][2]) * 0.5, 9.0)
		var need := MatchSim.x3_need(d)
		h.ok(is_equal_approx(need, [0.88, 0.89, 0.91, 0.93, 0.96][i]), "the x3 takes %.0f%% from %.0f m" % [need * 100, d])
		for dir: float in [-1.0, 1.0]:
			var out := [0, 0]
			for g in 2:
				for xg: float in [2.5, 2.9, 3.3, 3.7]:
					var m := strike(Vector3(-2.0 * dir, 2.7, d), Inp.TOP, 1.0, 0, Vector2(lerpf(-2.0, xg, (d + dep) / (d + 10.0)) * dir / (T.half_w * 0.93), dep / 10.0), need + [-0.01, 0.01][g])
					out[g] += int(Shots.back(m.ball.p, m.ball.v, m.ball.s, m.ball.kick) >= Shots.OUT)
			h.ok(out[0] == 0 and out[1] > 0, "across the court from %.0f m: %s" % [d, out])

## The areas the bots aim at are true: a perfect smash into one comes home over everybody, or leaves over that side. Both ends of the court.
func test_kick_smash_areas_are_true() -> void:
	var good := [0, 0, 0]
	var all := [0, 0, 0]
	for i in 700:
		var d := 1.0 + 8.0 * fmod(i * 0.618, 1.0)
		var x := -3.8 + 7.6 * fmod(i * 0.381, 1.0)
		var z := 1.0 if i % 2 == 0 else -1.0
		var n := i % 3
		var a: Rect2 = MatchSim.kick_areas(d, x)[n]
		if a.size.x <= 0.0: continue
		var to := a.position + a.size * Vector2(fmod(i * 0.71, 1.0), fmod(i * 0.29, 1.0))
		var m := MatchSim.new()
		S.setup(m, {"to": Vector3(0, 0, 5), "at": Vector3(0, 0, 8.4)})
		m.bounces = 1
		m.tick += i
		m.ball.p = Vector3(x * z, 2.7, d * z)
		var who := 0 if z > 0.0 else 2
		var q := m.pl[who]
		q.p = Vector3(x * z, 0, (d + 0.3) * z); q.charge = 1.0; q.err = 0; q.last_q = 1.0; q.ax = to.x * z / (T.half_w * 0.93); q.az = to.y / T.HALF_L; q.b = Inp.TOP; q.over = true
		m._hit(who)
		var y := Shots.back(m.ball.p, m.ball.v, m.ball.s, m.ball.kick)
		all[n] += 1
		good[n] += int(y > T.JUMP_TOP and y < Shots.OUT if n == 0 else y >= Shots.OUT and not Shots.over_back)
		h.ok(m.events[-1].cost <= 0.07, "it costs next to nothing there: %.3f from %.1f, %s" % [m.events[-1].cost, d, to])
	print("    home, left, right: %s of %s" % [good, all])
	for n in 3:
		h.ok(good[n] > all[n] * 0.94 and all[n] > 40, "%d of %d" % [good[n], all[n]])
	h.ok(MatchSim.kick_areas(2.0, 0.0)[0].get_center().y < MatchSim.kick_areas(7.0, 0.0)[0].get_center().y, "further back they are deeper")

## The heat map tells the truth: the quality it shows is the one the smash gets, where it is bright a perfect one wins that way, where it is dark it does not. Both ends of the court.
func test_kick_smash_heat_map_is_true() -> void:
	var bright := [0, 0]
	var dark := [0, 0]
	for i in 1500:
		var d := 1.0 + 8.0 * fmod(i * 0.61803, 1.0)
		var x := -4.0 + 8.0 * fmod(i * 0.75488, 1.0)
		var to := Vector2(-4.5 + 9.0 * fmod(i * 0.56984, 1.0), 4.2 + 5.0 * fmod(i * 0.43016, 1.0))
		var z := 1.0 if i % 2 == 0 else -1.0
		var m := MatchSim.new()
		S.setup(m, {"to": Vector3(0, 0, 5), "at": Vector3(0, 0, 8.4)})
		m.bounces = 1
		m.tick += i
		m.ball.p = Vector3(x * z, 2.7, d * z)
		var who := 0 if z > 0.0 else 2
		var q := m.pl[who]
		q.p = Vector3(x * z, 0, (d + 0.3) * z); q.charge = 1.0; q.err = 0; q.last_q = 1.0; q.ax = to.x * z / (T.half_w * 0.93); q.az = to.y / T.HALF_L; q.b = Inp.TOP; q.over = true
		if MatchSim.rulo_depth(m.ball.p, z, Vector2(q.ax, q.az)) > 0.0: continue
		m._hit(who)
		var says := MatchSim.kick_keeps(d, x, to)
		h.ok(absf(m.events[-1].grade - says[0]) < 0.002, "from %.1f, %.1f to %s it keeps %.3f, the map says %.3f" % [d, x, to, m.events[-1].grade, says[0]])
		var y := Shots.back(m.ball.p, m.ball.v, m.ball.s, m.ball.kick)
		var real := 1 if y >= Shots.OUT and not Shots.over_back else 0 if y > T.JUMP_TOP and y < Shots.OUT else -1
		if says[1] >= 0:
			bright[0] += int(real == says[1])
			bright[1] += 1
		else:
			dark[0] += int(real < 0)
			dark[1] += 1
	print("    bright %s, dark %s" % [bright, dark])
	h.ok(bright[1] > 250 and bright[0] > bright[1] * 0.92, "bright is a win")
	h.ok(dark[1] > 250 and dark[0] > dark[1] * 0.94, "dark is none")
