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
				links[i][0].send(host.host_snap([[0, 2 + i, echo[i]]]))
			for b in links[i][1].take(LoopLink.clock):
				c.client_snap(Wire.open(b))
			if c._snap_tick >= 0:
				c.advance(1.0 / 60.0, func() -> int: return Bot.think(c.sim, c.seat))
				if f % send_every == 0:
					links[i][1].send(c.client_packet())
		host.events.clear()
		for e in cl[0].events:          # did the client show the host team's contact at the true tick, ahead of time?
			if e.type == "hit" and e.slot < 2 and e.err >= -1:      # a late release meets the ball at once: nothing left to hide the lag in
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
			links[i][0].send(host.host_snap([[0, 2 + i, 0]]))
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
	h.ok(r.total > 20 and r.early > r.total * 0.85, "swing wind-up hides latency: %d of %d contacts in sync" % [r.early, r.total])

func test_relay_rate() -> void:
	_run(70, 15, 0.0, 1, 2)

func test_wire_roundtrip() -> void:
	var m := MatchSim.new()
	load("res://tests/t_match.gd").play(m, 900)
	var a := m.save()
	var b := Wire.snap(a, [1, 2, 3, 1 << 40], [[4, -3, 55]], [[2, 5, 77]], 1, 0x23)
	var p := Wire.open(b)
	p.get_u8()
	h.ok(p.get_u8() == 1 and p.get_u8() == 4 and p.get_8() == -3 and p.get_u32() == 55 and p.get_u8() == 0x23, "header")
	for i in 4:
		h.ok(Wire.get_inp(p) == [1, 2, 3, 1 << 40][i], "input")
	h.ok(Wire.get_changes(p) == [[2, 5, 77]], "what comes next")
	h.ok(a == Wire.get_floats(p, MatchSim.SIZE), "state survives to the last bit, %d bytes" % b.size())
	var list := [7, 7, 7, 9, 9, 1 << 40]
	p = Wire.open(Wire.inputs(50, list, 1, 2, 3))
	p.seek(p.get_position() + 11)
	h.ok(Wire.get_inputs(p) == list, "a run of inputs")
	print("    snapshot %d bytes" % b.size())

func _pair(seat: int) -> Array:
	var out := []
	for host: bool in [true, false]:
		var r := Roll.new(MatchSim.new(false, 6), host, -1 if host else seat, [host, host, false, host])
		r.sim.replays = false
		r.time_fn = func() -> float: return LoopLink.clock
		out.append(r)
	return out

## One side stands still for a while (window drag, alt-tab, loading). A second later the client must be on time again and no input lost.
func test_freezes() -> void:
	for x: Array in [["host", 0, 24], ["host", 0, 42], ["host", 0, 180], ["client", 1, 24], ["client", 1, 60], ["client", 1, 300]]:
		LoopLink.clock = 1000.0
		var r := _pair(2)
		var host: Roll = r[0]
		var c: Roll = r[1]
		var l := LoopLink.pair(60, 8, 0.02, 9)
		var said := {}
		var say := func() -> int:
			var v := Inp.pack(Vector2((c.sim.tick % 100) * 0.01, 0), Vector2(0, 0.7), 0)      # every tick is recognisable
			said[c.sim.tick + 1] = v
			return v
		var echo := 0
		var lost := 0
		var back: int = 600 + x[2]
		for f in back + 240:
			LoopLink.clock += 1000.0 / 60.0
			var dt: float = (x[2] + 1) / 60.0 if f == back else 1.0 / 60.0
			var frozen: int = x[1] if f >= 600 and f < back else -1
			if frozen != 0:
				for b in l[0].take(LoopLink.clock):
					echo = maxi(echo, host.host_input(2, Wire.open(b)).time)
				host.advance(dt if x[1] == 0 else 1.0 / 60.0, Callable())
				if f % 2 == 0:
					l[0].send(host.host_snap([[0, 2, echo]]))
				var t := host.sim.tick - T.MAX_LATE - 1      # nothing can change this tick any more
				if f > back and said.has(t) and host._inp[2].get(t) != said[t]:
					lost += 1
			if frozen != 1:
				for b in l[1].take(LoopLink.clock):
					c.client_snap(Wire.open(b))
				c.advance(dt if x[1] == 1 else 1.0 / 60.0, say)
				l[1].send(c.client_packet())
			if f == back + 60:
				h.ok(c.sim.tick - host.sim.tick < 20, "%s froze for %d ticks: a second later the client is %d ticks ahead" % [x[0], x[2], c.sim.tick - host.sim.tick])
		h.ok(lost == 0, "%s froze for %d ticks: %d inputs lost afterwards" % [x[0], x[2], lost])
		h.ok(c.sim.tick - host.sim.tick in range(3, 13), "and settles %d ticks ahead" % (c.sim.tick - host.sim.tick))

