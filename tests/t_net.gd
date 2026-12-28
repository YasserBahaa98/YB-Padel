extends RefCounted
## A host and a guest in one process over a fake link, on a virtual clock: freezes, cuts, broken packets. Whole matches: t_traffic.gd.
var h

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
