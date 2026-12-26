extends SceneTree
## Balance bench: thousands of shots through the real match rules, one CSV row each. Changes nothing in the game.
## godot --headless -s tools/balance.gd -- <mode> <shard> <count> <out.csv>
##   grid   : random contacts of every shot kind; how the ball ends and how long each formation may wait before it has to run
##   single : the same on the 6 m singles court
##   real   : the same contacts, but four best bots play on: is it really returned?
##   serve  : serves only
##   match  : whole bot matches, one row per shot

const MODES := ["perfect", "good", "poor", "bad"]
const FORM := {"back": [Vector3(2.4, 0, 7.2), Vector3(-2.4, 0, 7.2)], "mid": [Vector3(2.4, 0, 5.0), Vector3(-2.4, 0, 5.0)], "net": [Vector3(2.2, 0, 2.6), Vector3(-2.2, 0, 2.6)]}
const ALONE := {"back": [Vector3(0, 0, 7.2)], "mid": [Vector3(0, 0, 5.0)], "net": [Vector3(0, 0, 2.6)]}
var rng := RandomNumberGenerator.new()
var out: FileAccess
var run_t := {}          # metres covered after n ticks, with and without a dash

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	rng.seed = 1000 + int(a[1])
	out = FileAccess.open(a[3], FileAccess.WRITE)
	for dash: bool in [true, false]:
		var d := PackedFloat32Array([0.0])
		var v := Vector3.ZERO
		for n in 400:
			if dash and n < T.DASH_T:
				v = Vector3(T.DASH_SPEED, 0, 0)
			else:
				v = MatchSim.steer(v, Vector3(T.SPEED * (T.SPLIT_BOOST if n < T.SPLIT_T else 1.0), 0, 0))
			d.append(d[-1] + v.x * T.DT)
		run_t[dash] = d
	if a[0] == "match":
		matches(int(a[1]), int(a[2]))
	else:
		shots(a[0], int(a[2]))
	out.close()
	quit()

func ticks_for(d: float, dash: bool) -> float:
	return float((run_t[dash] as PackedFloat32Array).bsearch(maxf(0.0, d)))

# ------------------------------------------------------------------ one contact