func test_old_presses_do_not_come_back() -> void:
	var r := _pair(2)
	var host: Roll = r[0]
	var c: Roll = r[1]
	host.advance(0.2, Callable())
	c.client_snap(Wire.open(host.host_snap([[0, 2, 0]])))
	for k in 12:
		c.advance(1.0 / 60, func() -> int: return Inp.pack(Vector2.ZERO, Vector2.ZERO, Inp.LOB))
	for k in 60:
		host.advance(1.0 / 60, Callable())
	c.client_snap(Wire.open(host.host_snap([[0, 2, 0]])))
	c.advance(1.0 / 60, func() -> int: return Inp.none())
	host.host_input(2, Wire.open(c.client_packet()))
	h.ok(host._inp[2].values().all(func(v: int) -> bool: return Inp.btn(v) == 0), "presses from before a freeze must not land on later ticks")

func test_late_release() -> void:
	var host: Roll = _pair(2)[0]
	var run := Inp.pack(Vector2(1, 0), Vector2.ZERO, 0)
	host.host_input(2, Wire.open(Wire.inputs(10, [run, run, run], 0, 0)))
	for k in 20: host.advance(1.0 / 60, Callable())
	host.host_input(2, Wire.open(Wire.inputs(15, [run, run, Inp.none()], 0, 0)))      # then the line goes quiet
	for k in 20: host.advance(1.0 / 60, Callable())
	h.ok(host._inp[2][40] == Inp.none(), "the host goes on with the newest input it knows, not the one before")

func test_cut_packets() -> void:
	var r := _pair(2)
	r[0].advance(0.1, Callable())
	var s: PackedByteArray = r[0].host_snap([[0, 2, 0]])
	for n in range(1, s.size()):
		r[1].client_snap(Wire.open(s.slice(0, n)))
	h.ok(r[1]._snap_tick == -1, "cut snapshots are ignored")
	var i := Wire.inputs(9, [1 << 32, 1 << 32, 1 << 32], 0, 0)
	for n in range(1, i.size()):
		r[0].host_input(2, Wire.open(i.slice(0, n)))
	h.ok(not r[0]._inp[2].has(9), "cut inputs are ignored")

func test_spectator_ping() -> void:
	LoopLink.clock = 1000.0
	var r := _pair(-1)
	var l := LoopLink.pair(30, 0, 0, 1)
	var echo := 0
	for f in 600:
		LoopLink.clock += 1000.0 / 60
		for b in l[0].take(LoopLink.clock): echo = r[0].host_input(-1, Wire.open(b)).time
		r[0].advance(1.0 / 60, Callable())
		if f % 5 == 0: l[0].send(r[0].host_snap([[0, -1, echo]]))
		for b in l[1].take(LoopLink.clock): r[1].client_snap(Wire.open(b))
		r[1].advance(1.0 / 60, Callable())
		if f % 30 == 0: l[1].send(r[1].client_packet())
	h.ok(r[1].rtt < 150, "a 60 ms line is not shown as %.0f ms" % r[1].rtt)

## A client must not call a point that a late save undoes, nor miss one.
func test_calls_match_the_host() -> void:
	for sd in [4, 11]:
		LoopLink.clock = 0.0
		var host: Roll = _pair(2)[0]
		host.set_bot(3, false)
		host.sim.traj = sd * 1000
		var cl: Array[Roll] = [_pair(2)[1], _pair(3)[1]]
		var l := [LoopLink.pair(70, 15, 0.0, sd * 10), LoopLink.pair(70, 15, 0.0, sd * 10 + 1)]
		var echo := [0, 0]
		var calls := [[], []]
		for f in 60 * 90:
			LoopLink.clock += 1000.0 / 60
			host.advance(1.0 / 60, Callable())
			for i in 2:
				for b in l[i][0].take(LoopLink.clock): echo[i] = host.host_input(2 + i, Wire.open(b)).time
				if f % 2 == 0: l[i][0].send(host.host_snap([[0, 2 + i, echo[i]]]))
				for b in l[i][1].take(LoopLink.clock): cl[i].client_snap(Wire.open(b))
				cl[i].advance(1.0 / 60, func() -> int: return Bot.think(cl[i].sim, cl[i].seat))
				l[i][1].send(cl[i].client_packet())
			for k in 2:
				var r: Roll = [host, cl[0]][k]
				for e in r.events:
					if e.type in Roll.SURE and (k == 1 or f < 60 * 89): calls[k].append([e.type, e.get("team", -1)])
				r.events.clear()
			cl[1].events.clear()
		h.ok(calls[0].size() > 2 and calls[1].slice(0, calls[0].size()) == calls[0], "seed %d: host %s client %s" % [sd, calls[0], calls[1]])

