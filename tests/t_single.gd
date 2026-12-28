extends RefCounted
## The 6 m wide singles court.
var h

func _play(narrow: bool, seed_: int, skill: float) -> Array:
	var m := MatchSim.new(true, 3, 1, narrow)
	m.replays = false
	m.traj = seed_
	var shots := 0
	var points := 0
	var bad := 0
	var aces := 0
	var exits := 0
	while m.ph != MatchSim.Ph.OVER and m.tick < 60 * 60 * 45:
		m.step([Bot.think(m, 0, skill), Inp.none(), Bot.think(m, 2, skill), Inp.none()])
		for e in m.events:
			if e.type == "hit": shots += 1
			if e.type == "point":
				points += 1
				exits += int(m.exited > 0)
				aces += int(m.rally <= 1)
		m.events.clear()
		for i: int in [0, 2]:
			var q := m.pl[i]
			var x := absf(q.p.x)
			if m.ph == MatchSim.Ph.RALLY and x > T.half_w - T.P_RADIUS + 0.01 and x < T.half_w + T.P_RADIUS - 0.01 and absf(q.p.z) > T.DOOR and absf(q.p.z) < T.HALF_L:
				bad += 1
	h.ok(m.ph == MatchSim.Ph.OVER, "it ends: games %s after %d min" % [m.games, m.tick / 3600])
	h.ok(bad == 0, "nobody stands in the wall: %d ticks" % bad)
	return [shots, points, aces, exits, m.tick / 3600]

func test_bots_full() -> void:
	_bots(false, [Bot.SKILL[1]])

func test_bots_narrow() -> void:
	_bots(true, [Bot.SKILL[0], Bot.SKILL[2]])

func _bots(narrow: bool, skills: Array) -> void:
	for skill: float in skills:
		var a := _play(narrow, 900, skill)
		print("    %s skill %.2f: %d points, avg rally %.1f, no return %d, left the court %d, %d min" % ["singles court" if narrow else "full court   ", skill, a[1], float(a[0]) / a[1], a[2], a[3], a[4]])

func test_width_follows_the_match() -> void:
	var a := MatchSim.new(true, 3, 1, true)
	h.ok(T.half_w == 3.0, "singles court is 6 m wide")
	var s := a.save()
	h.ok(absf(a.pl[0].p.x) < 2.6 and absf(a.pl[2].p.x) < 2.6, "both start inside it")
	var b := MatchSim.new(false, 3, 1, true)
	h.ok(T.half_w == 5.0 and not b.narrow, "doubles is always on the full court")
	b.load(s)
	h.ok(T.half_w == 3.0 and b.narrow and b.duel, "a loaded state brings its court along")
	MatchSim.new()
	h.ok(T.half_w == 5.0, "the next match resets it")

func test_the_side_wall_stands_at_3_m() -> void:
	MatchSim.new(true, 3, 1, true)
	var b := Ball.new()
	b.p = Vector3(1, 1, 7); b.v = Vector3(8, 1, 0)
	var top := 0.0
	for i in 40:
		b.step(T.DT / T.SUB)
		top = maxf(top, b.p.x)
	h.ok(top < 3.0 and b.v.x < 0.0, "off the glass at %.2f" % top)
	MatchSim.new()