## A contact of kind k as it happens in play. Returns the match right after the hit.
func contact(k: int, mode: int, narrow: bool) -> Array:
	var m := MatchSim.new(narrow, 3, 1, narrow)
	var w := T.half_w
	m.replays = false
	m.ph = MatchSim.Ph.RALLY
	m.last_team = 1
	m.last_slot = 2
	m.rally = 5
	m.crossed = true
	var q := m.pl[0]
	var charge: float = [0.0, 0.5, 1.0][rng.randi() % 3]
	var sgn := 1 if rng.randf() < 0.5 else -1
	q.err = [rng.randi_range(-1, 1), sgn * rng.randi_range(2, 3), sgn * rng.randi_range(4, 5), sgn * rng.randi_range(6, 8)][mode]
	q.last_q = [1.0, rng.randf_range(0.8, 1.0), rng.randf_range(0.55, 0.9), rng.randf_range(0.1, 0.7)][mode]
	q.ax = clampf(rng.randf_range(-1.15, 1.15), -1, 1)
	q.az = rng.randf()
	q.side = 1
	q.over = false
	var p := Vector3(rng.randf_range(-w + 0.6, w - 0.6), rng.randf_range(0.35, 1.94), rng.randf_range(2.0, 9.4))
	m.bounces = 1
	var inc := rng.randf_range(6, 16)
	match k:
		T.K.SERVE:
			m.ph = MatchSim.Ph.TOSS
			m.srv_team = 0
			p = Vector3(rng.randf_range(0.8, w - 0.5), 0.72, 7.05)
			inc = 0.0
			q.b = [Inp.TOP, Inp.FLAT, Inp.SLICE][rng.randi() % 3]
		T.K.FLAT: q.b = Inp.FLAT; charge = maxf(charge, 0.1)
		T.K.SLICE: q.b = Inp.SLICE; charge = maxf(charge, 0.1)
		T.K.LOB: q.b = Inp.LOB
		T.K.BLOCK: q.b = Inp.FLAT; charge = 0.0
		T.K.CHIQUITA: q.b = Inp.TOP | Inp.TOUCH
		T.K.DROP: q.b = Inp.SLICE | Inp.TOUCH
		T.K.VOLLEY:
			q.b = Inp.FLAT; charge = maxf(charge, 0.1); m.bounces = 0
			p = Vector3(p.x, rng.randf_range(0.6, 1.9), rng.randf_range(0.7, 5.0))
			inc = rng.randf_range(8, 26)
		T.K.SMASH, T.K.KICK, T.K.BANDEJA, T.K.VIBORA, T.K.RULO:
			q.b = {T.K.SMASH: Inp.FLAT, T.K.BANDEJA: Inp.SLICE, T.K.VIBORA: Inp.SLICE}.get(k, Inp.TOP)
			q.over = true
			m.bounces = 0
			p = Vector3(p.x, rng.randf_range(2.2, 3.1), rng.randf_range(0.7, 8.0))
			if k == T.K.BANDEJA: charge = [0.0, 0.25, 0.45][rng.randi() % 3]
			if k == T.K.VIBORA: charge = [0.55, 0.8, 1.0][rng.randi() % 3]
			if k == T.K.KICK and rng.randf() < 0.6:      # half of them aimed where they are best
				q.az = MatchSim.kick_best(p.z, 1.5 if rng.randf() < 0.4 else 9.0) / T.HALF_L
				if q.az < 0.3: q.ax *= 0.25
			if k == T.K.RULO:
				q.ax = sgn * rng.randf_range(0.8, 1.0)
				q.az = rng.randf_range(0.2, 0.5)
				p.z = rng.randf_range(0.7, 5.0)
		T.K.BAJADA:
			q.b = [Inp.FLAT, Inp.TOP][rng.randi() % 2]
			q.over = true
			m.walled = true
			p = Vector3(p.x, rng.randf_range(1.96, 2.7), rng.randf_range(5.5, 9.3))
		T.K.SAVE:
			q.b = [Inp.FLAT, Inp.TOP, Inp.SLICE, Inp.LOB][rng.randi() % 4]
			m.exited = 1
			var there := rng.randf() < 0.3
			p = Vector3(sgn * rng.randf_range(w + 0.6, w + 4.0), rng.randf_range(0.4, 1.7), rng.randf_range(-4.0, -0.6) if there else rng.randf_range(0.6, 7.0))
		T.K.JUMP:
			q.b = Inp.FLAT; q.jump = true; q.over = true
			q.err = signi(q.err) * mini(absi(q.err), 5)
			p = Vector3(p.x, rng.randf_range(2.0, 3.6), 0.6)
	q.charge = charge
	m.ball.p = p
	m.ball.v = Vector3(rng.randf_range(-2, 2), 0, inc)
	q.p = Vector3(p.x - (0.28 if q.over else 0.72) * q.side, 0, p.z + (0.3 if q.over else T.FWD))
	if k == T.K.SAVE: q.p.x = p.x + signf(p.x) * 0.3
	if m.ph == MatchSim.Ph.TOSS: m.tick = 1
	for i in range(1, 4): m.pl[i].v = Vector3.ZERO
	m._hit(0)
	var info: Dictionary = m.events[-1]
	for e in m.events:
		if e.type == "hit": info = e
	m.events.clear()
	return [m, info, q.err, q.last_q, q.ax, q.az, charge]

func kind_for(i: int) -> int:
	if OS.get_cmdline_user_args()[0] == "serve": return T.K.SERVE
	return i % T.K_NAME.size()

