class_name Bot
## Deliberately basic: run to the ball, swing on time, aim somewhere sensible. A test aid, not an opponent.

static func _h(a: int, b: int) -> float:       # deterministic 0..1 hash
	var x := (a * 73856093) ^ (b * 19349663) ^ 0x5bd1e995
	x = (x ^ (x >> 13)) * 0x5bd1e995 & 0xFFFFFFFF
	return float((x ^ (x >> 15)) & 0xFFFF) / 65535.0

## skill 0..1. Returns a packed input.
static func think(m: MatchSim, i: int, skill := 0.7) -> int:
	var q := m.pl[i]
	var tm := MatchSim.team(i)
	var z := MatchSim.zs(tm)
	var r := _h(m.traj * 4 + i, m.rally + 7)
	var r2 := _h(m.traj * 7 + i, m.rally + 91)
	var aim := Vector2(r * 1.7 - 0.85, 0.35 + 0.6 * r2)
	var home := Vector3((2.4 if i & 1 == 0 else -2.4) * z, 0, z * 7.0)
	if m.duel:
		home.x = 0.0
	if m.last_team == tm and m.ph == MatchSim.Ph.RALLY:
		home.z = z * 3.2                        # attack the net behind our own ball
	if m.ph == MatchSim.Ph.SERVE or m.ph == MatchSim.Ph.TOSS:
		if i != m.server():
			return Inp.pack(Vector2.ZERO, aim, 0)
		aim = Vector2(-m.serve_x() * (0.35 + r * 0.5), 0.5 + r2 * 0.4)
		if m.ph == MatchSim.Ph.SERVE:
			return Inp.pack(Vector2.ZERO, aim, Inp.SLICE if m.pt > 40 else 0)
		return Inp.pack(Vector2.ZERO, aim, Inp.SLICE if m.pt < 20 + roundi((r2 - 0.5) * 20.0 * (1.0 - skill)) else 0)
	if m.ph != MatchSim.Ph.RALLY or m.last_team == tm or (m.must_bounce and i != m.receiver()):
		return Inp.pack(_to(q.p, home), aim, 0)

	if m.pt < 16 + int(12.0 * (1.0 - skill)) and q.st == Pl.IDLE:      # it takes a moment to read a shot, as it does for people
		return Inp.pack(_to(q.p, home), aim, 0)

	# find the first ball we can reach
	var pick := -1
	var stand := home
	for k in range(4, 150, 2):
		var b := m.path_at(k)
		var bn := m.path_bounces(k)
		if bn > 1:
			break
		if b.z * z < 0.5 or b.y > 2.9 or b.y < 0.2 or absf(b.x) > 9.5 or (m.must_bounce and bn == 0):
			continue
		if bn == 1 and b.y < 0.3:
			continue
		var over := b.y > T.OVER_MIN
		var sd := 1.0 if over or b.x * z > -1.5 else -1.0
		var s := Vector3(b.x - (0.28 if over else T.LAT) * sd * z, 0, b.z + z * 0.4)
		if absf(b.x) < 5.0:
			s.x = clampf(s.x, -4.6, 4.6)
		if s.z * z > 9.5 or absf(b.x) > 4.9 and absf(b.x) < 5.3:
			continue
		var dist := (s - q.p).length()
		if absf(b.x) > 5.0 and absf(q.p.x) < 5.0:
			dist = (Vector3(5.0 * signf(b.x), 0, z) - q.p).length() + (s - Vector3(5.0 * signf(b.x), 0, z)).length()
		if dist < T.SPEED * 0.92 * k * T.DT + 0.3:
			pick = k
			stand = s
			break
	if pick < 0:
		return Inp.pack(_to(q.p, Vector3(m.ball.p.x, 0, home.z)), aim, 0)
	var mate := m.pl[i ^ 1]
	if mate.on and q.st == Pl.IDLE and not m.must_bounce:                 # leave it to whoever is closer
		var dm := (m.path_at(pick) - mate.p).length()
		var dq := (m.path_at(pick) - q.p).length()
		if dm < dq - 0.05 or (absf(dm - dq) <= 0.05 and i & 1):
			return Inp.pack(_to(q.p, home), aim, 0)
	var go := stand
	if absf(stand.x) > 5.0 and absf(q.p.x) < 5.3 and absf(q.p.z) > T.DOOR - 0.3:
		go = Vector3(signf(stand.x) * 4.5, 0, z)
	elif absf(q.p.x) > 4.7 and absf(stand.x) < 5.0 and absf(q.p.z) > T.DOOR - 0.3:
		go = Vector3(signf(q.p.x) * 5.4, 0, z)
	var btn := 0
	var pb := m.path_at(pick)
	var kind := Inp.TOP
	if pb.y > T.OVER_MIN:
		kind = [Inp.SLICE, Inp.SLICE, Inp.FLAT, Inp.TOP][int(r2 * 3.99)]
	else:
		kind = [Inp.TOP, Inp.FLAT, Inp.SLICE, Inp.LOB, Inp.LOB, Inp.TOP][int(r * 5.99)]
		if pb.z * z > 8.0 and r2 < 0.5:
			kind = Inp.LOB
		if r2 > 0.9:
			kind |= Inp.TOUCH
	var slack := (stand - q.p).length() < 1.2
	# the faster it comes and the longer the rally, the worse they time it: otherwise four of them never miss
	var strain := clampf((m.ball.v.length() - 10.0) / 14.0, 0.0, 1.6) + m.rally / 10.0
	var off := roundi((_h(m.traj, i + 31) - 0.5) * 2.0 * (1.0 - skill) * 14.0 * (1.0 + strain))
	var best := m.best_contact(i, 60)
	if best < 0:
		best = pick
	if q.st == Pl.CHARGE:
		btn = kind if best > T.LEAD + off else 0
	elif slack and best <= T.LEAD + (16 if pb.y > T.OVER_MIN else 8) + int(r2 * 24.0):
		btn = kind
	return Inp.pack(_to(q.p, go), aim, btn)

static func _to(a: Vector3, b: Vector3) -> Vector2:
	var d := b - a
	return Vector2(d.x, d.z) * 3.0 if d.length() > 0.12 else Vector2.ZERO
