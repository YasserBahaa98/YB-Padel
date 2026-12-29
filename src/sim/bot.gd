class_name Bot
## Runs to the ball, swings on time, and the better ones think: gaps, lobs over the net players, position.

const LEVELS: Array[String] = ["Normal", "Hard", "Insane"]
const SKILL := [0.72, 0.87, 0.98]
const RISKY := 5                   # ticks of room to block a ball: with no more than this they would rather not
const POP_T := 28                  # ticks to hold for a pop-up: enough for T.POP_PREP and a little more
const KICK_WIDE := 0.35           # share of their kick smashes that go for the side
const KICK_IN := 7.6               # m from the net up to which an easy lob gets a kick smash

static func _h(a: int, b: int) -> float:       # deterministic 0..1 hash
	var x := (a * 73856093) ^ (b * 19349663) ^ 0x5bd1e995
	x = (x ^ (x >> 13)) * 0x5bd1e995 & 0xFFFFFFFF
	return float((x ^ (x >> 15)) & 0xFFFF) / 65535.0

## skill 0..1. Returns a packed input.
static func think(m: MatchSim, i: int, skill := 0.7) -> int:
	var q := m.pl[i]
	var w := T.half_w
	var tm := MatchSim.team(i)
	var z := MatchSim.zs(tm)
	var r := _h(m.traj * 4 + i, m.rally + 7)
	var r2 := _h(m.traj * 7 + i, m.rally + 91)
	var aim := Vector2(r * 1.7 - 0.85, 0.35 + 0.6 * r2)
	var smart := _h(m.traj * 5 + i, m.rally + 53) < clampf((skill - 0.5) * 2.1, 0.0, 1.0)      # does it think about this ball, or just hit it?
	var able := clampf((skill - SKILL[0]) / (SKILL[2] - SKILL[0]), 0.0, 1.0)      # 0 on Normal, about a half on Hard, 1 on Insane
	var home := Vector3(2.4 * signf(m.spot(i).x), 0, z * 7.0)      # they stay on the side they began the point on
	if m.duel:
		home.x = 0.0
	if m.last_team == tm and m.ph == MatchSim.Ph.RALLY:
		home.z = z * 3.2                        # attack the net behind our own ball
		if smart and not m.duel:
			home.x += clampf(m.path_at(40).x * 0.3, -1.2, 1.2)      # the pair slides with the ball
		if smart and _foes(m, tm, 4.6) > 0 and q.p.z * z > 6.0 and m.last_kind != T.K.LOB:
			home.z = z * 7.6                    # they hold the net: no running into their volley
		if _h(m.traj + 21, i + 11) < lerpf(0.7, 1.0, able) and _smash_coming(m, tm):
			home.z = z * 8.4                    # a smash is better met off the glass than at the net
	if m.ph == MatchSim.Ph.SERVE or m.ph == MatchSim.Ph.TOSS:
		if i != m.server():
			return Inp.pack(Vector2.ZERO, aim, 0)
		var n := m.pts[0] * 5 + m.pts[1] * 11 + m.games[0] * 17 + m.games[1] * 23 + i      # the toss itself bumps traj: the serve is settled before it
		var a1 := _h(n, 3)
		aim = Vector2(-m.serve_x() * (0.1 + a1 * 0.8), 0.5 + _h(n, 4) * 0.1)
		var b: int = [Inp.FLAT, Inp.TOP, Inp.SLICE][int(_h(n, 5 + m.faults) * 2.99)]
		if m.ph == MatchSim.Ph.SERVE:
			return Inp.pack(Vector2.ZERO, aim, b if m.pt > 40 else 0)
		return Inp.pack(Vector2.ZERO, aim, b if m.pt < T.SERVE_AT + roundi((_h(n, 9 + m.faults) - 0.5) * 2.0 * (2.0 + 26.0 * (1.0 - skill))) else 0)
	if m.ph != MatchSim.Ph.RALLY or m.last_team == tm or (m.must_bounce and i != m.receiver()):
		return Inp.pack(_to(q.p, home), aim, 0)

	if m.pt < 11 + int(28.0 * (1.0 - skill)) and q.st == Pl.IDLE:      # it takes a moment to read a shot, as it does for people
		return Inp.pack(_to(q.p, home), aim, 0)

	# a kick smash flying home: one right under it goes up, nothing else is left to them; from further off only now and then.
	# Not even the best ones time it every time.
	var js := m.jump_spot(i)
	if js[0] >= 0:
		var to := Vector3(js[3].x, 0, 0.7 * z)
		var far := (to - q.p).length()
		var pal := m.pl[i ^ 1]
		var goes: bool = (_h(m.traj * 3 + i / 2, m.rally + 29) < 0.6 * skill or far <= T.JUMP_REACH) and far < T.SPEED * 0.9 * js[0] * T.DT + 0.3 and not (pal.on and (to - pal.p).length() < far)
		if not goes and (js[3] - q.p).length() <= T.JUMP_REACH and m.bounces == 1 and m.ball.v.z * z < 0.0:      # from here any swing is a jump: not going up, leave it
			return Inp.pack(Vector2.ZERO, aim, q.b if q.st == Pl.CHARGE else 0)
		if goes:
			var miss := roundi((_h(m.traj + 5, i + 43) - 0.5) * 2.0 * (5.0 + 9.0 * (1.0 - skill)))
			var b := 0
			if q.st == Pl.CHARGE:
				b = Inp.FLAT if js[0] > T.LEAD + miss else 0
			elif far < 0.5 and js[0] <= T.LEAD + 14 and m.bounces == 1:
				b = Inp.FLAT
			if far > 2.5 and q.dash_cd == 0:
				b |= Inp.DASH
			return Inp.pack(_to(q.p, to), aim, b)

	if q.st == Pl.IDLE and not m.must_bounce and not _mine(m, i):      # the partner has it, now or off the glass
		return Inp.pack(_to(q.p, home), aim, 0)

	# find the first ball we can reach
	var pick := -1
	var stand := home
	var ease := 99.0
	var up := q.p.z * z < 5.0
	for k in range(4, 150, 2):
		var b := m.path_at(k)
		var bn := m.path_bounces(k)
		if bn > 1:
			break
		if m.sure and Ball.inside(b):               # only outside the court
			continue
		if b.z * z < 0.5 or b.y > 2.9 or b.y < (0.08 if m.is_serve else 0.2) or absf(b.x) > 9.5 or (m.must_bounce and bn == 0):
			continue
		if bn == 1 and b.y < 0.3 and not m.is_serve:
			continue
		var over := b.y > T.OVER_MIN
		if smart and over and b.y > m.path_at(k - 1).y:      # still on its way up: no smash
			continue
		var sd := 1.0 if over or b.x * z > -1.5 else -1.0
		var s := Vector3(b.x - (0.28 if over else T.LAT) * sd * z, 0, b.z + z * (0.3 if over and smart else 0.4))
		if absf(b.x) < w:
			s.x = clampf(s.x, 0.4 - w, w - 0.4)
		if s.z * z > 9.5 or absf(b.x) > w - 0.1 and absf(b.x) < w + 0.3:
			continue
		if not MatchSim.in_reach(s, b):             # the fence is in between: take it on the other hand
			s.x = b.x + signf(b.x) * T.LAT
			if not MatchSim.in_reach(s, b):
				continue
		var dist := (s - q.p).length()
		if absf(b.x) > w and absf(q.p.x) < w:
			dist = (Vector3(w * signf(b.x), 0, z) - q.p).length() + (s - Vector3(w * signf(b.x), 0, z)).length()
		if dist < T.SPEED * 0.92 * k * T.DT - 0.2 + (0.9 if q.dash_cd == 0 else 0.0):
			# the clever ones wait for the comfortable ball, off the glass if need be; at the net it is taken early
			var cost := absf(b.y - (T.Y_OVER if over else 1.0)) + (k * 0.03 if up else (0.8 if bn == 0 and not over else 0.0) + k * 0.004)
			# a hard smash at the net mostly ends in the net: let it go by and take it off the floor or the glass
			var ok := MatchSim.block_ok(m.last_kind, m.bite, (b - m.path_at(k - 1)) * T.HZ, absf(b.z), z) if bn == 0 else T.FREE
			var risky := ok <= RISKY
			if risky and ok <= lerpf(RISKY, 1.0, able) and _h(m.traj + 13, i + 83) < 0.95:
				continue
			if risky:
				cost += 20.0
			if _rises(m, k):      # still going up: only good for a pop-up, and only prepared
				if q.charge < T.POP_PREP and k < POP_T:
					continue
				cost += 10.0
			if cost < ease:
				ease = cost
				pick = k
				stand = s
			if not smart and not risky:
				break
	if pick < 0:
		return Inp.pack(_to(q.p, Vector3(m.ball.p.x, 0, home.z)), aim, 0)
	if q.meet > m.tick and q.meet_tr == m.traj and absi(q.meet - m.tick - pick) <= 14:      # go where it is going to be met
		var b := m.path_at(q.meet - m.tick)
		var sd := 1.0 if b.y > T.OVER_MIN or b.x * z > -1.5 else -1.0
		var s := Vector3(b.x - (0.28 if b.y > T.OVER_MIN else T.LAT) * sd * z, 0, b.z + z * (0.3 if b.y > T.OVER_MIN and smart else 0.4))
		if absf(b.x) < w:
			s.x = clampf(s.x, 0.4 - w, w - 0.4)
		if s.z * z <= 9.5 and MatchSim.in_reach(s, b):
			pick = q.meet - m.tick
			stand = s
	var go := stand
	if absf(stand.x) > w and absf(q.p.x) < w + 0.3 and absf(q.p.z) > T.DOOR - 0.3:
		go = Vector3(signf(stand.x) * (w - 0.5), 0, z)
	elif absf(q.p.x) > w - 0.3 and absf(stand.x) < w and absf(q.p.z) > T.DOOR - 0.3:
		go = Vector3(signf(q.p.x) * (w + 0.4), 0, z)
	var btn := 0
	var best := m.best_contact(i, 60)
	if best < 0:
		best = pick
	if q.st == Pl.CHARGE:                       # the swing meets the ball there, not where it was first thought of
		pick = best
	var pb := m.path_at(pick)
	# how well prepared this one is going to be: what there is, or what is left after getting there
	var full := float(q.need - T.TAP)
	var ready := (pick - T.LEAD - maxi(0, T.TAP - q.t)) / full + q.charge if q.st == Pl.CHARGE else (pick - T.LEAD - T.TAP - maxf(0.0, (stand - q.p).length() - 0.5) / T.SPEED * T.HZ) / full
	var kind := Inp.TOP
	var high := pb.y > T.OVER_MIN and (m.path_bounces(pick) == 0 or pb.y >= T.BOUNCE_SMASH)      # off the floor it takes more to smash it
	if high:
		kind = [Inp.SLICE, Inp.SLICE, Inp.FLAT, Inp.TOP][int(r2 * 3.99)]
		if ready > 0.6 and absf(pb.z) < KICK_IN and r2 < kick_share(absf(pb.z), able):      # an easy lob: everybody knows what to do with it
			kind = Inp.TOP
			aim = _kick_aim(pb, z, aim.x, _h(m.traj + 5, m.rally + 3))
	else:
		kind = [Inp.TOP, Inp.FLAT, Inp.SLICE, Inp.FLAT, Inp.LOB, Inp.TOP][int(r * 5.99)]
		if _foes(m, tm, 5.5) > 0 and pb.z * z > 4.0 and r2 < lerpf(0.2, 0.45, m.attack):
			kind = Inp.LOB
		if r2 > 0.9:
			kind |= Inp.TOUCH
	if smart:
		var c := _choose(m, tm, pb, m.path_bounces(pick) == 0, high, r, r2, ready, able)
		kind = c[0]
		aim = c[1]
	var slack := (stand - q.p).length() < 1.2
	# the faster it comes and the longer the rally, the worse they time it: otherwise four of them never miss
	var strain := clampf((m.ball.v.length() - 10.0) / 14.0, 0.0, 1.6) + m.rally / 10.0
	var off := roundi((_h(m.traj, i + 31) - 0.5) * 2.0 * (1.0 - skill) * 14.0 * (1.0 + strain))
	if kind == Inp.LOB:                     # and nobody lobs perfectly every time
		off += roundi((_h(m.traj + 3, i + 77) - 0.5) * 7.0)
	if q.st == Pl.CHARGE:
		btn = kind if best > T.LEAD + off or _rises(m, best) and q.charge < T.POP_PREP else 0      # not enough for a pop-up yet: hold on, or let it go by
	elif _rises(m, best) and best < POP_T:
		btn = 0
	elif slack and best <= pick + 14 and best >= pick - 14 and best <= T.LEAD + maxi(POP_T if _rises(m, pick) else 0, int(q.need * lerpf(0.72, 1.0, able)) - 4 + int(r2 * 6.0) if (smart or pb.y > T.OVER_MIN and ready > 0.6) and (stand - q.p).length() < 0.5 else (18 if pb.y > T.OVER_MIN else 9) + int(r2 * 28.0)):
		btn = kind
	if q.dash_cd == 0 and q.st == Pl.IDLE and (go - q.p).length() > 2.5:
		btn |= Inp.DASH
	return Inp.pack(_to(q.p, go), aim, btn)

