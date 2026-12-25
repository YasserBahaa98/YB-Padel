extends RefCounted
## Odd rule sequences the bots rarely reach.
var h

func _idle(m: MatchSim, until: Callable, most := 900) -> Array:
	var evs := []
	for k in most:
		if until.call():
			break
		m.step([Inp.none(), Inp.none(), Inp.none(), Inp.none()])
		evs.append_array(m.events)
		m.events.clear()
	return evs

func _to_serve(m: MatchSim) -> void:
	m.replays = false
	_idle(m, func() -> bool: return m.ph == MatchSim.Ph.SERVE)

func test_golden_side_survives_a_fault() -> void:
	var m := MatchSim.new()
	m.pts.assign([3, 3])
	_to_serve(m)
	m.step([Inp.none(), Inp.none(), Inp.pack(Vector2.ZERO, Vector2.ZERO, Inp.LOB), Inp.none()])
	_to_serve(m)
	h.ok(m.receiver() == 3, "the receivers take it on the other side")
	m.ph = MatchSim.Ph.RALLY
	m._fault(MatchSim.Why.OUT)
	_to_serve(m)
	h.ok(m.faults == 1 and m.receiver() == 3, "the second serve goes to the same receiver, got %d" % m.receiver())
	m.step([Inp.none(), Inp.none(), Inp.none(), Inp.pack(Vector2.ZERO, Vector2.ZERO, Inp.LOB)])
	h.ok(m.ph == MatchSim.Ph.SERVE and m.receiver() == 3, "too late to change after a fault")

func test_partner_cannot_shove_the_server() -> void:
	var m := MatchSim.new()
	_to_serve(m)
	for k in 300:
		var d := m.pl[0].p + Vector3(0, 0, 0.6) - m.pl[1].p
		m.step([Inp.none(), Inp.pack(Vector2(d.x, d.z) * 3.0, Vector2.ZERO, 0), Inp.none(), Inp.none()])
	h.ok(is_equal_approx(m.pl[0].p.z, 7.5), "server still on the line: z %.2f" % m.pl[0].p.z)

func test_who_wins_the_point() -> void:
	var W := MatchSim.Why
	for x: Array in [      # slot 0 has just hit: position, velocity, spin, winning team, reasons
		["long over the back", Vector3(0, 1, 5), Vector3(0, 9, -22), Vector3.ZERO, 1, [W.OUT]],
		["their glass before the floor", Vector3(0, 1.5, 5), Vector3(0, 3, -22), Vector3.ZERO, 1, [W.OUT]],
		["own floor", Vector3(0, 1, 9), Vector3(0, -3, -2), Vector3.ZERO, 1, [W.NET]],
		["own fence", Vector3(3, 1, 4), Vector3(12, 1, 0), Vector3.ZERO, 1, [W.MESH]],
		["net", Vector3(0, 0.6, 5), Vector3(0, 1, -12), Vector3.ZERO, 1, [W.NET]],
		["out of the door untouched", Vector3(3, 1, 1), Vector3(14, 2, -3), Vector3.ZERO, 1, [W.OUT]],
		["off the own glass and over", Vector3(0, 1.5, 8), Vector3(0, 10, 26), Vector3.ZERO, 0, [W.OUTPLAYED]],
		["bounce, then out of their door", Vector3(1.5, 2.4, 1), Vector3(5, -4, -4), Vector3.ZERO, 0, [W.X3]],
		["bounce and back over the net", Vector3(0, 2.4, 0.3), Vector3(0, -8, -2.5), Vector3(40, 0, 0), 0, [W.OUTPLAYED, W.BACK]],
	]:
		var m := MatchSim.new()
		m.replays = false
		m.ph = MatchSim.Ph.RALLY
		m.rally = 5
		m.last_slot = 0
		m.last_kind = T.K.FLAT
		m.ball.p = x[1]; m.ball.v = x[2]; m.ball.s = x[3]
		var e: Array = _idle(m, func() -> bool: return m.ph != MatchSim.Ph.RALLY).filter(func(d: Dictionary) -> bool: return d.type == "point")
		h.ok(e.size() == 1 and e[0].team == x[4] and e[0].why in x[5], "%s: %s" % [x[0], e])

func test_tie_break() -> void:
	var m := MatchSim.new(false, 3, 2)
	m.games.assign([2, 3])
	for k in 4: m._award(0)
	h.ok(m.tb and m.games == [3, 3], "3-3 starts a tie-break")
	var first := m.srv_team
	var order := []
	for k in 12:
		order.append(MatchSim.team(m.server()) == first)
		m._award(k % 2)
	h.ok(order == [true, false, false, true, true, false, false, true, true, false, false, true], "serves go 1, 2, 2, ...: %s" % [order])
	m._award(0)
	h.ok(m.tb, "7-6 is not enough")
	m._award(0)
	h.ok(m.sets == [1, 0] and m.games == [0, 0] and not m.tb and m.srv_team == 1 - first, "8-6 takes the set, the other team opens the next")

## A second serve is timed like the first one, whatever the ball did before it.
func test_second_serve_needs_timing() -> void:
	var errs := []
	for hold in [18, 22]:
		var m := MatchSim.new()
		m._go(MatchSim.Ph.SERVE)
		m.faults = 1
		m.bounces = 1
		m.must_bounce = true
		var got := -99
		for k in 90:
			m.step([0, 1, 2, 3].map(func(j: int) -> int: return Inp.pack(Vector2.ZERO, Vector2(0, 0.6), Inp.FLAT if k > 4 and k < 5 + hold else 0) if j == m.server() else Inp.none()))
			for e in m.events:
				if e.type == "hit": got = e.err
			m.events.clear()
			if got != -99: break
		errs.append(got)
	h.ok(errs[0] != -99 and errs[1] != -99 and errs[0] - errs[1] == 4, "the release decides the timing: %s" % [errs])
