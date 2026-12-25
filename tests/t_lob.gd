extends RefCounted
## A perfect lob takes the net away from them; a late one is a gift. And a kick smash comes home, not over the house.
var h
const S := preload("res://tests/t_shots.gd")

static func hit(p: Vector3, b: int, c: float, off: int, aim: Vector2) -> MatchSim:
	var m := MatchSim.new()
	S.setup(m, {"to": Vector3(0, 0, 5), "at": Vector3(0, 0, 8.4)})
	m.bounces = 1
	m.ball.p = p
	var q := m.pl[0]
	q.p = Vector3(p.x - 0.5, 0, p.z + 0.4)
	q.charge = c; q.err = off; q.last_q = 1.0; q.ax = aim.x; q.az = aim.y; q.b = b
	q.over = p.y > 1.95
	m._hit(0)
	return m

## A net player who reads the lob in 0.2 s, dashes back to the overhead spot, loads for `hold` ticks and smashes.
static func chase(m: MatchSim, z0: float, hold: int) -> String:
	var q := m.pl[2]
	q.p = Vector3(0.2, 0, -z0)
	for k in 200:
		var mv := Vector2.ZERO
		var btn := 0
		if k > 11:
			for j in 120:
				var b := m.path_at(j)
				if m.path_bounces(j) > 0: break
				if m.ball.p.z < 6 and b.z < -1.0 and b.y < 2.6 and (b.y < m.path_at(maxi(j - 1, 0)).y or j == 0):
					var d := Vector3(b.x + 0.28, 0, b.z - 0.3) - q.p
					mv = Vector2(d.x, d.z) * 4.0 if d.length() > 0.1 else Vector2.ZERO
					if d.length() > 2.0 and q.dash_cd == 0: btn |= Inp.DASH
					break
			var best := m.best_contact(2, 90)
			if best > T.LEAD and best <= T.LEAD + hold: btn |= Inp.TOP
		m.step([Inp.none(), Inp.none(), Inp.pack(mv, Vector2(0, 0.7), btn), Inp.none()])
		for e in m.events:
			if e.type == "hit" and e.slot == 2:
				return "@%.1f y%.1f foot%.1f" % [-e.p.z, e.p.y, e.foot] if not e.wall else "glass"
		m.events.clear()
		if m.bounces > 0: return "no"
	return "no"

func test_lob_beats_the_net() -> void:
	for from in [Vector3(0.7, 0.9, 8.5), Vector3(-3, 0.9, 6.0)]:
		for hold in [10, 34]:
			for z0 in [2.0, 3.0]:
				var a := chase(hit(from, Inp.LOB, 1.0, 0, Vector2(0, 0.5)), z0, hold)
				h.ok(a == "no" or float(a.get_slice("foot", 1)) <= 0.2, "perfect lob, net player at %.0f m: %s" % [z0, a])      # a feeble touch at most
				var b := chase(hit(from, Inp.LOB, 1.0, -6, Vector2(0, 0.5)), z0, hold)
				h.ok(b.ends_with("foot1.0"), "late lob, net player at %.0f m: %s" % [z0, b])
		var m := hit(from, Inp.LOB, 1.0, 0, Vector2(0, 0.3))
		var land := []
		for k in 600:
			if m.ball.step(T.DT / T.SUB) == Ball.FLOOR:
				land.append([-m.ball.p.z, k * T.DT / T.SUB])
				if land.size() == 2: break
		h.ok(land[0][0] > 8.4 and land[0][0] < 9.6, "lands deep behind the line: %.1f" % land[0][0])
		h.ok(land[1][1] - land[0][1] > 0.7, "and can still be dug out: %.2f s" % (land[1][1] - land[0][1]))

func test_kick_smash_comes_home() -> void:
	for z in [1.8, 2.8, 4.2]:
		for az in [0.6, 0.9]:
			var m := hit(Vector3(0.4, 2.7, z), Inp.TOP, 1.0, 0, Vector2(0.0, az))
			var bn := 0
			for k in 600:
				if m.ball.step(T.DT / T.SUB) == Ball.FLOOR:
					bn += 1
					if bn == 2: break
			h.ok(m.ball.p.z > 1.0 and m.ball.p.z < 7.5, "from %.1f m it lands on the own half: %.1f" % [z, m.ball.p.z])