## Will their great kick smash still be going up k ticks from now, after its bounce? Then it can only be popped up.
static func _rises(m: MatchSim, k: int) -> bool:
	return m.great_kick() and k > 0 and m.path_bounces(k) == 1 and m.path_at(k).y > m.path_at(k - 1).y

## Whose ball is it? Both of a pair get the same answer, so that one of them goes and the other one stays away.
static func _mine(m: MatchSim, i: int) -> bool:
	if not m.pl[i ^ 1].on:
		return true
	var a := _claim(m, i)
	var b := _claim(m, i ^ 1)
	return a < b or a == b and i & 1 == 0

## How far this player is from the ball where it comes closest, off the glass too: someone waiting for it there has it.
## A ball on the partner's side is the partner's, unless they are far from it.
static func _claim(m: MatchSim, j: int) -> float:
	var q := m.pl[j]
	var z := MatchSim.zs(MatchSim.team(j))
	var side := signf(m.spot(j).x)
	var best := 99.0
	for k in range(4, 150, 3):
		var bn := m.path_bounces(k)
		if bn > 1:
			break
		var b := m.path_at(k)
		if m.sure and Ball.inside(b):
			continue
		if b.z * z < 0.5 or b.y > 2.9 or b.y < 0.25:
			continue
		if bn == 0 and m.last_kind in T.DANGER and MatchSim.block_ok(m.last_kind, m.bite, (b - m.path_at(k - 1)) * T.HZ, absf(b.z), z) <= RISKY:
			continue
		var d := Vector2(b.x - q.p.x, b.z - q.p.z).length()
		var late := d - 0.9 - T.SPEED * 0.92 * k * T.DT
		best = minf(best, d + (1.5 if b.x * side < -0.3 else 0.0) + (6.0 + late if late > 0.0 else 0.0))
	return best - (0.5 if q.st == Pl.CHARGE else 0.0)

