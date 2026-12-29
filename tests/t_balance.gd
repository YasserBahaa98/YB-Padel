extends RefCounted
## Fair-play rules from real matches: what a shot may and may not do, over thousands of contacts.
var h
const FAST := 35.0         # a full smash as it reaches the net player

## Follows a struck ball until its second bounce, the way out, or the way back.
static func fly(b: Ball) -> Dictionary:
	var sg := signf(b.p.z)
	var bn := 0
	var r := {"apex": b.p.y, "in": false, "escaped": false, "post": 0.0, "off_glass": 0.0}
	for k in 900:
		var e := b.step(T.DT / T.SUB)
		if e == Ball.EXIT:
			r.escaped = bn > 0 and absf(b.p.z) > T.DOOR
			return r
		if bn == 0:
			r.apex = maxf(r.apex, b.p.y)
		else:
			r.post = maxf(r.post, b.p.y)
			if r.off_glass > 0.0:
				r.off_glass += T.DT / T.SUB
			elif e == Ball.GLASS:
				r.off_glass = 0.001
			if b.p.z * sg > 0.0:
				r.escaped = true
				return r
		if e == Ball.FLOOR:
			bn += 1
			if bn == 1:
				r["in"] = Ball.inside(b.p) and b.p.z * sg < 0.0
			if bn == 2 or not r["in"]:
				return r
		elif bn == 0 and e in [Ball.GLASS, Ball.MESH, Ball.NET]:
			return r
	return r

## Slot 0 strikes a ball at p, `err` ticks off, with charge c.
static func hit(p: Vector3, btn: int, c: float, err: int, aim: Vector2, incoming := 10.0, foot := 1.0, bounces := 1, wild := true, theirs := T.K.FLAT) -> Dictionary:
	var m := MatchSim.new()
	m.ph = MatchSim.Ph.RALLY
	m.last_team = 1
	m.last_slot = 2
	m.rally = 5
	m.last_kind = theirs
	m.bite = 1.0
	m.bounces = bounces
	m.ball.p = p
	m.ball.v = Vector3(0, 0, incoming)
	var q := m.pl[0]
	q.p = Vector3(p.x - 0.7, 0, p.z + 0.4)
	q.charge = c; q.err = err; q.last_q = foot; q.ax = aim.x; q.az = aim.y; q.b = btn; q.side = 1
	q.over = p.y > T.OVER_MIN
	m._hit(0)
	m.ball.wild = wild
	var r := fly(m.ball)
	r.kind = m.last_kind
	return r

func test_nothing_comes_back_or_flies_high_by_accident() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var top := 0.0
	var bad := []
	var good_in := 0
	var good := 0
	for i in 3000:
		var err := rng.randi_range(-7, 8)
		var c: float = [0.0, 0.0, 0.3, 0.6, 1.0][rng.randi() % 5]
		var p := Vector3(rng.randf_range(-4.2, 4.2), rng.randf_range(0.2, 1.8), rng.randf_range(1.0, 9.7))
		var r := hit(p, [Inp.FLAT, Inp.TOP, Inp.SLICE][i % 3], c, err, Vector2(rng.randf_range(-1, 1), rng.randf()), rng.randf_range(5, 20), rng.randf())
		top = maxf(top, r.apex)
		if r.escaped:
			bad.append([p, c, err])
		if absi(err) <= T.PERFECT:
			good += 1
			good_in += int(r["in"])
	h.ok(bad.is_empty(), "ground shots that came back over the net or left the cage: %s" % [bad])
	h.ok(top < 3.6, "a flat, topspin or slice never becomes a lob: %.1f m" % top)
	h.ok(good_in > good * 0.95, "well-timed shots go in: %d of %d" % [good_in, good])

func test_only_a_decent_kick_smash_escapes_from_the_back() -> void:
	var n := {}
	for btn: int in [Inp.FLAT, Inp.TOP, Inp.SLICE]:
		for z: float in [4.0, 7.0, 8.5]:
			for c: float in [0.0, 0.5, 1.0]:
				for err: int in [0, 2, 4, 7, -4]:
					for ax: float in [-0.6, 0.0, 0.6]:
						for az: float in [0.3, 0.6, 0.9]:
							var r := hit(Vector3(0.3, 2.6, z), btn, c, err, Vector2(ax, az), 10.0, 1.0, 0, false)      # without the luck of the fence
							if r.escaped:
								var ok: bool = btn == Inp.TOP and MatchSim.quality(c, 1.0, MatchSim.edge(err + T.LEAD)) - MatchSim.aim_loss(minf(0.0, az * T.HALF_L - MatchSim.kick_best(z))) >= T.tune.kick_cross or btn == Inp.FLAT and c == 1.0 and z < T.KICK_FROM
								n[ok] = n.get(ok, 0) + 1
	h.ok(n.get(true, 0) > 10, "a decent kick smash can: %s" % n)
	h.ok(n.get(false, 0) == 0, "nothing else can: %s" % n)

func test_kick_smash_jumps_higher_than_flat() -> void:
	for z: float in [2.5, 5.5, 8.5]:
		for c: float in [0.0, 0.5, 1.0]:
			for az: float in [0.5, 0.6, 0.9]:
				var p := Vector3(0.3, 2.6, z)
				var k := hit(p, Inp.TOP, c, 0, Vector2(0.1, az), 10.0, 1.0, 0)
				var f := hit(p, Inp.FLAT, c, 0, Vector2(0.1, az), 10.0, 1.0, 0)
				h.ok(k.post > f.post + 0.2, "z %.1f charge %.1f aim %.1f: kick %.1f, flat %.1f" % [z, c, az, k.post, f.post])