func shots(what: String, count: int) -> void:
	var narrow := what == "single"
	var real := what == "real"
	var forms: Dictionary = ALONE if narrow else FORM
	var head := "kind,mode,charge,err,foot,ax,az,px,py,pz,grade,pace,speed,won,why,exit,t_net,y_net,t_b1,bx,bz,v_b1,t_g1,walls,t_b2,last_glass_to_floor,glass_n,top2,fence,back"
	if real:
		head += ",form,touch,hit,ret,slack"
	else:
		for f: String in forms: head += ",touch_%s,clean_%s,air_%s,after_%s" % [f, f, f, f]
	out.store_line(head)
	for i in count:
		var k := kind_for(i)
		var mode := (i / T.K_NAME.size()) % 4
		var c := contact(k, mode, narrow)
		var m: MatchSim = c[0]
		if m.last_kind != k: continue
		var inf: Dictionary = c[1]
		var snap := m.save()
		var speed := m.ball.v.length()
		var tr := track(m)
		var row := [T.K_NAME[k], MODES[mode], c[6], c[2], c[3], c[4], c[5], inf.p.x, inf.p.y, inf.p.z, inf.grade, inf.power, speed]
		row.append_array([tr.won, tr.why, tr.exit, tr.t_net, tr.y_net, tr.t_b1, tr.bx, tr.bz, tr.v_b1, tr.t_g1, tr.walls, tr.t_b2, tr.lg, tr.gn, tr.top, tr.fence, tr.back])
		if real:
			if not tr.won: continue
			var f: String = forms.keys()[rng.randi() % 3]
			var s := slack(tr, forms[f], k == T.K.SERVE, m)
			var r := play_on(snap, forms[f])
			row.append_array([f, s[0], r[0], r[1], s[1]])
		else:
			for f: String in forms:
				row.append_array(slack(tr, forms[f], k == T.K.SERVE, m) if tr.won else [9, 9, 0, 9])
		out.store_line(",".join(row.map(func(x): return "%.3f" % x if x is float else str(int(x) if x is bool else x))))

## Lets it fly with nobody there; the match itself judges it.
func track(m: MatchSim) -> Dictionary:
	for q in m.pl: q.on = false
	var r := {"won": false, "why": "", "exit": 0, "t_net": 0.0, "y_net": 0.0, "t_b1": 0.0, "bx": 0.0, "bz": 0.0, "v_b1": 0.0, "t_g1": 0.0, "walls": "", "t_b2": 0.0, "lg": 0.0, "gn": 0, "top": 0.0, "fence": false, "back": 0.0}
	var ps := PackedVector3Array()
	var bn := PackedByteArray()
	var none := [0, 0, 0, 0]
	var last_g := 0
	var t0 := m.tick
	for n in 720:
		var z0 := m.ball.p.z
		var v0 := m.ball.v.length()
		m.step(none)
		var t := m.tick - t0
		ps.append(m.ball.p)
		bn.append(m.bounces + (4 if m.exited > 0 else 0))
		if r.t_net == 0.0 and z0 > 0.0 and m.ball.p.z <= 0.0:
			r.t_net = t / 60.0; r.y_net = m.ball.p.y
		if r.t_b1 > 0.0:
			r.top = maxf(r.top, m.ball.p.y)
			if z0 < 0.0 and m.ball.p.z >= 0.0: r.back = m.ball.p.y
		for e in m.events:
			if e.type == "ball":
				if e.hit == Ball.FLOOR and r.t_b1 == 0.0:
					r.t_b1 = t / 60.0; r.bx = e.p.x; r.bz = -e.p.z; r.v_b1 = v0
				elif r.t_b1 > 0.0 and e.hit in [Ball.GLASS, Ball.MESH] and m.ph == MatchSim.Ph.RALLY:
					if r.t_g1 == 0.0: r.t_g1 = t / 60.0
					r.walls += ("B" if absf(e.n.z) > 0.5 else "S") if e.hit == Ball.GLASS else ("b" if absf(e.n.z) > 0.5 else "f")
					r.fence = r.fence or e.hit == Ball.MESH
					r.gn += 1
					last_g = t
			elif e.type == "exit": r.exit = e.kind
			elif e.type == "point" or e.type == "fault" or e.type == "let":
				r.why = MatchSim.WHY_TXT[e.why] if e.has("why") else "let"
				r.won = e.type == "point" and e.team == 0
				r.t_b2 = t / 60.0
				if last_g > 0: r.lg = (t - last_g) / 60.0
				r.ps = ps; r.bn = bn
				m.events.clear()
				return r
		m.events.clear()
	r.ps = ps; r.bn = bn
	return r