## Is one of the others about to smash from close enough to hurt?
static func _smash_coming(m: MatchSim, tm: int) -> bool:
	for j in 4:
		if MatchSim.team(j) != tm and m.pl[j].on:
			var s := m.smash_spot(j)
			if s[0] > 0 and absf(s[1].z) < 6.5 and (s[1] - m.pl[j].p).length() < T.SPEED * s[0] * T.DT + 0.5:
				return true
	return false

## Opponents closer to the net than d.
static func _foes(m: MatchSim, tm: int, d: float) -> int:
	var n := 0
	for j in 4:
		if MatchSim.team(j) != tm and m.pl[j].on and absf(m.pl[j].p.z) < d:
			n += 1
	return n

## How many of the easy lobs met this far from the net are finished with a kick smash. The rest are viboras, or flat ones right at the net.
static func kick_share(near: float, able: float) -> float:
	return lerpf(0.6, 1.0, able) * lerpf(0.9, 0.35, smoothstep(T.KICK_FROM - 0.6, KICK_IN, near))

## Where a kick smash met at b goes: some over the side, the rest home as close to the free lane as that still works.
static func _kick_aim(b: Vector3, z: float, gap: float, r: float) -> Vector2:
	var all := MatchSim.kick_areas(b.z * z, b.x * z)
	var a := all[0]
	var to := Vector2(clampf(gap * 0.6 * T.half_w * 0.93 * z, a.position.x, a.end.x), a.get_center().y)
	if r < KICK_WIDE:
		a = all[1] if all[1].size.x > all[2].size.x else all[2]
		if a.size.x > 0.0:
			to = a.get_center()
	return Vector2(to.x * z / (T.half_w * 0.93), to.y / T.HALF_L)