func test_a_tap_does_not_tame_a_smash() -> void:
	var p := Vector3(0.3, 1.2, 2.5)
	var aim := Vector2(0.2, 0.8)
	h.ok(hit(p, Inp.FLAT, 0.0, 0, aim, 15.0, 1.0, 0).apex < 1.7, "a normal ball is blocked low")
	var r := hit(p, Inp.FLAT, 0.0, 0, aim, FAST, 1.0, 0, true, T.K.SMASH)
	h.ok(r["in"] and r.apex > 2.2, "a perfect tap only pops a smash up: %s" % r)
	for err: int in [5, -5]:
		h.ok(not hit(p, Inp.FLAT, 0.0, err, aim, FAST, 1.0, 0, true, T.K.SMASH)["in"], "an off-beat tap loses it (%d)" % err)
	var v := hit(p, Inp.FLAT, 1.0, 0, aim, FAST, 1.0, 0, true, T.K.SMASH)
	h.ok(v["in"] and v.apex > 2.0, "and a loaded one is no more than a block either: %s" % v)
	for touch: int in [Inp.TOP, Inp.SLICE]:
		for c: float in [0.0, 1.0]:
			var s := hit(p, touch | Inp.TOUCH, c, 0, Vector2(0.2, 0.3), FAST, 1.0, 0, true, T.K.SMASH)
			h.ok(s["in"] and s.apex > 1.4, "nor does a chiquita or drop shot: %s" % s)
		var v2 := [23.0, 19.0].map(func(sp: float) -> float: return hit(p, touch | Inp.TOUCH, 0.4, 0, Vector2(0.2, 0.3), sp, 1.0, 0, true, T.K.VIBORA).apex)
		h.ok(v2[0] > v2[1] + 0.3, "nor a hard vibora, a slow one stays easy: %s" % [v2])

## A badly hit smash is there to be punished, not to hand over a free rocket.
func test_a_volley_off_a_sitter_is_slower() -> void:
	for c: float in [0.3, 1.0]:
		var v := [0.2, 0.6].map(func(bite: float) -> float:
			var m := MatchSim.new()
			m.ph = MatchSim.Ph.RALLY; m.last_team = 1; m.last_slot = 2; m.rally = 5; m.last_kind = T.K.SMASH; m.bite = bite
			m.ball.p = Vector3(0.3, 1.4, 3.0); m.ball.v = Vector3(0, -2, 13)
			var q := m.pl[0]
			q.p = Vector3(-0.4, 0, 3.4); q.charge = c; q.last_q = 1.0; q.b = Inp.FLAT; q.az = 0.75; q.side = 1
			m._hit(0)
			return m.ball.v.length())
		var share: float = v[0] / v[1]
		h.ok(absf(share - lerpf(T.SITTER_VOLLEY[0], T.SITTER_VOLLEY[1], c)) < 0.04, "prepared %.1f: %.2f of the pace" % [c, share])

## Only a good vibora is a fast one: a barely prepared one must not make them float for no reason.
func test_only_a_good_vibora_is_fast() -> void:
	var sp := []
	for c: float in [0.55, 0.75, 1.0]:
		var m := MatchSim.new()
		m.ph = MatchSim.Ph.RALLY; m.last_team = 1; m.last_slot = 2; m.rally = 5
		m.ball.p = Vector3(0.3, 2.65, 3.0); m.ball.v = Vector3(0, -2, 6)
		var q := m.pl[0]
		q.p = Vector3(0, 0, 3.3); q.charge = c; q.last_q = 1.0; q.b = Inp.SLICE; q.over = true; q.az = 0.8
		m._hit(0)
		sp.append(m.ball.v.length() * 3.6)
	h.ok(sp[0] < 82.0 and sp[1] < 95.0 and sp[2] > 103.0, "%s km/h" % [sp])

func test_bandeja_can_be_dug_off_the_glass() -> void:
	for az: float in [0.6, 0.8, 0.9]:
		var r := hit(Vector3(0.3, 2.6, 4.0), Inp.SLICE, 0.2, 0, Vector2(0.1, az), 8.0, 1.0, 0)
		h.ok(r.kind == T.K.BANDEJA and r.off_glass > 0.38, "aim %.1f: %.2f s off the glass" % [az, r.off_glass])

func test_own_fence_after_the_ball_came_back() -> void:
	var m := MatchSim.new()
	m.replays = false
	m.ph = MatchSim.Ph.RALLY
	m.last_team = 0
	m.bounces = 1
	m.crossed = false
	m.ball.p = Vector3(4.8, 1.5, 3.0)
	m.ball.v = Vector3(9, 1, 2)
	for k in 200:
		m.step([Inp.none(), Inp.none(), Inp.none(), Inp.none()])
		for e in m.events:
			if e.type == "point":
				h.ok(e.team == 0 and e.why == MatchSim.Why.BACK, "the smash still wins: %s" % e)
				return
	h.ok(false, "no point")

func test_bots_lob_to_move_them_not_from_up_close() -> void:
	h.ok(Bot.lob_share(3.0, 1.0, 1.0) == 0.0 and Bot.lob_share(9.0, 0.0, 0.5) < 0.35 and Bot.lob_share(9.0, 1.0, 1.0) < 0.65, "lob share")