## How long (s) the best placed of them may stand still and still get a racket on it (`touch`: at full stretch, with a dash) or meet it properly
## (`clean`: in position, no dash). Negative: nobody gets there. Third: the best touch is before the bounce. Fourth: `touch` for those who wait for the glass.
func slack(tr: Dictionary, at: Array, serve: bool, m: MatchSim) -> Array:
	var ps: PackedVector3Array = tr.ps
	var bn: PackedByteArray = tr.bn
	var touch := -2.0
	var clean := -2.0
	var after := -2.0
	var g1 := roundi(tr.t_g1 * 60.0) if tr.t_g1 > 0.0 else 9999
	var air := 0
	var w := T.half_w
	var b1 := roundi(tr.t_b1 * 60.0)
	var i0 := 0
	for k in range(T.LEAD_MIN, ps.size()):
		var b := ps[k]
		var nb := bn[k] & 3
		var gone := bn[k] & 4 != 0
		if nb > 1: break
		if b.y > T.Y_MAX or serve and nb == 0 or (b.z > -0.05 and not (gone and not Ball.inside(b))): continue
		var over := b.y > T.OVER_MIN
		for sd: float in ([1.0] if over else [1.0, -1.0]):
			var ideal := Vector3(b.x + (0.28 if over else T.LAT) * sd, 0, b.z - (0.3 if over else T.FWD))
			var st := ideal
			var out_there := absf(b.x) > w or absf(b.z) > T.HALF_L
			if not out_there: st = Vector3(clampf(st.x, -w + 0.4, w - 0.4), 0, clampf(st.z, -9.55, -0.45))
			if not MatchSim.in_reach(st, b): continue
			var gap := (ideal - st).length()
			var rch := (T.REACH_OVER if over else T.REACH) + T.GLIDE * T.LEAD * T.DT
			if gap > rch: continue
			for j in at.size():
				var p := Vector3(at[j].x, 0, -at[j].z)
				if serve: p = m.spot(m.receiver())          # wherever the others are, only this one may return it
				var d: float
				var backw := 0.0
				if out_there:
					var door := Vector3(signf(b.x) * (w + 0.4), 0, -1.4)
					d = (door - p).length() + (st - door).length()
					if absf(st.z) > T.HALF_L: d = (door - p).length() + absf(-T.HALF_L - 0.6 - door.z) + (st - Vector3(door.x, 0, -T.HALF_L - 0.6)).length()
				else:
					d = (st - p).length()
					backw = maxf(0.0, (p.z - st.z) / maxf(d, 0.01)) * minf(1.0, float(b1) / k)
				var slow := lerpf(1.0, T.BACKPEDAL, backw) * (1.2 if gone else 1.0)
				var a := (k + 1 - T.LEAD - ticks_for((d - maxf(0.0, rch - gap)) / slow, true)) / 60.0
				if a > touch: touch = a; air = int(nb == 0)
				if k >= g1: after = maxf(after, a)
				if gap < 0.5: clean = maxf(clean, (k + 1 - T.LEAD - ticks_for((d - 0.4) / slow, false)) / 60.0)
	return [touch, clean, air, after]

## The same ball against two of the best bots standing there: did they get a racket on it, did it come back over the net into the court?
func play_on(snap: PackedFloat64Array, at: Array) -> Array:
	var m := MatchSim.new()
	m.load(snap)
	m.replays = false
	m.pl[1].on = true
	m.pl[1].p = Vector3(-2, 0, 3)
	for j in 2:
		m.pl[2 + j].p = Vector3(at[j].x, 0, -at[j].z)
		if m.must_bounce: m.pl[2 + j].p = m.spot(2 + j)
		m.pl[2 + j].v = Vector3.ZERO
	var hit := 0
	for n in 720:
		m.step([Inp.none(), Inp.none(), Bot.think(m, 2, 0.98), Bot.think(m, 3, 0.98)])
		for e in m.events:
			if e.type == "hit":
				hit = 1
				m.pl[0].on = false; m.pl[1].on = false
			elif e.type == "point": return [hit, int(e.team == 1)]
		m.events.clear()
	return [hit, 0]

