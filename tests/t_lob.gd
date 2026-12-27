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
				var b := chase(hit(from, Inp.LOB, 0.0, 0, Vector2(0, 0.5)), z0, hold)
				h.ok(b.begins_with("@") and float(b.get_slice("foot", 1)) >= 0.7, "hasty lob, net player at %.0f m: %s" % [z0, b])
		var m := hit(from, Inp.LOB, 1.0, 0, Vector2(0, 0.3))
		var land := []
		for k in 600:
			if m.ball.step(T.DT / T.SUB) == Ball.FLOOR:
				land.append([-m.ball.p.z, k * T.DT / T.SUB])
				if land.size() == 2: break
		h.ok(land[0][0] > 8.4 and land[0][0] < 9.6, "lands deep behind the line: %.1f" % land[0][0])
		h.ok(land[1][1] - land[0][1] > 0.9, "and can still be dug out: %.2f s" % (land[1][1] - land[0][1]))

## Off the floor a lob jumps up, touches the glass gently and drops close to it.
func test_the_worse_the_higher() -> void:
	var tops := []
	for c in [1.0, 0.7, 0.4, 0.0]:
		var b := hit(Vector3(0.7, 0.9, 8.5), Inp.LOB, c, 0, Vector2(0.2, 0.9)).ball
		var top := 0.0
		while b.step(T.DT / T.SUB) != Ball.FLOOR: top = maxf(top, b.p.y)
		tops.append(snappedf(top, 0.1))
	print("    top of a lob prepared 100 / 70 / 40 / 0 %%: %s m" % [tops])
	h.ok(tops[0] < tops[1] and tops[1] < tops[2] and tops[2] < tops[3] and tops[3] > tops[0] + 2.0, "%s" % [tops])

func test_lob_bounces_up() -> void:
	for c in [1.0, 0.6, 0.3, 0.0]:
		var b := hit(Vector3(0.7, 0.9, 8.5), Inp.LOB, c, 0, Vector2(0.2, 0.9)).ball
		var bn := 0
		var up := 0.0
		var first := 0.0
		var glass := 0.0
		for k in 900:
			var e := b.step(T.DT / T.SUB)
			if e == Ball.FLOOR:
				bn += 1
				if bn == 1: first = -b.p.z
				if bn == 2: break
			elif e == Ball.GLASS: glass = b.v.length()
			if bn == 1: up = maxf(up, b.p.y)
		print("    prepared %.1f: lands %.1f, jumps to %.1f, off the glass at %.1f m/s, second bounce at %.1f" % [c, first, up, glass, -b.p.z])
		h.ok(up > 1.5 and up < 2.6, "it jumps up")
		h.ok(absf(-b.p.z - first) < 3.3 and glass < 6.5, "and stays where it is")

func test_net_shot_from_outside() -> void:
	for x: Array in [["close to the net", Vector3(6.3, 1.0, -1.0), 0, 0.0, true], ["unprepared", Vector3(6.3, 1.0, -1.0), 0, 0.0, false], ["aimed deep", Vector3(6.3, 1.0, -1.0), 0, 0.6, false], ["behind the fence", Vector3(7.0, 1.0, -4.0), 0, 0.0, false], ["own half", Vector3(6.3, 1.0, 1.0), 0, 0.0, false]]:
		for btn in [Inp.FLAT, Inp.LOB]:
			var m := MatchSim.new()
			S.setup(m, {"to": Vector3(0, 0, 5), "at": Vector3(6, 0, 1)})
			for i in [2, 3]: m.pl[i].on = false
			m.bounces = 1
			m.exited = 1
			m.ball.p = x[1]
			var q := m.pl[0]
			q.p = x[1] + Vector3(-0.7, -1.0, 0.4)
			q.charge = 0.0 if x[0] == "unprepared" else 0.8; q.err = x[2]; q.last_q = 1.0; q.ax = 0.3; q.az = x[3] if btn == Inp.FLAT else 0.6; q.b = btn
			m._hit(0)
			var net := false
			var top := 0.0
			var first := Vector3.ZERO
			var won := -1
			for k in 400:
				m.step([Inp.none(), Inp.none(), Inp.none(), Inp.none()])
				top = maxf(top, m.ball.p.y)
				for e in m.events:
					if e.type == "ball" and e.hit == Ball.NET and m.bounces == 0: net = true
					if e.type == "ball" and e.hit == Ball.FLOOR and first == Vector3.ZERO: first = e.p
					if e.type == "point": won = e.team
				m.events.clear()
				if won >= 0: break
			print("    %s, %s: net %s, up to %.1f, lands %.1f, %.1f, won by %d" % [x[0], "lob" if btn == Inp.LOB else "flat", net, top, first.x, first.z, won])
			h.ok(net == (x[4] and btn == Inp.FLAT), "into the net only from the right place: %s" % x[0])
			h.ok(won == 0 or x[0] == "unprepared" and btn == Inp.FLAT, "a legal shot")
			h.ok(btn != Inp.LOB or top > 4.2, "a lob goes high over the fence")

