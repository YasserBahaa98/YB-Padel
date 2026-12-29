extends RefCounted
## Standing right, the honest ring, and the run around the outside.
var h
const S := preload("res://tests/t_shots.gd")
const B := preload("res://tests/t_balance.gd")

static func still() -> Array:
	return [Inp.none(), Inp.none(), Inp.none(), Inp.none()]

## Whatever the ring shows at release is what the shot gets, at any depth, off the glass, standing or running.
func test_ring_and_hit_agree() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var hits := [0, 0]
	var bad := 0
	var worst := ""
	for n in 500:
		var m := MatchSim.new()
		S.setup(m, {"to": Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(4.5, 8.0)), "at": Vector3(rng.randf_range(-1.2, 1.2), 0, rng.randf_range(5.5, 9.2)), "pace": rng.randf_range(10, 18)})
		var glass := n % 2 == 0
		var off := rng.randi_range(-4, 4)
		var mv := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) if n % 4 > 1 else Vector2.ZERO
		var shown := 99
		var hold := false
		for k in 260:
			var best := m.best_contact(0, 90)
			var q := m.pl[0]
			var btn := 0
			if q.st in [Pl.IDLE, Pl.CHARGE] and shown == 99:
				if (m.walled or not glass) and best >= 0 and best <= T.LEAD + 14 + off:
					hold = true
				if hold:
					if best >= 0 and best - 1 <= T.LEAD + off and q.st == Pl.CHARGE:
						shown = best - 1 - T.LEAD
					else:
						btn = Inp.TOP
			m.step([Inp.pack(mv if shown == 99 else Vector2.ZERO, Vector2(0, 0.7), btn), 0, 0, 0].map(func(x: int) -> int: return x if x else Inp.none()))
			if shown != 99:
				if q.hit_at > 0:
					hits[int(glass)] += 1
					if absi(q.err - shown) > 1:
						bad += 1
						worst = "glass %s shown %d got %d" % [glass, shown, q.err]
				break
			if m.ph != MatchSim.Ph.RALLY:
				break
	print("    %d on the way in, %d off the glass, %d disagree" % [hits[0], hits[1], bad])
	h.ok(hits[0] > 100 and hits[1] > 60, "enough contacts %s" % [hits])
	h.ok(bad <= (hits[0] + hits[1]) / 50, "the ring told the truth: %d did not, %s" % [bad, worst])

## The same ball and the same timing, from further and further away.
func test_bad_feet_bad_shot() -> void:
	var speed := []
	var foot := []
	for off in [0.0, 0.4, 0.8, 1.1, 1.5]:
		var r := S.scenario({"to": Vector3(0.7, 0, 5.2), "at": Vector3(-off, 0, 8.6), "pace": 12.0, "btn": Inp.FLAT, "hold": 34})
		speed.append(r.hit.power if r.hit else 0.0)
		foot.append(r.hit.foot if r.hit else -1.0)
		h.ok(not r.hit or not r.hit.perfect or off < 0.6, "no perfect from %.1f m off" % off)
	print("    power %s\n    feet  %s" % [speed, foot])
	h.ok(foot[0] > 0.9 and speed[0] > 20.0, "standing right is rewarded")
	h.ok(speed[3] < speed[0] * 0.88 and speed[3] > speed[0] * 0.6, "reaching costs a little")
	h.ok(foot[4] < 0.0, "too far is a miss, nobody is pulled to the ball")

## The smash marker is the perfect place, and standing too far back, even on the landing spot, costs power, not the ball.
func test_smash_spot() -> void:
	for pace in [5.0, 6.0, 7.5]:      # the slower, the higher it comes down
		for btn in [Inp.TOP, Inp.FLAT, Inp.SLICE]:
			var o := {"to": Vector3(0.3, 0, 4.9), "from": Vector3(0, 1, -8), "pace": pace, "clr": 2.0, "at": Vector3.ZERO, "btn": btn, "hold": 34}
			var m := MatchSim.new()
			S.setup(m, o)
			var spot: Vector3 = m.smash_spot(0)[1]
			var feet := []
			for back in [0.0, 0.5, 1.0, 4.9 - spot.z]:
				o.at = spot + Vector3(0, 0, back)
				var r := S.scenario(o)
				h.ok(r.hit and r.hit.over, "%.1f m behind it is still an overhead (pace %.1f): %s" % [back, pace, r.hit])
				feet.append(snappedf(r.hit.foot, 0.01) if r.hit else -1.0)
			print("    pace %.1f, landing spot %.1f m behind: feet %s" % [pace, 4.9 - spot.z, feet])
			h.ok(feet[0] > 0.95, "the marker is the perfect place: %s" % [feet])
			h.ok(feet[3] >= 0.0 and (4.9 - spot.z < 1.2 or feet[3] < T.FOOT_OK), "too far back is weaker, but no miss: %s" % [feet])