# ------------------------------------------------------------------ matches

func matches(shard: int, count: int) -> void:
	out.store_line("match,level,rally_id,n,slot,kind,perfect,err,foot,load,grade,wall,pz,foes_net,gap_t,outcome,why,point_won,slack,busy,p1z,p2z,az,py")
	for g in count:
		var id := shard * 100 + g
		var lv := id % 3
		var m := MatchSim.new(false, 3, 1)
		m.replays = false
		m.traj = 9000 + id * 1000
		var sk: float = Bot.SKILL[lv]
		var pend := []
		var rid := 0
		var last := 0
		while m.ph != MatchSim.Ph.OVER and m.tick < 60 * 60 * 20:
			var inp := []
			for i in 4: inp.append(Bot.think(m, i, sk))
			m.step(inp)
			for e in m.events:
				if e.type == "hit":
					if pend: pend[-1][12] = (m.tick - last) / 60.0
					var tm: int = e.slot >> 1
					var fn := 0
					var busy := 0            # still finishing their own shot
					var foe := []
					for j in 4:
						if j >> 1 != tm:
							busy += int(m.pl[j].st == Pl.RECOVER or m.pl[j].flat > 0)
							foe.append(absf(m.pl[j].p.z))
					for j in 4: fn += int(j >> 1 != tm and absf(m.pl[j].p.z) < 4.6)
					pend.append([e.slot, T.K_NAME[e.kind], int(e.perfect), e.err, e.foot, e.load, e.grade, int(e.wall), absf(e.p.z), fn, 0, 0, 0.0, live_slack(m, tm), busy, foe[0], foe[1], m.pl[e.slot].az, e.p.y])
					last = m.tick
				elif e.type == "point" or e.type == "fault":
					for n in pend.size():
						var x: Array = pend[n]
						var end: bool = n == pend.size() - 1
						var mine: bool = e.type == "point" and e.team == x[0] >> 1
						var oc := "on"
						if end: oc = "winner" if mine else "error"
						elif n == pend.size() - 2 and mine: oc = "forced"
						out.store_line("%d,%s,%d,%d,%d,%s,%d,%d,%.2f,%.2f,%.2f,%d,%.2f,%d,%.3f,%s,%s,%d,%.3f,%d,%.2f,%.2f,%.2f,%.2f" % [id, Bot.LEVELS[lv], rid, n, x[0], x[1], x[2], x[3], x[4], x[5], x[6], x[7], x[8], x[9], x[12], oc, MatchSim.WHY_TXT[e.why], int(mine), x[13], x[14], x[15], x[16], x[17], x[18]])
					pend.clear()
					rid += 1
				elif e.type == "let": pend.clear()
			m.events.clear()

## slack() for the shot just struck in a live match, from where the opponents really stand. Always seen as if team 0 had struck it.
func live_slack(m: MatchSim, tm: int) -> float:
	if m.is_serve: return 9.0
	var turn := Vector3(-1, 1, -1) if tm == 1 else Vector3.ONE
	var c := MatchSim.new()
	c.replays = false
	c.ph = MatchSim.Ph.RALLY
	c.last_team = 0
	c.last_slot = 0
	c.last_kind = m.last_kind
	c.rally = 5
	c.crossed = m.crossed
	c.ball.p = m.ball.p * turn
	c.ball.v = m.ball.v * turn
	c.ball.s = m.ball.s * turn
	c.ball.kick = m.ball.kick
	var at := []
	for j in 4:
		if j >> 1 != tm: at.append(Vector3(m.pl[j].p.x * turn.x, 0, -m.pl[j].p.z * turn.z))
	var tr := track(c)
	return slack(tr, at, false, c)[0] if tr.won else 9.0