func test_kick_smash_comes_home() -> void:
	for z in [1.8, 2.8, 4.2]:
		for az in [0.6, MatchSim.kick_best(z) / T.HALF_L]:
			var m := hit(Vector3(0.4, 2.7, z), Inp.TOP, 1.0, 0, Vector2(0.0, az))
			var bn := 0
			for k in 600:
				if m.ball.step(T.DT / T.SUB) == Ball.FLOOR:
					bn += 1
					if bn == 2: break
			h.ok(m.ball.p.z > 1.0 and m.ball.p.z < 7.5, "from %.1f m it lands on the own half: %.1f" % [z, m.ball.p.z])

## A perfect lob catches the net players flat-footed, unless they are already on their way back; a normal one does not.
func test_perfect_lob_flat_foots_the_net() -> void:
	for x: Array in [[3.0, 0.0, 1.0, true], [4.6, 0.0, 1.0, true], [3.0, -2.0, 1.0, false], [7.0, 0.0, 1.0, false], [3.0, 0.0, 0.5, false]]:
		var m := MatchSim.new()
		S.setup(m, {"to": Vector3(0, 0, 5), "at": Vector3(0, 0, 8.4)})
		m.bounces = 1
		m.ball.p = Vector3(0.7, 0.9, 8.5)
		m.pl[2].p = Vector3(0, 0, -x[0])
		m.pl[2].v = Vector3(0, 0, x[1])
		var q := m.pl[0]
		q.charge = x[2]; q.err = 0; q.last_q = 1.0; q.ax = 0.0; q.az = 0.9; q.b = Inp.LOB
		m._hit(0)
		h.ok((m.pl[2].flat > 0) == x[3], "%s: %d" % [x, m.pl[2].flat])
		for k in 25:
			m.step([Inp.none(), Inp.none(), Inp.pack(Vector2(0, -1), Vector2.ZERO, Inp.DASH), Inp.none()])
		var gone := absf(m.pl[2].p.z) - float(x[0])
		h.ok(gone < 0.4 if x[3] else gone > 0.9, "%s: %.1f m back" % [x, gone])

## From outside on their half every button plays the same shot: over the fence if that is in the way.
func test_every_button_saves_the_same() -> void:
	for aim: Vector2 in [Vector2(0.3, 0.0), Vector2(-0.2, 0.8), Vector2(0.5, 0.3)]:
		var v := []
		for btn in [Inp.FLAT, Inp.SLICE, Inp.TOP, Inp.LOB, Inp.SLICE | Inp.TOUCH]:
			var m := MatchSim.new()
			S.setup(m, {"to": Vector3(0, 0, 5), "at": Vector3(6, 0, 1)})
			m.bounces = 1; m.exited = 1
			m.ball.p = Vector3(6.6, 1.0, -1.3)
			var q := m.pl[0]
			q.p = Vector3(5.9, 0, -0.9); q.charge = 0.8; q.err = 0; q.last_q = 1.0; q.ax = aim.x; q.az = aim.y; q.b = btn
			m._hit(0)
			v.append(m.ball.v)
			if aim.y > 0.0:
				var l := Shots.lands(m.ball.p, m.ball.v, m.ball.s)
				h.ok(Vector2(l.x - aim.x * 4.65, l.z + aim.y * 10.0).length() < 0.4, "lands where aimed: %s %s" % [aim, l])
		h.ok(v.all(func(x: Vector3) -> bool: return x == v[0]), "%s: %s" % [aim, v])
