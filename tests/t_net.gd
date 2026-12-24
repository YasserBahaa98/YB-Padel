extends RefCounted
## Host + 2 clients in one process over a fake link with lag, jitter and loss, on a virtual clock.
var h

func _run(lag: float, jitter: float, loss: float, games: int, send_every := 1) -> Dictionary:
	LoopLink.clock = 0.0
	var clock := func() -> float: return LoopLink.clock
	var host := Roll.new(MatchSim.new(false, games), true, 0, [true, true, false, false])
	host.sim.replays = false
	host.seat = -1
	var cl: Array[Roll] = []
	var links := []
	for i in 2:
		var c := Roll.new(MatchSim.new(false, games), false, 2 + i)
		c.time_fn = clock
		cl.append(c)
		links.append(LoopLink.pair(lag, jitter, loss, 77 + i))
	var echo := [0, 0]
	var f := 0
	var seen_early := 0
	var seen_total := 0
	while host.sim.ph != MatchSim.Ph.OVER and f < 60 * 60 * 20:
		f += 1
		LoopLink.clock += 1000.0 / 60.0
		host.advance(1.0 / 60.0, Callable())
		for i in 2:
			var c := cl[i]
			for b in links[i][0].take(LoopLink.clock):
				echo[i] = host.host_input(2 + i, Wire.open(b)).time
			if f % (2 * send_every) == 0:
				links[i][0].send(host.host_snap(2 + i, echo[i]))
			for b in links[i][1].take(LoopLink.clock):
				c.client_snap(Wire.open(b))
			if c._snap_tick >= 0:
				c.advance(1.0 / 60.0, func() -> int: return Bot.think(c.sim, c.seat))
				if f % send_every == 0:
					links[i][1].send(c.client_packet())
		host.events.clear()
		for e in cl[0].events:          # did the client show the host team's contact at the true tick, ahead of time?
			if e.type == "hit" and e.slot < 2:
				seen_total += 1
				if e.tick >= host.sim.tick:
					seen_early += 1
		cl[0].events.clear()
		cl[1].events.clear()
	for k in 240:                        # let the final state arrive
		LoopLink.clock += 1000.0 / 60.0
		host.advance(1.0 / 60.0, Callable())
		for i in 2:
			for b in links[i][0].take(LoopLink.clock):
				host.host_input(2 + i, Wire.open(b))
			links[i][0].send(host.host_snap(2 + i, 0))
			for b in links[i][1].take(LoopLink.clock):
				cl[i].client_snap(Wire.open(b))
			cl[i].advance(1.0 / 60.0, func() -> int: return Inp.none())
	var s := func(m: MatchSim) -> String: return "%s %s %s ph%d" % [m.sets, m.games, m.pts, m.ph]
	h.ok(host.sim.ph == MatchSim.Ph.OVER, "match finished")
	for c in cl:
		h.ok(s.call(c.sim) == s.call(host.sim), "scores agree: host %s client %s" % [s.call(host.sim), s.call(c.sim)])
	var hits: int = host.sim.pl[2].hits + host.sim.pl[3].hits
	print("    lag %d+%d ms loss %.0f%%: %.1f min, client hits %d, rtt %.0f ms, margin %d, corrections/s %.1f, host rewinds %d, contacts shown in sync %d/%d, up %.0f down %.0f kbit/s" % [lag, jitter, loss * 100,
		f / 3600.0, hits, cl[0].rtt, cl[0].margin, cl[0].corrections * 60.0 / f, host.rewinds, seen_early, seen_total,
		links[0][1].tx * 8.0 / (f / 60.0) / 1000.0, links[0][0].tx * 8.0 / (f / 60.0) / 1000.0])
	return {"hits": hits, "early": seen_early, "total": seen_total}

func test_clean() -> void:
	_run(5, 1, 0.0, 1)

func test_lag120_loss2() -> void:
	var r := _run(60, 8, 0.02, 2)
	h.ok(r.hits > 20, "lagged clients still hit the ball (%d)" % r.hits)
	h.ok(r.early > r.total * 0.8, "swing wind-up hides latency: %d of %d contacts in sync" % [r.early, r.total])

func test_relay_rate() -> void:
	_run(70, 15, 0.0, 1, 2)

func test_wire_roundtrip() -> void:
	var m := MatchSim.new()
	load("res://tests/t_match.gd").play(m, 900)
	var a := m.save()
	var b := Wire.snap(a, [1, 2, 3, 1 << 40], -3, 55, 1)
	var p := Wire.open(b)
	p.get_u8()
	h.ok(p.get_8() == -3 and p.get_u32() == 55, "header")
	for i in 4:
		h.ok(Wire.get_inp(p) == [1, 2, 3, 1 << 40][i], "input")
	h.ok(Roll._same(a, Wire.get_floats(p, MatchSim.SIZE)), "state survives, %d bytes" % b.size())
	print("    snapshot %d bytes" % b.size())

func test_winners_stay() -> void:
	var N := load("res://src/net/net.gd")
	h.ok(N.rotate([10, 11, 12, 13], [14, 15], 0, false) == [[10, 11, 14, 15], [12, 13]], "six players: losers sit")
	h.ok(N.rotate([10, 11, 12, 13], [14], 1, false) == [[14, 11, 12, 13], [10]], "five players: one loser sits")
	h.ok(N.rotate([10, -1, 12, -1], [], 0, false) == [[10, -1, 12, -1], []], "nobody waiting: rematch")
	h.ok(N.rotate([10, 11, 12, -1], [14], 0, false) == [[10, 11, 12, 14], []], "waiting player replaces a bot first")
	h.ok(N.rotate([10, -1, 12, -1], [14], 0, true) == [[10, -1, 14, -1], [12]], "1v1")