func test_calls_wait_for_the_host() -> void:
	for saved: bool in [true, false]:
		var r := _pair(2)
		var host: Roll = r[0]
		var c: Roll = r[1]
		host.advance(0.1, Callable())
		var m := host.sim
		m.ph = MatchSim.Ph.RALLY
		m.last_team = 1; m.last_slot = 2; m.rally = 5
		m.crossed = true; m.bounces = 1
		m.ball.p = Vector3(0, 0.3, 5); m.ball.v = Vector3(0, -3, 1)      # about to bounce twice on team 0
		c.client_snap(Wire.open(host.host_snap([[0, 2, 0]])))
		for k in 20: c.advance(1.0 / 60, func() -> int: return Inp.none())
		var called := func() -> bool: return c.events.any(func(e: Dictionary) -> bool: return e.type == "point")
		h.ok(c.sim.ph == MatchSim.Ph.POINT and not called.call(), "the client expects a point but does not announce it yet")
		if saved:
			m.last_team = 0; m.crossed = false; m.bounces = 0
			m.ball.v = Vector3(0, 6, -12)
		for k in 20: host.advance(1.0 / 60, Callable())
		c.client_snap(Wire.open(host.host_snap([[0, 2, 0]])))
		h.ok(called.call() != saved, "announced once the host agrees, never if someone dug it out (saved %s)" % saved)

## Someone vanishes for 4 seconds: the point that was on when it began is played again on both sides, and one that was over stands.
func test_point_is_replayed_after_a_cut() -> void:
	for sd in 6:
		LoopLink.clock = 1000.0
		var r := _pair(2)
		var host: Roll = r[0]
		var c: Roll = r[1]
		host.sim.traj = sd * 100
		var l := LoopLink.pair(50, 10, 0.02, 40 + sd)
		var line := {}
		var echo := 0
		var ask := 0
		var got := 0.0
		var at := 700 + sd * 97              # when the line dies
		var phase := -1
		var before := []
		var began := 0
		var held := 0
		var total := func(m: MatchSim) -> Array: return [m.pts.duplicate(), m.games.duplicate(), m.faults]
		for f in at + 1500:
			LoopLink.clock += 1000.0 / 60.0
			var dead: bool = f >= at and f < at + 240
			for x in l: x.loss = 1.0 if dead else 0.02
			for b in l[0].take(LoopLink.clock):
				var got_ := host.host_input(2, Wire.open(b))
				echo = maxi(echo, got_.time)
				ask = got_.ask
				got = LoopLink.clock
			if f == at:
				began = host.sim.tick
				phase = host.sim.ph
				before = total.call(host.sim)
			if LoopLink.clock - got > 2000.0 and f > 200:
				if host.hold(began):
					held += 1
			else:
				host.release()
			host.advance(1.0 / 60.0, Callable())
			var b := host.host_send(line, false, [[0, 2, echo, ask]])
			if b: l[0].send(b)
			for x in l[1].take(LoopLink.clock):
				if x[0] == Wire.NEWS: c.client_news(Wire.open(x))
				else: c.client_snap(Wire.open(x))
			if c._snap_tick >= 0:
				c.advance(1.0 / 60.0, func() -> int: return Bot.think(c.sim, 2))
			if c._snap_tick < 0 or c.client_due(false):
				l[1].send(c.client_packet())
			if f == at + 239:
				h.ok(held > 0 and host.sim.pt < 0 and host.sim.ph == MatchSim.Ph.RESET, "cut in phase %d: the match waits" % phase)
				if phase in Roll.PLAY or phase == MatchSim.Ph.RESET:
					h.ok(total.call(host.sim) == before, "and the score is as before the cut: %s, was %s" % [total.call(host.sim), before])
			if f == at + 330:
				h.ok(host.sim.pt >= 0 and c.sim.pt >= 0 and total.call(c.sim) == total.call(host.sim), "both play on with the same score")
		for k in 40:                          # the host waits for the guest's clock, then both are at the same tick
			var tk := mini(host.sim.tick, c.sim.tick) - 20
			h.ok(Roll.check(host._hist[tk]) == Roll.check(c._hist[tk]) or c._ask_at >= 0.0, "and they still play the same match")
			break