func test_charging_slows() -> void:
	var gone := []
	for btn in [0, Inp.FLAT]:
		var m := MatchSim.new()
		S.setup(m, {"to": Vector3(0, 0, 6), "at": Vector3(-3, 0, 6), "pace": 7.0, "clr": 3.0})
		for k in 40:
			m.step([Inp.pack(Vector2.RIGHT, Vector2(0, 0.7), btn), Inp.none(), Inp.none(), Inp.none()])
		gone.append(m.pl[0].p.x + 3.0)
	h.ok(gone[1] < gone[0] * 0.6, "charging is slower: %s" % [gone])

## Outside, round to their half, never through their doors, and home again through the own one.
func test_round_the_outside() -> void:
	var m := MatchSim.new()
	m.ph = MatchSim.Ph.POINT
	var q := m.pl[0]
	q.p = Vector3(4, 0, 1)
	var walk := func(to: Vector3) -> bool:
		for k in 500:
			var d := to - q.p
			if d.length() < 0.2:
				return true
			m.pt = 0
			m.step([Inp.pack(Vector2(d.x, d.z) * 3.0, Vector2.ZERO, 0), Inp.none(), Inp.none(), Inp.none()])
			if absf(q.p.x) < T.half_w - 0.1 and q.p.z < 0.3 and q.p.z > -T.HALF_L:
				h.ok(false, "got into their court at %s" % q.p)
				return false
		return false
	h.ok(walk.call(Vector3(6.5, 0, 1)), "out")
	h.ok(walk.call(Vector3(6.5, 0, -6)), "their half")
	h.ok(not walk.call(Vector3(2, 0, -1)), "their door is shut")
	h.ok(walk.call(Vector3(7, 0, -11.5)), "corner")
	h.ok(walk.call(Vector3(0, 0, -11.5)), "behind their glass")
	h.ok(walk.call(Vector3(7, 0, -11.5)) and walk.call(Vector3(6.5, 0, 1)) and walk.call(Vector3(3, 0, 1)), "home")

## A ball that left over their side of the fence can be lobbed back in from there.
func test_save_from_their_half() -> void:
	for at in [Vector3(8.0, 1.0, -3.5), Vector3(7.2, 1.0, -6.0), Vector3(-9.0, 1.0, -5.0)]:
		for b in [Inp.LOB, Inp.FLAT]:
			var m := MatchSim.new()
			S.setup(m, {"to": Vector3(0, 0, 5), "at": Vector3.ZERO})
			m.bounces = 1
			m.crossed = false
			m.exited = 1
			m.ball.p = at + Vector3(0, 0.6, 0.6)
			m.ball.v = Vector3(0, 0.5, -1.5)
			m.ball.s = Vector3.ZERO
			m.pl[0].p = Vector3(at.x - T.LAT, 0, at.z + T.FWD)
			var hit := false
			var inside := false
			for k in 240:
				var best := m.best_contact(0, 60)
				m.step([Inp.pack(Vector2.ZERO, Vector2(0, 0.7), b if not hit and (best < 0 or best > T.LEAD) else 0), Inp.none(), Inp.none(), Inp.none()])
				for e in m.events:
					if e.type == "hit":
						hit = true
						h.ok(e.kind == T.K.SAVE, "an exit save")
					elif e.type == "ball" and hit and e.hit == Ball.FLOOR and not inside:
						inside = Ball.inside(e.p) and e.p.z < 0.0
						break
				m.events.clear()
				if inside or m.ph != MatchSim.Ph.RALLY:
					break
			h.ok(hit and inside and m.bounces == 1, "back in from %s with %d" % [at, b])