## How often a ground ball goes over their heads while they hold the net. A lob is for getting them off it: more when
## deep, when under attack and when there is time to make it a good one, never from up close.
static func lob_share(near: float, attack: float, ready: float) -> float:
	if near < 4.0:
		return 0.0
	return lerpf(0.15, 0.3, smoothstep(4.0, 8.0, near)) + 0.2 * attack + (0.1 if ready > 0.7 else 0.0)

## The shot for a ball met at b: [buttons, aim]. `ready`: how far it will be prepared, 0..1.
static func _choose(m: MatchSim, tm: int, b: Vector3, air: bool, high: bool, r: float, r2: float, ready: float, able: float) -> Array:
	var z := MatchSim.zs(tm)
	var gap := 0.0                              # the lane that is furthest from both of them
	var room := -1.0
	for n in 7:
		var ax := -0.84 + 0.28 * n
		var free := 99.0
		for j in 4:
			if MatchSim.team(j) != tm and m.pl[j].on:
				var p := m.pl[j].p
				free = minf(free, absf(lerpf(b.x, ax * T.half_w, clampf((b.z - p.z) / (b.z + z * 7.5), 0.0, 1.0)) - p.x))
		free += _h(m.traj + n, m.rally + 17) * 0.8      # not the same answer every time
		if free > room:
			room = free
			gap = ax
	var near := b.z * z
	var foes := _foes(m, tm, 5.5)
	if absf(b.x) > T.half_w:
		return [Inp.LOB if r < 0.6 else Inp.FLAT, Vector2(gap, 0.7)]
	if high:
		if ready > 0.6 and near < KICK_IN and r < kick_share(near, able):              # an easy lob is there to be finished
			if r < 0.12:
				return [Inp.TOP, Vector2(0.92 * signf(gap + 0.01), 0.3)]
			if near + 0.4 < T.X4_FROM and r < 0.4:      # the feet are a little behind the ball
				return [Inp.TOP, Vector2(gap * 0.2, T.X4_AIM / T.HALF_L)]
			return [Inp.TOP, _kick_aim(b, z, gap, _h(m.traj + 5, m.rally + 3))]
		if ready > 0.6 and near < T.KICK_FROM - 0.6:
			return [Inp.FLAT, Vector2(gap * 0.6, 0.6)]
		return [Inp.SLICE, Vector2(gap, 0.85)]          # keep the net, no gifts
	if air and near < 5.0:
		if m.dip and b.y < T.DIG[0]:                 # no lifting it for them: push it back to their feet
			return [Inp.SLICE, Vector2(gap, 0.6)]
		if foes == 0 and r < 0.15:
			return [Inp.SLICE | Inp.TOUCH, Vector2(gap, 0.2)]
		return [Inp.FLAT, Vector2(gap, 0.85)]
	if foes > 0:
		var lob := lob_share(near, m.attack, ready)
		if r < lob:
			return [Inp.LOB, Vector2(gap * 0.8, 0.9)]
		var x := (r - lob) / (1.0 - lob)        # and otherwise low: past them, or down at their feet
		if near < 4.0:
			return [Inp.FLAT if x < 0.7 else Inp.SLICE, Vector2(gap, 0.7)]
		if x < 0.35:
			return [Inp.TOP | Inp.TOUCH, Vector2(gap, 0.3)]
		return [Inp.FLAT, Vector2(gap, 0.6)] if x < 0.65 else [Inp.SLICE, Vector2(gap, 0.85)]
	if r < 0.1 and near > 7.0:                  # nobody to lob over: only now and then, to walk up behind it
		return [Inp.LOB, Vector2(gap * 0.8, 0.9)]
	return [Inp.FLAT if r2 < 0.65 else Inp.SLICE, Vector2(gap, 0.85)]

static func _to(a: Vector3, b: Vector3) -> Vector2:
	var d := b - a
	return Vector2(d.x, d.z) * 3.0 if d.length() > 0.12 else Vector2.ZERO
