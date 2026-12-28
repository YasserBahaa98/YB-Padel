extends RefCounted
var h

static func play(m: MatchSim, max_ticks: int, skills := [0.75, 0.75, 0.75, 0.75], log := {}) -> int:
	var t := 0
	while m.ph != MatchSim.Ph.OVER and t < max_ticks:
		var inp := []
		for i in 4:
			inp.append(Bot.think(m, i, skills[i]))
		m.step(inp)
		t += 1
		for e in m.events:
			if e.type == "hit":
				log["k%d" % e.kind] = log.get("k%d" % e.kind, 0) + 1
			elif e.type == "point":
				log["points"] = log.get("points", 0) + 1
				log["shots"] = log.get("shots", 0) + e.rally
				log["max"] = maxi(log.get("max", 0), e.rally)
				log["why%d" % e.why] = log.get("why%d" % e.why, 0) + 1
			elif e.type == "exit" and e.smash:
				log["exit%d" % e.kind] = log.get("exit%d" % e.kind, 0) + 1
		m.events.clear()
	return t

func test_bots_quick() -> void:
	bots(6)

func test_bots_100() -> void:
	bots(100)

func bots(n: int) -> void:
	var log := {}
	var ticks := 0
	var done := 0
	for g in n:
		var m := MatchSim.new(g % 4 == 3, 3, 1)
		m.replays = false
		m.traj = g * 1000
		var t := play(m, 60 * 60 * 40, [0.6 + 0.1 * (g % 4), 0.7, 0.9 - 0.1 * (g % 3), 0.75], log)
		ticks += t
		if m.ph == MatchSim.Ph.OVER and m.sets.max() == 1:
			done += 1
		else:
			h.ok(false, "match %d stuck: ph %d games %s" % [g, m.ph, m.games])
	h.ok(done == n, "%d of %d matches finished" % [done, n])
	var mix := ""
	for k in T.K_NAME.size():
		mix += "%s %d  " % [T.K_NAME[k], log.get("k%d" % k, 0)]
	var ends := ""
	for k in MatchSim.WHY_TXT.size():
		if log.get("why%d" % k, 0):
			ends += "%s %d  " % [MatchSim.WHY_TXT[k], log["why%d" % k]]
	print("    %d matches, %d points, avg rally %.1f, longest %d, %.0f min simulated" % [n, log.points, float(log.shots) / log.points, log.max, ticks / 3600.0])
	print("    shots: ", mix)
	print("    ends:  ", ends, " x3 %d x4 %d" % [log.get("exit1", 0), log.get("exit2", 0)])

func test_save_load_replays_identically() -> void:
	var a := MatchSim.new()
	play(a, 1500)
	var snap := a.save()
	h.ok(snap.size() == MatchSim.SIZE, "state size %d" % snap.size())
	var b := MatchSim.new()
	b.load(snap)
	play(a, 2500)
	play(b, 2500)
	h.ok(a.save() == b.save(), "resimulated state must be bit-identical")

## Each level beats the one below, and even the best ones finish their matches.
func test_levels_hard() -> void:
	levels([1, 0])

func test_levels_insane() -> void:
	levels([2, 1])

func test_levels_mirror() -> void:
	levels([2, 2])

func levels(lv: Array) -> void:
	var won := 0
	var pts := [0, 0]
	var log := {}
	for g in 4:
		var m := MatchSim.new(g == 3, 3, 1)
		m.replays = false
		m.traj = 5000 + g * 1000
		var a: float = Bot.SKILL[lv[0]]
		var b: float = Bot.SKILL[lv[1]]
		var flip := g % 2 == 1
		play(m, 60 * 60 * 45, [b, b, a, a] if flip else [a, a, b, b], log)
		h.ok(m.ph == MatchSim.Ph.OVER, "a match ends: games %s after %d min" % [m.games, m.tick / 3600])
		won += int(m.winner == int(flip))
		for i in 4:
			pts[int((i > 1) != flip)] += m.pl[i].winners
	var ends := ""
	for k in MatchSim.WHY_TXT.size():
		if log.get("why%d" % k, 0): ends += "%s %d  " % [MatchSim.WHY_TXT[k], log["why%d" % k]]
	print("    %s v %s: %d of 4 matches, winners %s, avg rally %.1f, longest %d | %s" % [Bot.LEVELS[lv[0]], Bot.LEVELS[lv[1]], won, pts, float(log.shots) / log.points, log.max, ends])
	h.ok(lv[0] == lv[1] or won >= 3, "%s beats %s" % [Bot.LEVELS[lv[0]], Bot.LEVELS[lv[1]]])

## A pair never fights over a ball: exactly one of them has it, and each stays on the side they began the point on.
func test_bots_keep_to_their_side() -> void:
	var m := MatchSim.new(false, 3, 1)
	m.replays = false
	var wrong := 0
	var n := 0
	var both := 0
	for t in 9000:
		if m.ph == MatchSim.Ph.RALLY and m.rally > 2:
			for i in 4:
				n += 1
				wrong += int(m.pl[i].p.x * signf(m.spot(i).x) < -0.8)
			var tm := 1 - m.last_team
			both += int(Bot._mine(m, tm * 2) == Bot._mine(m, tm * 2 + 1))
		play(m, 1, [0.87, 0.87, 0.87, 0.87])
	h.ok(both == 0 and n > 1000, "one of the two, always")
	h.ok(float(wrong) / n < 0.05, "on the wrong side %.1f%% of the time" % (100.0 * wrong / n))