## Whoever waits where the ball comes down, give or take a step, always gets a racket on it.
func test_no_lottery_under_a_high_ball() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var tally := {}
	var missed := []
	for n in 400:
		var to := Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(3.5, 7.5))
		var o := {"to": to, "from": Vector3(rng.randf_range(-3, 3), 1, rng.randf_range(-9, -5)), "pace": rng.randf_range(5.0, 9.0), "clr": rng.randf_range(1.8, 4.0), "btn": [Inp.TOP, Inp.FLAT, Inp.SLICE][n % 3],
			"hold": 24, "off": rng.randi_range(-3, 3), "at": to + Vector3(rng.randf_range(-0.6, 0.4), 0, rng.randf_range(-1.6, 0.3))}
		var m := MatchSim.new()
		S.setup(m, o.duplicate())
		if m.smash_spot(0)[0] < 0:
			continue
		var gap: Vector3 = m.smash_spot(0)[1] - o.at
		var r := S.scenario(o)
		var what: String = "missed" if not r.hit else ("overhead" if r.hit.over else "lower")
		tally[what] = tally.get(what, 0) + 1
		if what != "overhead":
			missed.append([what, snappedf(gap.x, 0.1), snappedf(gap.z, 0.1), snappedf(o.pace, 0.1), snappedf(o.clr, 0.1), o.off])
	print("    %s\n    %s" % [tally, missed.slice(0, 14)])
	h.ok(tally.get("missed", 0) == 0, "no swing at a high ball misses: %s" % tally)
	h.ok(missed.all(func(x: Array) -> bool: return Vector2(x[1], x[2]).length() > 1.4), "only a ball well out of reach drops into a lower shot: %s" % [missed])

## Aiming at the net from their half goes by where the feet are; a ball that is not past the net yet is dropped just over it.
func test_net_aim_goes_by_the_player() -> void:
	for x in [[-0.8, -1.2, true], [-0.3, 0.1, true], [0.4, -0.3, false]]:
		var m := MatchSim.new()
		S.setup(m, {"to": Vector3(0, 0, 5), "at": Vector3.ZERO})
		m.bounces = 1
		m.exited = 1
		m.ball.p = Vector3(6.9, 0.9, x[1])
		m.ball.v = Vector3.ZERO
		var q := m.pl[0]
		q.p = Vector3(6.2, 0, x[0]); q.charge = 1.0; q.err = 0; q.last_q = 1.0; q.ax = 0.4; q.az = 0.02; q.b = Inp.FLAT
		h.ok(MatchSim.net_kill(q.p, 1.0, Vector2(0.4, 0.02)) == x[2], "feet at %.1f" % x[0])
		m._hit(0)
		for k in 200:
			m.step([Inp.none(), Inp.none(), Inp.none(), Inp.none()])
			if m.ph != MatchSim.Ph.RALLY: break
		h.ok(m.winner == 0, "feet at %.1f, ball at %.1f wins the point: %s" % [x[0], x[1], MatchSim.WHY_TXT[m.why]])

## Balls on their way out, and players anywhere near the fence on both sides of it: no racket ever goes through it.
func test_no_shot_through_the_fence() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var hits := 0
	var bad := []
	for n in 1500:
		var m := MatchSim.new()
		var out := n % 2 == 0
		S.setup(m, {"to": Vector3(0, 0, 5), "at": Vector3(rng.randf_range(5.4, 6.4) if out else rng.randf_range(3.6, 4.6), 0, rng.randf_range(0.6, 8.0))})
		m.bounces = 1
		m.crossed = true
		m.exited = int(rng.randf() < 0.7)
		m.ball.p = Vector3(rng.randf_range(5.1, 6.4) if m.exited else rng.randf_range(3.6, 4.9), rng.randf_range(0.8, 2.2), m.pl[0].p.z + rng.randf_range(-1.6, 0.6))
		m.ball.v = Vector3(rng.randf_range(-1, 1), rng.randf_range(0, 3), rng.randf_range(-2, 2))
		m.traj += 1
		for k in 40:
			m.step([Inp.pack(Vector2.ZERO, Vector2(0, 0.7), Inp.FLAT if k < 8 else 0), Inp.none(), Inp.none(), Inp.none()])
			for e in m.events:
				if e.type == "hit":
					hits += 1
					var a := m.pl[0].p
					if (absf(a.x) < 5.0) != (absf(e.p.x) < 5.0) and absf(lerpf(a.z, e.p.z, (5.0 - a.x) / (e.p.x - a.x))) > T.DOOR:
						bad.append([a, e.p])
			m.events.clear()
			if m.last_team == 0 or m.ph != MatchSim.Ph.RALLY: break
	print("    %d hits, %d through the fence" % [hits, bad.size()])
	h.ok(hits > 150 and bad.is_empty(), "through the fence: %s" % [bad.slice(0, 3)])

## Lit footprints mean perfect footwork, wherever on them you stand.
func test_lit_is_perfect() -> void:
	var n := 0
	for i in 40:
		var o := {"to": Vector3(0.3, 0, 4.9), "from": Vector3(0, 1, -8), "pace": 5.0 + 0.06 * i, "clr": 2.0, "at": Vector3.ZERO, "btn": Inp.TOP, "hold": 34}
		var m := MatchSim.new()
		S.setup(m, o)
		var sp: Vector3 = m.smash_spot(0)[1]
		o.at = sp + Vector3(cos(i), 0, sin(i)) * (T.LIT - 0.02)
		var r := S.scenario(o)
		n += int(r.hit != null and not r.hit.is_empty() and r.hit.foot == 1.0)
	h.ok(n == 40, "%d of 40" % n)

## Green footprints and perfect footwork are the same thing, under every lob and from every side of them.
func test_green_feet_are_perfect_feet() -> void:
	var green := 0
	var dull := 0
	var wrong := []
	for i in 180:
		var m := MatchSim.new()
		S.setup(m, {"to": Vector3(0.3, 0, 4.6 + (i % 3) * 1.4), "from": Vector3(0, 1, -8), "pace": 6.0 + (i % 3) * 0.6, "clr": 3.0, "at": Vector3(0, 0, 3), "fk": T.K.LOB, "kick": T.LOB_BOUNCE})
		m.traj += 1
		var a := i * 0.7
		var d := 0.9 * fmod(i * 0.618, 1.0)
		m.pl[0].p = m.smash_spot(0)[1] + Vector3(sin(a), 0, cos(a)) * d
		var was := false
		for t in 160:
			var best := m.best_contact(0, 90)
			var hold := m.pl[0].hit_at == 0 and (best > T.LEAD or best < 0)
			if m.pl[0].hit_at == 0: was = m.well_placed(0)
			m.step([Inp.pack(Vector2.ZERO, Vector2(0, 0.62), [Inp.TOP, Inp.FLAT, Inp.SLICE][i / 3 % 3] if hold else 0), 0, 0, 0])
			var hit: Array = m.events.filter(func(e: Dictionary) -> bool: return e.type == "hit" and e.slot == 0)
			m.events.clear()
			if not hit.is_empty():
				green += int(was)
				dull += int(not was)
				if was != (hit[0].foot >= 0.995): wrong.append([snappedf(d, 0.01), was, snappedf(hit[0].foot, 0.001)])
				break
	print("    %d green, %d not, wrong: %s" % [green, dull, wrong])
	h.ok(green > 60 and dull > 40 and wrong.size() <= 2, "the light and the score say the same")

## The light posts bend out of the way: above the fence there is only air.
func test_nothing_above_the_fence() -> void:
	for i in 40:
		var b := Ball.new()
		b.p = Vector3(4.6 if i % 2 else -4.6, 3.6 + i * 0.05, 6.0 if i % 4 < 2 else -6.0)
		b.v = Vector3(12.0 * signf(b.p.x), 0, 0)
		var out := false
		for k in 12:
			var e := b.step(T.DT / T.SUB)
			out = out or e == Ball.EXIT
			h.ok(e != Ball.MESH and e != Ball.GLASS, "nothing in the way")
		h.ok(out, "it leaves")
