class_name MatchSim extends RefCounted
## The whole match as one deterministic state machine: step(inputs) advances 1/60 s.
## Slots 0,1 are team 0 (+z half), slots 2,3 are team 1 (-z half). No randomness anywhere.

enum Ph { RESET, SERVE, TOSS, RALLY, POINT, OVER }
enum Why { NONE, OUT, NET, DOUBLE, FAULTS, MESH, OUTPLAYED, X3, X4, BACK, OWN }
const WHY_TXT: Array[String] = ["", "Out", "Into the net", "Second bounce", "Double fault", "Into your own fence", "Winner", "Por tres!", "Por cuatro!", "Came back over the net", "Own side"]

var tick := 0
var ph := Ph.RESET
var pt := 0                       # ticks in phase
var pts: Array[int] = [0, 0]
var games: Array[int] = [0, 0]
var sets: Array[int] = [0, 0]
var tb := false
var tb_first := 0                 # team that served first in the tie-break
var srv_team := 0
var srv_idx: Array[int] = [0, 0]  # which of the pair serves next, per team
var faults := 0
var gold_side := 0                # receivers' choice on golden point, 0 deuce / 1 ad
var last_team := 0
var last_slot := -1
var last_kind := -1
var attack := 0.0              # how hard an attack from the net it is, 0..1
var bite := 0.0                # how well the ball in the air was hit, 0..1
var bounces := 0                  # floor bounces since the last hit
var walled := false               # touched a wall since bouncing
var crossed := false
var exited := 0                   # 0 no, 1 over the side, 2 over the back
var is_serve := false
var must_bounce := false          # serve return may not be volleyed
var cord := false
var sure := false                 # a perfect x4, or a jump tapped out over a side: nobody touches it inside the court
var dip := false                  # a well-struck chiquita or drop shot: volleyed low, it has to be lifted
var rally := 0
var winner := -1                  # of the last point / match
var why := Why.NONE
var hot := 0                      # 0 none, 1 replay-worthy
var traj := 0                     # bumped whenever the ball's path changes unpredictably
var ball := Ball.new()
var pl: Array[Pl] = [Pl.new(), Pl.new(), Pl.new(), Pl.new()]

# config, not rolled back
var games_to := T.GAMES_DEFAULT
var sets_to := 1
var duel := false                 # 1v1
var narrow := false               # 1v1 on the 6 m wide singles court
var replays := true

var events: Array[Dictionary] = []   # cleared by the caller
var _path := PackedVector3Array()
var _path_ev := PackedByteArray()
var _path_traj := -1
var _path_t0 := 0
var _moved := true                # false while the players act: the ball is then still where the last tick left it
var _tmp := Ball.new()
var _scout := Ball.new()          # flies ahead for _path
var machine := -1.0               # the shot lab asks for a kick smash or lob of exactly this quality

func _init(duel_ := false, games_ := T.GAMES_DEFAULT, sets_ := 1, narrow_ := false) -> void:
	duel = duel_
	narrow = narrow_ and duel_
	T.half_w = T.WIDTHS[int(narrow)]
	games_to = games_
	sets_to = sets_
	ball.wild = true
	if duel:
		pl[1].on = false
		pl[3].on = false
	_spots(true)

static func team(slot: int) -> int:
	return slot >> 1

static func zs(tm: int) -> float:
	return 1.0 if tm == 0 else -1.0

func server() -> int:
	return srv_team * 2 + (0 if duel else srv_idx[srv_team])

func golden() -> bool:
	return not tb and pts[0] == 3 and pts[1] == 3

## 0 = deuce (server's right), 1 = ad
func serve_side() -> int:
	if golden():
		return gold_side
	return (pts[0] + pts[1]) & 1

func receiver() -> int:
	var tm := 1 - srv_team
	return tm * 2 + (0 if duel else serve_side())

## world x sign of the server's half
func serve_x() -> float:
	return zs(srv_team) * (1.0 if serve_side() == 0 else -1.0)

func ev(type: String, d := {}) -> void:
	d["type"] = type
	d["tick"] = tick
	events.append(d)

# ------------------------------------------------------------------ save / load

const SIZE := 49 + Pl.SIZE * 4

func save() -> PackedFloat64Array:
	var a := PackedFloat64Array([tick, ph, pt, pts[0], pts[1], games[0], games[1], sets[0], sets[1], float(tb), tb_first,
		srv_team, srv_idx[0], srv_idx[1], faults, gold_side, last_team, last_slot, last_kind, bounces, float(walled), float(crossed),
		exited, float(is_serve), float(must_bounce), float(cord), rally, winner, why, hot, traj, float(duel) + float(narrow), games_to, sets_to, float(replays),
		ball.p.x, ball.p.y, ball.p.z, ball.v.x, ball.v.y, ball.v.z, ball.s.x, ball.s.y, ball.s.z, ball.kick, float(dip) + 2.0 * float(sure), float(ball.tired), bite, attack])
	for q in pl:
		q.save(a)
	return a

func load(a: PackedFloat64Array) -> void:
	tick = int(a[0]); ph = int(a[1]) as Ph; pt = int(a[2])
	pts = [int(a[3]), int(a[4])]; games = [int(a[5]), int(a[6])]; sets = [int(a[7]), int(a[8])]
	tb = a[9] > 0.5; tb_first = int(a[10]); srv_team = int(a[11]); srv_idx = [int(a[12]), int(a[13])]
	faults = int(a[14]); gold_side = int(a[15]); last_team = int(a[16]); last_slot = int(a[17]); last_kind = int(a[18])
	bounces = int(a[19]); walled = a[20] > 0.5; crossed = a[21] > 0.5; exited = int(a[22]); is_serve = a[23] > 0.5
	must_bounce = a[24] > 0.5; cord = a[25] > 0.5; rally = int(a[26]); winner = int(a[27]); why = int(a[28]) as Why; hot = int(a[29])
	traj = int(a[30]); duel = a[31] > 0.5; narrow = a[31] > 1.5; games_to = int(a[32]); sets_to = int(a[33]); replays = a[34] > 0.5
	ball.p = Vector3(a[35], a[36], a[37]); ball.v = Vector3(a[38], a[39], a[40]); ball.s = Vector3(a[41], a[42], a[43]); ball.kick = a[44]; dip = int(a[45]) & 1 != 0; sure = int(a[45]) & 2 != 0; ball.tired = a[46] > 0.5; bite = a[47]; attack = a[48]
	for i in 4:
		pl[i].load(a, 49 + i * Pl.SIZE)
	_path_traj = -1
	T.half_w = T.WIDTHS[int(narrow)]

# ------------------------------------------------------------------ main step

func step(inputs: Array) -> void:
	tick += 1
	if pt < 0:                   # on hold: somebody's connection is gone
		_walk_to_spots()
		return
	pt += 1
	_moved = false
	for i in 4:
		if pl[i].on:
			_player(i, inputs[i])
	_separate()
	_moved = true
	match ph:
		Ph.RESET:
			_walk_to_spots()
			if pt >= T.RESET_T:
				_spots(true)
				_go(Ph.SERVE)
				ev("ready", {"slot": server()})
		Ph.SERVE:
			_hold_ball()
		Ph.TOSS:
			_step_ball()
			if pt > 70:            # never swung: catch it and start again
				_go(Ph.SERVE)
		Ph.RALLY:
			_step_ball()
			_judge_limits()
		Ph.POINT:
			_step_ball()
			if pt >= (T.REPLAY_T if hot > 0 and replays else T.POINT_T):
				_next_point()
		Ph.OVER:
			_step_ball()
	for i in 4:
		if pl[i].on:
			_settle(i)

func _go(p: Ph) -> void:
	ph = p
	pt = 0

# ------------------------------------------------------------------ point set-up

func spot(i: int) -> Vector3:
	var tm := team(i)
	var z := zs(tm)
	var sx := serve_x()
	if tm == srv_team:
		if i == server():
			return Vector3(sx * 1.6, 0, z * 7.5)
		return Vector3(-sx * 2.4, 0, z * 2.6)
	if i == receiver():
		return Vector3(-sx * minf(2.9, T.half_w - 1.2), 0, z * 8.2)
	return Vector3(sx * 2.4, 0, z * 7.2)

func _spots(snap: bool) -> void:
	for i in 4:
		if snap:
			pl[i].p = spot(i)
			pl[i].v = Vector3.ZERO
	ball.v = Vector3.ZERO

func _walk_to_spots() -> void:
	for i in 4:
		var q := pl[i]
		if not q.on:
			continue
		var left := maxi(1, T.RESET_T - pt)
		var d := spot(i) - q.p
		var stepv := d / left
		if left > 12:
			stepv = d.limit_length(0.16) if d.length() / left < 0.16 else stepv
		q.p += stepv
		q.v = stepv * T.HZ

func _in_hand() -> void:
	ball.p = pl[server()].p + Vector3(0.35 * zs(srv_team), 0.95, -0.45 * zs(srv_team))
	ball.v = Vector3.ZERO
	ball.s = Vector3.ZERO
	ball.kick = 0.0
	ball.tired = false

func _hold_ball() -> void:
	var q := pl[server()]
	_in_hand()
	if pt > T.SERVE_CLOCK:       # nobody home: the serve plays itself so a match can never stall
		q.charge = 0.3
		q.b = Inp.FLAT
		q.ax = -serve_x() * 0.5
		q.az = 0.6
		q.err = 0
		_toss()
		ball.p.y = 0.8
		_hit(server())

func _toss() -> void:
	_in_hand()                   # a button held since before the serve tosses at once, with the ball still lying where the last point ended
	ball.v = Vector3(0, -2.4, 0)
	traj += 1
	_go(Ph.TOSS)

func _next_point() -> void:
	faults = 0
	gold_side = 0
	var w := winner
	winner = -1
	hot = 0
	if w >= 0:
		_award(w)
	if ph != Ph.OVER:
		_start_reset()

func _start_reset() -> void:
	why = Why.NONE
	_go(Ph.RESET)
	for q in pl:
		if q.st != Pl.IDLE:
			q.st = Pl.IDLE
			q.t = 0
		q.b = 0

## Everybody goes back to their places and waits there until pt is 0 again. The clock runs on, so the network stays in step.
func hold() -> void:
	_start_reset()
	pt = -1

func _award(w: int) -> void:
	pts[w] += 1
	var l := 1 - w
	if tb:
		if pts[w] >= 7 and pts[w] - pts[l] >= 2:
			_game(w)
		else:
			var n := pts[0] + pts[1]
			if n % 2 == 1:
				srv_idx[srv_team] = 1 - srv_idx[srv_team]
				srv_team = 1 - srv_team
	elif pts[w] >= 4:            # golden point: 4 always wins
		_game(w)

func _game(w: int) -> void:
	var l := 1 - w
	pts = [0, 0]
	games[w] += 1
	ev("game", {"team": w})
	if tb:
		srv_team = 1 - tb_first
	else:
		srv_idx[srv_team] = 1 - srv_idx[srv_team]
		srv_team = 1 - srv_team
	if (games[w] >= games_to and games[w] - games[l] >= 2) or tb:
		tb = false
		sets[w] += 1
		ev("set", {"team": w})
		if sets[w] >= sets_to:
			winner = w
			ev("match", {"team": w})
			_go(Ph.OVER)
			return
		games = [0, 0]
	elif games[0] == games_to and games[1] == games_to:
		tb = true
		tb_first = srv_team
		ev("tiebreak")

# ------------------------------------------------------------------ rules

func _end(w: int, y: Why) -> void:
	if ph != Ph.RALLY:
		return
	winner = w
	why = y
	hot = 0
	if w == last_team:
		if last_slot >= 0:
			pl[last_slot].winners += 1
		if last_kind == T.K.SAVE or exited > 0 or rally >= 14:
			hot = 1
	elif last_slot >= 0:
		pl[last_slot].errors += 1
		if rally >= 18:
			hot = 1
	_go(Ph.POINT)
	ev("point", {"team": w, "why": y, "hot": hot, "slot": last_slot, "kind": last_kind, "rally": rally})

func _fault(y: Why) -> void:
	faults += 1
	if faults >= 2:
		_end(1 - srv_team, Why.FAULTS)
		return
	ev("fault", {"why": y})
	_start_reset()
	pt = T.RESET_T / 3

func _step_ball() -> void:
	for i in T.SUB:
		var z0 := ball.p.z
		var y0 := ball.v.y
		var e := ball.step(T.DT / T.SUB)
		if (z0 > 0.0) != (ball.p.z > 0.0):
			if ph == Ph.RALLY:
				crossed = zs(last_team) * ball.p.z < 0.0
		if e == Ball.MESH:
			traj += 1
		if e != Ball.NONE:
			ev("ball", {"hit": e, "p": ball.p, "n": ball.n, "speed": maxf(absf(y0) if e == Ball.FLOOR else 0.0, ball.v.length())})
			if ph == Ph.RALLY:
				_judge(e)
			elif ph == Ph.TOSS and e == Ball.FLOOR and pt > 40:
				_go(Ph.SERVE)

func _judge(e: int) -> void:
	var l := last_team
	var r := 1 - l
	var on_r := zs(r) * ball.p.z > 0.0
	match e:
		Ball.CORD:
			cord = true
			traj += 1
		Ball.NET:
			traj += 1
		Ball.EXIT:
			if on_r and bounces >= 1 and exited == 0:
				exited = 1 if absf(ball.p.x) >= T.half_w else 2
				var smash := last_kind in [T.K.SMASH, T.K.KICK, T.K.RULO, T.K.BAJADA, T.K.VIBORA, T.K.JUMP]
				if smash and last_slot >= 0:
					pl[last_slot].outs += 1
				ev("exit", {"kind": exited, "smash": smash, "slot": last_slot, "p": ball.p})
		Ball.GLASS, Ball.MESH:
			if is_serve:
				if bounces == 0:
					_fault(Why.OUT)
				elif e == Ball.MESH and bounces == 1 and not walled:
					_fault(Why.MESH)
				else:
					walled = true
				return
			if on_r and bounces == 0 and crossed:
				_end(r, Why.OUT)
			elif bounces == 0 and not on_r and not crossed and e == Ball.MESH:      # a smash that came back over the net may touch our fence
				_end(r, Why.MESH)
			else:
				walled = true
		Ball.FLOOR:
			var ins := Ball.inside(ball.p)
			if is_serve and bounces == 0:
				var good := ins and on_r and absf(ball.p.z) <= T.SERVICE + T.R and ball.p.x * serve_x() < T.R
				if good and cord:
					ev("let")
					_start_reset()
					pt = T.RESET_T / 3
				elif good:
					bounces = 1
				else:
					_fault(Why.OUT if crossed else Why.NET)
				return
			if bounces == 0:
				if ins and on_r:
					bounces = 1
				elif not crossed or not on_r:
					_end(r, Why.NET)
				else:
					_end(r, Why.OUT)
			else:
				if exited == 1:
					_end(l, Why.X3)
				elif exited == 2:
					_end(l, Why.X4)
				elif not on_r:
					_end(l, Why.BACK)
				else:
					bounces = 2
					_end(l, Why.DOUBLE if last_kind == T.K.SERVE or rally < 2 else Why.OUTPLAYED)

func _judge_limits() -> void:
	if ph == Ph.RALLY and (pt > 60 * 12 or absf(ball.p.x) > 40.0 or absf(ball.p.z) > 40.0):
		if bounces == 0:
			_end(1 - last_team, Why.OUT)
		else:
			_end(last_team, Why.X4 if exited == 2 else Why.OUTPLAYED)

## May this team strike the ball right now?
func playable(slot: int) -> bool:
	var tm := team(slot)
	if ph != Ph.RALLY or tm == last_team or bounces > 1 or not (crossed or exited > 0):
		return false
	if must_bounce and (bounces == 0 or slot != receiver()) or sure and Ball.inside(ball.p):
		return false
	return ball.p.z * zs(tm) > -0.05 or _my_side(ball.p, zs(tm))

# ------------------------------------------------------------------ players

func _player(i: int, inp: int) -> void:
	var q := pl[i]
	var tm := team(i)
	var z := zs(tm)
	var btn := Inp.btn(inp)
	var press := btn & ~q.prev
	q.prev = btn
	q.t += 1
	if q.emote_t > 0:
		q.emote_t -= 1
	elif press & Inp.EMOTE:
		q.emote = (btn & Inp.EMOTE) >> 6
		q.emote_t = 130
		ev("emote", {"slot": i, "id": q.emote})
	if q.dash_cd > 0:
		q.dash_cd -= 1
	if q.split > 0:
		q.split -= 1
	if q.flat > 0:
		q.flat -= 1
	if ph == Ph.RESET:
		q.mash = 0
		return
	if press & Inp.SHOT:
		q.mash = mini(q.mash + 1, 4) if ph == Ph.RALLY and tick - q.tap_at < T.MASH_T else 0
		q.tap_at = tick
	if ph == Ph.SERVE and golden() and faults == 0 and tm != srv_team and press & Inp.LOB:
		gold_side = 1 - gold_side
		_go(Ph.RESET)
		pt = T.RESET_T / 2
		ev("gold", {"side": gold_side})
		return

	var serving := (ph == Ph.SERVE or ph == Ph.TOSS) and i == server()
	var mv := Inp.move(inp)
	var aim := Inp.aim(inp)

	# --- shot state machine
	match q.st:
		Pl.IDLE:
			if btn & Inp.SHOT and ph != Ph.OVER and (press & Inp.SHOT or q.t > 2) and (serving or ph == Ph.RALLY):
				q.st = Pl.CHARGE
				q.t = 0
				q.charge = 0.0
				q.lost = 0
				q.b = _pick(btn)
				if serving and ph == Ph.SERVE:
					_toss()
		Pl.CHARGE:
			var held := q.t
			if ph == Ph.RALLY:                   # waiting with the racket up is fine, but it counts from their hit on
				held = 0 if tm == last_team else (pt + T.TAP if q.t > pt else q.t)
				if tm == last_team:
					q.lost = 0
				held -= q.lost
				q.charge = fill(float(held - T.TAP) / (q.need - T.TAP))
				if q.dash == T.DASH_T - 1:       # dashed a tick ago: it costs the same from a full arc as from a half one
					var cost := maxi(0, held - T.TAP) - roundi(filled(q.charge - T.DASH_COST) * (q.need - T.TAP))
					q.lost += cost
					held -= cost
			q.charge = fill(float(held - T.TAP) / (q.need - T.TAP))
			if btn & Inp.SHOT:
				q.b = _pick(btn & (q.b | Inp.TOUCH)) if btn & q.b & Inp.SHOT else _pick(btn)
			else:
				q.b = (q.b & Inp.SHOT) | (btn & Inp.TOUCH) | (q.b & Inp.TOUCH)
				q.ax = aim.x
				q.az = aim.y
				_plan(i)
		Pl.SWING:
			if q.hit_at > 0 and tick == q.hit_at:
				if _reachable(q) and (playable(i) or (serving and ph == Ph.TOSS)):
					_hit(i)
					q.rec = T.RECOVER_BIG if q.over else (4 if q.charge <= 0.0 else T.RECOVER)
				else:
					q.rec = maxi(T.RECOVER, T.MISS_REC - 1 - q.t) + T.MASH_REC * q.mash
				if q.jump:
					q.rec = T.JUMP_REC
					q.v = q.v.limit_length(1.5)
				q.st = Pl.RECOVER
				q.t = 0
			elif q.hit_at == 0 and q.t > T.LEAD + 3:
				q.st = Pl.RECOVER
				q.t = 0
				q.rec = T.JUMP_REC if q.jump else T.MISS_REC - 1 - (T.LEAD + 4) + T.MASH_REC * q.mash
		Pl.RECOVER:
			if q.t > q.rec:
				q.st = Pl.IDLE
				q.t = 3

	# --- movement
	var maxs := T.SPEED_1V1 if duel and not narrow else T.SPEED
	var hurry := 1.0
	if exited == 1 and ph == Ph.RALLY and tm != last_team:
		hurry = T.ADRENALINE
		maxs *= hurry
	if q.split > 0:
		maxs *= T.SPLIT_BOOST
	if q.flat > 0:
		maxs *= T.FLAT_SLOW
	var back := 1.0
	if ph == Ph.RALLY and tm != last_team and bounces == 0 and mv.y * z > 0.0 and absf(q.p.x) < T.half_w:
		back = lerpf(1.0, T.BACKPEDAL, mv.y * z / maxf(mv.length(), 0.01))
	maxs *= back
	if q.st == Pl.CHARGE:
		maxs *= T.CHARGE_SLOW
	elif q.st == Pl.RECOVER:
		maxs *= 0.35
	if q.dash == 0 and press & Inp.DASH and q.dash_cd == 0 and q.flat == 0 and mv.length() > 0.2 and not serving and q.st != Pl.SWING:
		q.dash = T.DASH_T
		q.dash_cd = T.DASH_CD
		var way := Vector3(mv.x, 0, mv.y).normalized()
		q.v = way * clampf(q.v.dot(way) + T.DASH_ADD, T.DASH_SPEED, T.DASH_TOP) * back
		ev("dash", {"slot": i})
	if q.dash > 0:
		q.dash -= 1
		if q.dash == 0 and q.st != Pl.IDLE:      # on the run it fades out by itself
			q.v = q.v.limit_length(maxs)
	elif q.st == Pl.SWING:
		if q.hit_at > tick + T.STEP_T and not q.jump:
			q.v *= 0.8
		elif q.hit_at > tick:
			var ideal := _stand(q, Vector3(q.hx, q.hy, q.hz), z)
			var d := ideal - q.p
			q.v = (d * T.HZ / float(q.hit_at - tick)).limit_length(T.JUMP_LEAP if q.jump else T.GLIDE)
		else:
			q.v *= 0.8
	else:
		q.v = steer(q.v, Vector3(mv.x, 0, mv.y) * maxs, hurry)
	if serving:
		q.v.z = 0.0
		if ph == Ph.TOSS:
			q.v.x = 0.0
	_collide(q, z, serving)

func _pick(btn: int) -> int:
	for k in [Inp.LOB, Inp.TOP, Inp.SLICE, Inp.FLAT]:
		if btn & k:
			return k | (btn & Inp.TOUCH)
	return Inp.FLAT

func _collide(q: Pl, z: float, serving: bool) -> void:
	var o := q.p
	var n := q.p + q.v * T.DT
	if serving:
		var sx := serve_x()
		n.x = sx * clampf(n.x * sx, 0.45, T.half_w - 0.6)
		q.p = n
		return
	var wall := T.half_w - T.P_RADIUS
	var out := T.half_w + T.P_RADIUS
	var back := T.HALF_L + T.P_RADIUS
	var ax := absf(o.x)
	var sgn := signf(o.x)
	n.x = clampf(n.x, -T.OUT_X, T.OUT_X)
	n.z = clampf(n.z, -T.OUT_Z, T.OUT_Z)
	if ax >= out or absf(o.z) >= back:               # outside: all the way round, but back in only through the own doorway
		var home := n.z * z > 0.45 and n.z * z < T.DOOR - 0.25 and ax >= out
		if absf(n.x) < out and absf(n.z) < back and not home:
			if ax >= out:
				n.x = sgn * out
			else:
				n.z = signf(o.z) * back
		q.p = n
		return
	var az := clampf(n.z * z, 0.45, 9.55)
	if ax > wall and ax < out:                       # standing in the doorway
		az = clampf(az, 0.45, T.DOOR - 0.25)
	elif az > T.DOOR - 0.2:
		if ax <= wall:
			if absf(n.x) > wall:
				n.x = signf(n.x) * wall
				if exited == 1 and signf(ball.p.x) == signf(n.x):   # slide along the fence to the door
					az = maxf(az - T.SPEED * T.DT, 0.45)
		else:
			n.x = sgn * maxf(absf(n.x), out)
	n.z = az * z
	q.p = n

func _separate() -> void:
	var srv := server() if ph == Ph.SERVE or ph == Ph.TOSS else -1      # a partner cannot shove the server off the line
	for t in 2:
		var a := pl[t * 2]
		var b := pl[t * 2 + 1]
		if a.on and b.on and ph != Ph.RESET:
			var d := b.p - a.p
			var l := d.length()
			if l < 0.75:
				var push := (d / l if l > 0.01 else Vector3.RIGHT) * (0.75 - l) * 0.5
				if srv != t * 2: a.p = _nudge(a.p, a.p - push, zs(t))
				if srv != t * 2 + 1: b.p = _nudge(b.p, b.p + push, zs(t))

func _nudge(o: Vector3, n: Vector3, z: float) -> Vector3:
	if absf(o.x) < T.half_w:
		return Vector3(clampf(n.x, -T.half_w + T.P_RADIUS, T.half_w - T.P_RADIUS), 0, z * clampf(n.z * z, 0.45, 9.55))
	return o

## Where to stand to meet a ball at b with the current swing side.
func _stand(q: Pl, b: Vector3, z: float) -> Vector3:
	var lat := (0.28 if q.over else T.LAT) * q.side * z      # right hand is +x for team 0
	return Vector3(b.x - lat, 0, b.z + z * (0.3 if q.over else T.FWD))

## Nothing but air between someone at a and a ball at b? No racket goes through the glass or the fence, only through the doorways.
static func in_reach(a: Vector3, b: Vector3) -> bool:
	if Ball.inside(a) and Ball.inside(b):
		return true
	for sx: float in [-T.half_w, T.half_w]:
		if (a.x < sx) != (b.x < sx):
			var zc := absf(lerpf(a.z, b.z, (sx - a.x) / (b.x - a.x)))
			if zc > T.DOOR and zc < T.HALF_L:
				return false
	for sz: float in [-T.HALF_L, T.HALF_L]:
		if (a.z < sz) != (b.z < sz) and absf(lerpf(a.x, b.x, (sz - a.z) / (b.z - a.z))) < T.half_w:
			return false
	return true

func _reachable(q: Pl) -> bool:
	return in_reach(q.p, ball.p) and Vector2(ball.p.x - q.hx, ball.p.z - q.hz).length() < 0.5 and absf(ball.p.y - q.hy) < 0.5

## Is this side of the net fine for hitting? A ball that has left the cage may be chased round to the other half.
func _my_side(b: Vector3, z: float) -> bool:
	if sure and Ball.inside(b):
		return false
	return b.z * z > 0.05 or exited > 0 and not Ball.inside(b)

## Cost of meeting the ball at b from position p; ~0 is ideal. Fills over/side on q-like values.
static func swing_cost(b: Vector3, p: Vector3, z: float, over: bool, volley: bool) -> float:
	var df := (p.z - b.z) * z - (0.3 if over else T.FWD)
	if over:
		return 0.55 * (absf(b.y - T.Y_OVER) + 0.35 * absf(df) + 0.6 * maxf(0.0, df - 0.4))      # too far back: let it drop closer first
	return absf(df) + 0.3 * absf(b.y - (T.Y_VOLLEY if volley else clampf(b.y, T.Y_GROUND, T.HIGH[1])))      # after the bounce anything up to the head is as good

## How far out of reach a ball at b is, k ticks from now; below 0 they get to it.
func _far(q: Pl, b: Vector3, k: int, z: float) -> float:
	q.over = b.y > T.OVER_MIN
	q.side = 1 if q.over or (b.x - q.p.x) * z > -0.12 else -1
	var gap := _stand(q, b, z) - q.p
	if q.over and gap.z * z < 0.0:
		gap.z *= T.OVER_BACK[1]
	return gap.length() - T.GLIDE * mini(k, T.STEP_T) * T.DT - (T.REACH_OVER if q.over else T.REACH)

## How well someone standing at p meets a ball at b, k ticks from now: 1 is perfect, 0 a full stretch, -1 out of reach.
static func feet_at(p: Vector3, b: Vector3, k: int, z: float, over: bool) -> float:
	var side := 1.0 if over or (b.x - p.x) * z > -0.12 else -1.0
	var gap := Vector2(b.x - (0.28 if over else T.LAT) * side * z - p.x, b.z + z * (0.3 if over else T.FWD) - p.z)
	var stretch := gap
	if over and gap.y * z < 0.0:
		gap.y *= T.OVER_BACK[0]
		stretch.y *= T.OVER_BACK[1]
	var step_ := T.GLIDE * clampi(k, 0, T.STEP_T) * T.DT
	if stretch.length() - step_ >= (T.REACH_OVER if over else T.REACH):
		return -1.0
	var set_: float = T.SET[int(over)]                               # an overhead forgives less
	step_ = T.GLIDE * T.STEP_T * T.DT                                # the perfect spot stays the same size until the ball is there, so the light never goes out under them
	return clampf(1.0 - (gap.length() - step_ - set_) / ((T.REACH - set_) * (0.7 if over else 1.0)), 0.0, 1.0)

## The share of its pace a flat smash gets from the backswing.
static func swing_pace(charge: float) -> float:
	var x := clampf(charge, 0.0, 1.0) * 4.0
	var n := mini(int(x), 3)
	return lerpf(T.SMASH_SWING[n], T.SMASH_SWING[n + 1], x - n)

## The button was released: look ahead along the ball's real path and commit to a contact tick.
func _plan(i: int) -> void:
	var q := pl[i]
	var z := zs(team(i))
	q.st = Pl.SWING
	q.t = 0
	q.hit_at = 0
	q.err = 0
	q.jump = false
	if ph == Ph.TOSS and i == server():
		_plan_serve(q)
		ev("swing", {"slot": i, "ok": q.hit_at > 0, "over": false})
		return
	var ok := ph == Ph.RALLY and team(i) != last_team and (not must_bounce or i == receiver())
	if ok and _plan_jump(i):
		return
	_tmp.copy_from(ball)
	var tr: Array[Vector3] = []
	var bn := bounces
	var pb := PackedByteArray()
	var cr := crossed
	for k in T.EARLY + 1:
		tr.append(_tmp.p)
		var legal := bn <= 1 and (bn == 1 or not must_bounce) and (cr or exited > 0) and _my_side(_tmp.p, z) and in_reach(q.p, _tmp.p)
		pb.append((1 if legal else 0) | (2 if bn == 0 else 0))
		for s in T.SUB:
			var z0 := _tmp.p.z
			if _tmp.step(T.DT / T.SUB) == Ball.FLOOR:
				bn += 1
			if (z0 > 0.0) != (_tmp.p.z > 0.0):
				cr = not cr
	var best := -1
	var bc := 99.0
	if ok:
		q.over = tr[T.LEAD].y > T.OVER_MIN
		var vol := pb[T.LEAD] & 2 != 0
		var costs := PackedFloat32Array()
		for k in tr.size():
			var c := 99.0
			if k >= T.LEAD_MIN and pb[k] & 1 and tr[k].y < T.Y_MAX:
				c = swing_cost(tr[k], q.p, z, q.over, vol)
			costs.append(c)
			bc = minf(bc, c)
		for k in tr.size():      # among equally good ticks take the one closest to ideal
			if costs[k] < 99.0 and costs[k] <= bc + 0.05 and (best < 0 or absi(k - T.LEAD) < absi(best - T.LEAD)):
				best = k
	var due := best                  # the moment they were shown; the timing is measured by it
	if ph == Ph.RALLY:
		var k := best_contact(i, 90)
		due = k if k >= 0 and k < tr.size() else best
		if q.meet > 0 and q.meet_tr == traj:
			due = q.meet - tick
			k = maxi(due, T.LEAD_MIN)                # let go too late for it: the racket still comes, but behind the ball
		if k >= 0 and k < tr.size() and pb[k] & 1:
			best = k
			if _far(q, tr[k], k, z) >= 0.0:          # not standing where that would be: the nearest moment they do get to it
				for j in range(T.LEAD_MIN, tr.size()):
					if pb[j] & 1 and tr[j].y < T.Y_MAX and _far(q, tr[j], j, z) < -0.03 and (best == k or absi(j - k) < absi(best - k)):
						best = j
	if best >= 0:
		var b := tr[best]
		q.over = b.y > T.OVER_MIN
		var rel := (b.x - q.p.x) * z
		q.side = 1 if rel > -0.12 else -1
		if q.over:
			q.side = 1
		q.hx = b.x; q.hy = b.y; q.hz = b.z
		var feet := feet_at(q.p, b, best, z, q.over)
		q.last_q = maxf(feet, 0.0)                                   # footwork quality
		if feet >= 0.0:
			q.hit_at = tick + best
			q.err = due - T.LEAD
			if lit(i, 0.1):
				q.last_q = 1.0
	var why := ""
	if q.hit_at == 0:
		q.hx = q.p.x + 0.7 * z; q.hy = 1.0; q.hz = q.p.z - 0.4 * z
		why = _why_missed(i)
	ev("swing", {"slot": i, "ok": q.hit_at > 0, "over": q.over, "why": why})

## Why a swing finds nothing: a ball still on its way, one already going away from them, or one they cannot get to.
func _why_missed(i: int) -> String:
	if ph != Ph.RALLY or team(i) == last_team:
		return "OUT OF REACH"
	if best_contact(i, 90) > T.EARLY:
		return "TOO EARLY"
	var to := pl[i].p - ball.p
	if Vector2(to.x, to.z).length() < 3.0 and ball.v.x * to.x + ball.v.z * to.z < 0.0:
		return "TOO LATE"
	return "OUT OF REACH"

## The serve goes by the clock since the press. Let go far too early the racket waits for the ball to come up from its bounce.
func _plan_serve(q: Pl) -> void:
	var k := maxi(T.LEAD, T.SERVE_UP - pt)
	_tmp.copy_from(ball)
	for n in k * T.SUB:
		_tmp.step(T.DT / T.SUB)
	q.over = false
	q.side = 1
	q.last_q = 1.0
	q.err = T.SERVE_AT - pt
	q.hx = _tmp.p.x; q.hy = _tmp.p.y; q.hz = _tmp.p.z
	if pt <= T.SERVE_SWEEP - 10:           # later it is about to bounce again: no serve, once more
		q.hit_at = tick + k

## A swing near the net, under a kick smash that is about to fly home over it: up in the air. False if this is none.
## Under one on its way home there is no other shot, so letting go far too early is a jump that misses.
func _plan_jump(i: int) -> bool:
	if bounces != 1:
		return false
	var q := pl[i]
	var z := zs(team(i))
	var js := jump_spot(i)
	if js[3] == Vector3.ZERO:
		js = _jump_passed(i)
	if not _in_jump(q, js) or js[0] > T.EARLY and ball.v.z * z >= 0.0:      # still on its way to the glass it is an ordinary ball
		return false
	var b: Vector3 = js[2]
	var off := _jump_off(q, js)
	q.jump = true
	q.over = true
	q.side = 1 if (b.x - q.p.x) * z > -0.12 else -1
	q.hx = b.x; q.hy = b.y; q.hz = b.z
	q.err = js[0] - T.LEAD
	q.last_q = 0.9 * minf(1.0, (T.JUMP_REACH - off) / (T.JUMP_REACH - T.JUMP_NEAR))
	if _can_tap(q, js):
		q.last_q = 1.0
	if q.err <= T.JUMP_SOON and q.err >= -T.JUMP_LATE:
		q.hit_at = tick + maxi(js[0], 1)
	ev("swing", {"slot": i, "ok": q.hit_at > 0, "over": true, "why": "" if q.hit_at > 0 else ("TOO EARLY" if q.err > 0 else "TOO LATE")})
	return true

## A release at the last moment: the ball is past the net side of the jumping place, but by no more than a tick.
func _jump_passed(i: int) -> Array:
	var z := zs(team(i))
	var b := path_at(0)                         # in the middle of a tick this is already where the ball goes next, which jump_spot counts from
	var at := b.z * z
	var per := -ball.v.z * z * T.DT             # m a tick towards the net
	if bounces != 1 or exited > 0 or is_serve or per <= 0.0 or at > T.JUMP_Z or at <= maxf(0.05, T.JUMP_Z - per - 0.01) or b.y < T.JUMP_LOW or b.y > T.JUMP_TOP or absf(b.x) >= T.half_w - 0.3:
		return [-1, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	var s := Vector3(b.x, 0, b.z + 0.3 * z)
	return [-roundi((_jump_depth(i, z) - T.JUMP_Z) / per), s, b, s]      # from further back it went past them that much earlier

## How far from the net this one would meet it: over their head.
func _jump_depth(slot: int, z: float) -> float:
	return clampf(pl[slot].p.z * z - 0.3, T.JUMP_Z, T.JUMP_BACK)

## Is this player near enough the net to jump for it?
func _in_jump(q: Pl, js: Array) -> bool:
	return js[3] != Vector3.ZERO and _off_spot(q, js[3]) <= T.JUMP_REACH

## How far off the place: from under the ball, or from right at the net, whichever is nearer.
static func _jump_off(q: Pl, js: Array) -> float:
	return minf(_off_spot(q, js[1]), _off_spot(q, js[3]))

## Close enough to the net, and to the way of the ball, to win the point with it?
static func _can_tap(q: Pl, js: Array) -> bool:
	return absf(q.p.z) <= T.TAP_NEAR and _jump_off(q, js) < T.JUMP_NEAR

## Where this jump sends the ball: 0 only back over the net, 1 out over a side, 2 out over their back wall.
static func tap_out(q: Pl) -> int:
	if not q.jump or q.last_q < 1.0 or q.err > T.JUMP_OK[0] or q.err < -T.JUMP_OK[1]:
		return 0
	return 1 if q.hy > T.TAP_HIGH else 2

## The side a tap leaves over: where it is aimed, or else the nearer one.
static func tap_way(q: Pl) -> float:
	return signf(q.ax) if absf(q.ax) > T.TAP_AIM else (1.0 if q.hx >= 0.0 else -1.0)

static func _off_spot(q: Pl, s: Vector3) -> float:
	return Vector2(s.x - q.p.x, s.z - q.p.z).length()

## One tick of running with weight: quick first steps, slow to top speed, and a turn first has to lose the old direction.
static func steer(v: Vector3, want: Vector3, hurry := 1.0) -> Vector3:
	var u := want.length()
	if u < 0.1:
		return v.move_toward(Vector3.ZERO, T.BRAKE * hurry * T.DT)
	var dir := want / u
	var along := v.dot(dir)
	var a := T.BRAKE if along < 0.0 or along > u else (T.ACCEL if along < T.EASY else T.ACCEL_TOP)
	return (v - dir * along).move_toward(Vector3.ZERO, T.BRAKE * hurry * T.DT) + dir * move_toward(along, u, a * hurry * T.DT)

func shot_kind(q: Pl, tm: int, serving: bool) -> int:
	var touch := q.b & Inp.TOUCH != 0
	var c := q.charge
	if serving:
		return T.K.SERVE
	if q.jump:
		return T.K.JUMP
	if absf(q.p.x) > T.half_w:
		return T.K.SAVE
	var low := bounces > 0 and not walled and ball.p.y < T.BOUNCE_SMASH and not q.b & (Inp.LOB | Inp.SLICE | Inp.TOUCH)      # it only came up to the head: nothing to smash
	if q.over and not low:
		if q.b & Inp.LOB:
			return T.K.LOB
		if touch:
			return T.K.DROP
		if q.b & Inp.SLICE:
			return T.K.VIBORA if c >= T.VIBORA_FROM else T.K.BANDEJA
		if walled and bounces > 0:
			return T.K.BAJADA
		if q.b & Inp.TOP:
			return T.K.RULO if machine < 0.0 and rulo_depth(ball.p, zs(tm), Vector2(q.ax, q.az)) > 0.0 else T.K.KICK
		return T.K.KICK if machine < 0.0 and is_x4(absf(q.p.z), q.az * T.HALF_L) else T.K.SMASH
	if q.b & Inp.LOB:
		return T.K.LOB
	if touch:
		return T.K.DROP if q.b & Inp.SLICE else T.K.CHIQUITA
	if _pushes(q):
		return T.K.SLICE
	if c <= 0.0:
		return T.K.BLOCK
	if bounces == 0:
		return T.K.VOLLEY
	if walled and ball.p.y > T.BAJADA_Y and not q.b & Inp.SLICE:
		return T.K.BAJADA
	return T.K.SLICE if q.b & Inp.SLICE else T.K.FLAT

## The answer to a chiquita or a drop shot: slice takes the pace out and pushes it back at a normal height, anything else has to lift it.
func _pushes(q: Pl) -> bool:
	return q.b & Inp.SHOT == Inp.SLICE and last_kind in [T.K.CHIQUITA, T.K.DROP] and not q.over and not walled and absf(ball.p.z) < T.SERVICE

## From outside, is the straight way from a to b through the open doorway?
static func door_open(a: Vector3, b: Vector3) -> bool:
	var w := signf(a.x) * T.half_w
	return absf(a.x) > T.half_w and absf(b.x) < T.half_w and absf(lerpf(a.z, b.z, (w - a.x) / (b.x - a.x))) < T.DOOR - 0.15

## Someone standing outside on their half may drive the ball straight into the net: it drops dead on their side.
## p is where the player stands, with a clear way from there; for the ball itself see _hit.
static func net_kill(p: Vector3, z: float, aim: Vector2) -> bool:
	return p.z * z < 0.0 and aim.y <= T.NET_AIM and door_open(p, Vector3(aim.x * T.half_w * 0.93, 0, 0))

## From outside on their half every button does the same. Is the fence in the way of this aim? Then the ball is lobbed over it. a is where it is struck.
static func over_fence(a: Vector3, z: float, aim: Vector2) -> bool:
	return not door_open(a, Vector3(aim.x * T.half_w * 0.93, 0, -z * clampf(aim.y * T.HALF_L, T.SAVE_MIN, 9.0)))

## How deep a rulo bounces, or 0 if this is none: only an aim whose line meets the side fence counts. If it meets the side glass, it is a normal kick smash.
static func rulo_depth(b: Vector3, z: float, aim: Vector2) -> float:
	var dx := T.half_w - T.RULO_IN - b.x * signf(aim.x)
	if absf(aim.x) < T.RULO_AIM or dx < 0.5:
		return 0.0
	var side := T.RULO_IN / dx
	var most := (5.6 - side * b.z * z) / (1.0 + side)
	var d := maxf(aim.y * T.HALF_L, 2.4)
	return d if d <= most else 0.0

## How full the preparation is after this share of its time: a little quicker at first, a little slower towards the end.
static func fill(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * (1.0 + T.CHARGE_EASE * (1.0 - x))

## The other way round: the share of the time it takes to get there.
static func filled(c: float) -> float:
	var a := 1.0 + T.CHARGE_EASE
	return clampf((a - sqrt(a * a - 4.0 * T.CHARGE_EASE * clampf(c, 0.0, 1.0))) / (2.0 * T.CHARGE_EASE), 0.0, 1.0)

## What the footwork leaves of a shot: 80% a small step off (0.8), 60% where a bad spot begins (T.FOOT_OK), and from there on slowly less.
static func placed(foot: float) -> float:
	if foot > T.FEET_OFF:
		return foot
	return remap(foot, T.FOOT_OK, T.FEET_OFF, T.FEET_BAD, T.FEET_OFF) if foot > T.FOOT_OK else lerpf(T.FEET_0, T.FEET_BAD, foot / T.FOOT_OK)

## How good a shot is, 0..1: how long it was prepared counts most, then where the feet were. `edge` is what a very early or late release leaves of it.
static func quality(prep: float, foot: float, edge := 1.0) -> float:
	return lerpf(T.PREP_0, 1.0, prep) * placed(foot) * edge

## The contact is k ticks away when the button is let go: nearly any moment is as good as any other, only the very ends are not.
static func edge(k: int) -> float:
	return T.EDGE if k < T.LEAD_MIN else lerpf(1.0, T.EDGE, clampf(float(k - T.OPEN) / (T.EARLY - T.OPEN), 0.0, 1.0))

## How hard a ball lets itself be hit: harder when it is slow and between chest and head or already on its way to them, softer near the floor or across the body.
static func ease_of(y: float, v: Vector3, z: float) -> float:
	var sp := v.length()
	var easy := 1.0 - smoothstep(T.EASY_BALL[0], T.EASY_BALL[1], sp)
	var f: float = 1.0 + T.HIGH[2] * smoothstep(T.HIGH[0], T.HIGH[1], y) * easy - T.LOW[2] * (1.0 - smoothstep(T.LOW[0], T.LOW[1], y))
	if v.z * z < 0.0:
		return f * (1.0 + T.WITH)
	return f * (1.0 - T.ACROSS * smoothstep(0.35, 0.8, absf(v.x) / maxf(sp, 0.1)) * (1.0 - easy))

## How hard an attack a ball is that leaves this fast, this far from the net.
static func pressing(speed: float, near: float) -> float:
	return smoothstep(T.PRESS[0], T.PRESS[1], speed) if near < T.SERVICE else 0.0

## What is left of the pace of a drive or volley: defending against a hard attack nobody hammers it straight back, and nobody does with a ball almost on the floor.
static func saved(hard: float, y: float, near: float, glass: bool) -> float:
	var back := smoothstep(T.SERVICE - 2.0, T.SERVICE, near)
	var up := smoothstep(T.PRESS_UP[0], T.PRESS_UP[1], y) if glass else 0.0
	return (1.0 - T.PRESSED * hard * back * (1.0 - up)) * (1.0 - T.SCOOP[2] * (1.0 - smoothstep(T.SCOOP[0], T.SCOOP[1], y)))

## Ticks to a full preparation against a ball just struck at b with speed v: less in a quick exchange at the net, but not against a smash or a vibora.
static func prep_time(kind: int, b: Vector3, v: Vector3, p: Vector3) -> int:
	if kind in T.DANGER or kind == T.K.LOB or absf(p.x) > T.half_w:
		return T.CHARGE_T
	var flight := Vector2(b.x - p.x, b.z - p.z).length() / maxf(Vector2(v.x, v.z).length(), 1.0) * T.HZ
	return roundi(lerpf(clampf(flight * T.QUICK, T.QUICK_T, T.CHARGE_T), T.CHARGE_T, smoothstep(T.SERVICE - 2.0, T.SERVICE + 2.0, absf(p.z))))

## How deep a kick smash struck this far from the net should land to jump highest: the further back, the closer to their glass.
## Right at the net there is a second way: tapped straight down under you, for the x4.
static func kick_best(dist: float, x4 := false) -> float:
	if x4:
		return T.X4_AIM
	return remap(clampf(dist, T.KICK_AIM[0], T.KICK_AIM[2]), T.KICK_AIM[0], T.KICK_AIM[2], T.KICK_AIM[1], T.KICK_AIM[3])

## With the feet right at the net and aimed straight down it can leave over the back, with the flat button just like with the kick smash button.
static func is_x4(feet: float, dep: float) -> bool:
	return feet <= x4_from() and dep <= T.X4_DEEP

static func x4_from() -> float:
	return T.OLD_X4 if _idea() == T.Idea.OLD else T.X4_FROM

static func _idea() -> int:
	return roundi(T.tune.kick_idea)

## Quality an x4 loses when it is struck this far from the net: none right at it, then a little more with every step.
static func x4_loss(dist: float) -> float:
	return maxf(0.0, dist - T.X4_NEAR[0]) * T.X4_NEAR[1]

## The shortest a kick smash struck this far from the net can land and still clear it at full pace.
static func kick_min(dist: float, feet: float) -> float:
	return 1.2 + 0.7 * maxf(0.0, dist - 1.4) if feet <= x4_from() else float(T.SHOT[T.K.KICK][5])

## Idea B: the quality a kick smash needs to leave over the side, landing this deep and struck this far from the net.
static func side_need(dep: float, dist: float) -> float:
	var past := smoothstep(T.KICK_DEEP[0], T.KICK_DEEP[1], dep)
	return T.tune.kick_finish + past * (T.KICK_DEEP[2] + maxf(0.0, dist - T.KICK_DEEP[5]) * T.KICK_DEEP[4]) + maxf(0.0, dep - T.KICK_DEEP[1]) * T.KICK_DEEP[3]

## Idea A: how hard a kick smash of this quality jumps off the floor after flying this far, wherever it is going.
static func jump_of(grade: float, flown: float) -> float:
	var j: Array = T.KICK_JUMPS
	var n := 1
	while n < j.size() - 1 and grade > j[n][0]:
		n += 1
	return remap(grade, j[n - 1][0], j[n][0], j[n - 1][1], j[n][1]) - (flown - T.KICK_TIRED[0]) * T.KICK_TIRED[1]

## Mixed: one row of a table with a line for 1, 3, 5, 7 and 9 m from the net.
static func _zone(tab: Array, dist: float) -> Array:
	var t := clampf((dist - 1.0) / 2.0, 0.0, 4.0)
	var i := mini(int(t), 3)
	return range(4).map(func(k: int) -> float: return lerpf(tab[i][k], tab[i + 1][k], t - i))

## Mixed: the quality lost by landing this deep, struck this far from the net. `wide` is 0 for a straight one, 1 for one that goes for the side.
static func zone_loss(dist: float, dep: float, wide: float) -> float:
	var lost := []
	for tab: Array in [T.ZONES_HOME, T.ZONES_SIDE]:
		var z := _zone(tab, dist)
		if dep > z[2] and tab == T.ZONES_HOME:
			lost.append(T.ZONE_DEEP * minf(1.0, (dep - z[2]) / (z[3] - z[2])))
		else:
			lost.append(T.ZONE_LOSS * maxf(0.0, maxf((z[1] - dep) / (z[1] - z[0]), (dep - z[2]) / (z[3] - z[2]))))
	return lerpf(lost[0], lost[1], wide)

## The quality a kick smash needs to leave over the side, landing this deep and struck this far from the net.
static func x3_need(dep: float, dist: float) -> float:
	match _idea():
		T.Idea.B: return side_need(dep, dist)
		T.Idea.MIXED:
			var t := clampf((dist - 1.0) / 2.0, 0.0, 4.0)
			var i := mini(int(t), 3)
			return T.tune.kick_finish + lerpf(T.ZONE_NEED[i], T.ZONE_NEED[i + 1], t - i)
	return T.tune.kick_finish

## Quality lost by aiming `off` metres deeper (+) or shorter (-) than that.
static func aim_loss(off: float) -> float:
	return T.tune.kick_aim * maxf(0.0, absf(off) - T.KICK_AIM_OK)

## Ticks off the moment that still stop a shot of this kind, hit this well, that arrives with v this far from the net. T.FREE: any moment will do.
static func block_ok(kind: int, hit_q: float, v: Vector3, dist: float, z: float, bounced := false) -> int:
	if kind not in T.DANGER or v.length() < T.TAME or v.z * z <= 0.0:      # not one of those, spent, or off the glass already
		return T.FREE
	if kind == T.K.KICK and bounced:
		return T.FREE
	var d: Array = T.DANGER[kind]
	var near: float = d[2]
	if kind == T.K.VIBORA:
		near *= lerpf(1.0, T.VIBORA_TIGHT[2], clampf((hit_q - T.VIBORA_TIGHT[0]) / (T.VIBORA_TIGHT[1] - T.VIBORA_TIGHT[0]), 0.0, 1.0))
	var full: float = lerpf(lerpf(near, d[3], smoothstep(T.SERVICE - 0.4, T.SERVICE + 0.4, dist)), d[4], smoothstep(T.HARD_BACK - 1.5, T.HARD_BACK, dist))
	var ok := roundi(lerpf(10.0, full, clampf((hit_q - d[0]) / (d[1] - d[0]), 0.0, 1.0)))
	return ok if ok < 10 else T.FREE

## The same for the ball that player i meets k ticks from now.
func room(i: int, k: int) -> int:
	if ph != Ph.RALLY or k < 1 or absf(pl[i].p.x) > T.half_w:
		return T.FREE
	var v := (path_at(k) - path_at(k - 1)) * T.HZ
	return block_ok(last_kind, bite, v, path_at(k).z * zs(team(i)), zs(team(i)), path_bounces(k) > 0)

## What the ball is to player i, seen `ahead` ticks from now: [footwork 0..1 or -1 when it is out of reach, how close the moment is: 1 is let go now: the moment only, wherever the feet are (but a ball that would beat them there stays short of 1), ticks until the very middle of it for a ball that wants the exact one, below 0 once it is late, else T.FREE].
## Most balls take any moment in the last quarter of a second. Only a jump, a real smash and a vibora ask for the right one, and that one builds up.
func cue(i: int, ahead := 0.0) -> Vector3:
	var q := pl[i]
	var foot := 1.0
	var ok := float(T.PERFECT)
	var mid := 0.0                               # the middle of what counts, ticks before the perfect moment
	var k := -1
	if ph == Ph.RALLY:
		k = best_contact(i, 90)
	if k < 0:
		return Vector3(-1, 0, T.FREE)
	if ph == Ph.RALLY:
		var js := jump_spot(i) if bounces == 1 else [-1]
		if js[0] == k:
			foot = 1.0 if _can_tap(q, js) else 0.4
			ok = (T.JUMP_OK[0] + T.JUMP_OK[1]) / 2.0
			mid = (T.JUMP_OK[0] - T.JUMP_OK[1]) / 2.0
		else:
			var b := path_at(k)
			foot = 1.0 if lit(i, 0.1) else feet_at(q.p, b, k, zs(team(i)), b.y > T.OVER_MIN)
			ok = room(i, k)
			if ok >= T.FREE:
				return Vector3(foot, float(k - ahead <= T.OPEN), T.FREE)
	return Vector3(foot, clampf(1.0 - (absf(k - ahead - T.LEAD - mid) - ok - 0.5) / T.RISE, 0.0, 1.0 if ok > 0 or foot > T.FOOT_OK else 0.8), k - ahead - T.LEAD)

## Ticks of timing error that cost something: a perfect hit has none.
static func off_beat(err: int) -> float:
	return maxf(0.0, absf(err) * T.TIMING - T.PERFECT)

func _hit(i: int) -> void:
	var q := pl[i]
	var mash := q.mash
	var tm := team(i)
	var z := zs(tm)
	var serving := ph == Ph.TOSS
	var k := shot_kind(q, tm, serving)
	var pop := not serving and k != T.K.JUMP and k != T.K.SAVE and great_kick() and bounces > 0 and ball.v.y > 0.0      # met while still going up: only a high slow ball
	if pop:
		k = T.K.LOB
	var d: Array = T.SHOT[k]
	var push := k == T.K.SLICE and _pushes(q)
	var aim := Vector2(q.ax, q.az)
	var over_there := k == T.K.SAVE and q.p.z * z < 0.0      # round on their half: it goes where it is aimed, a bad hit only strays from there
	var kill := over_there and net_kill(q.p, z, aim)
	var lob := pop or q.b & Inp.LOB != 0 and k in [T.K.LOB, T.K.SAVE]
	if over_there:
		lob = not kill and over_fence(ball.p, z, aim)
	if k == T.K.SAVE and not lob and not over_there and q.b & Inp.SLICE:      # the soft way back in
		d = [9.0, 13.0, -6.0, 0.0, 0.35, 2.5, 8.0, 0.0, 0.4]
	elif lob:
		d = T.SHOT[T.K.LOB]
	var off_wall := walled and not serving
	var in_speed := ball.v.length()

	# execution. No dice, and a serve and a jump apart no stopwatch either: the same preparation from the same spot is the same shot.
	var c := q.charge
	var sgn := signf(q.err) if q.err != 0 else 1.0
	var far := 1.0 - q.last_q                                 # reaching for it
	var late := 0.0
	var sev := 0.0
	var good := 0.0
	var perfect := false
	if serving:
		var miss := maxi(0, absi(q.err) - T.SERVE_OK)
		c = clampf(1.0 - miss * 0.05, 0.2, 1.0) if q.err > 0 else maxf(1.0 - miss * 0.03, 0.6)
		good = c
		perfect = miss == 0
	elif k == T.K.JUMP:
		late = minf(off_beat(q.err), 12.0) / 7.0
		var risk := 0.45 + 0.75 * c * float(d[8])
		sev = clampf(late * risk + far * 0.22 * risk, 0.0, 1.0)
		good = clampf(1.0 - late * 0.7 - far * 0.45, 0.2, 1.0)
		perfect = absi(q.err) <= T.PERFECT and q.last_q > T.FOOT_OK
	else:
		c = quality(q.charge, q.last_q, edge(q.err + T.LEAD)) * maxf(0.4, 1.0 - T.MASH * q.mash)
		good = lerpf(0.4, 1.0, c)
		perfect = c >= T.FINE
	if pop:
		perfect = false
	var from := ball.p.z * z
	var dep := clampf(q.az * T.HALF_L, kick_min(from, q.p.z * z) if k == T.K.KICK else float(d[5]), d[6])
	if over_there:
		dep = clampf(q.az * T.HALF_L, T.SAVE_MIN, 9.0)
	var aimed := dep
	var x4 := k == T.K.KICK and is_x4(q.p.z * z, dep)
	var idea := _idea() if k == T.K.KICK and not x4 else -1
	var flight := idea == T.Idea.A
	var aim_off := dep - kick_best(from, x4) if k == T.K.KICK else 0.0
	var cost := 0.0 if flight else aim_loss(minf(aim_off, 0.0) if idea == T.Idea.B else aim_off)
	if idea == T.Idea.MIXED:
		var line := lerpf(ball.p.x, q.ax * T.half_w * 0.93, (from + T.HALF_L) / (from + dep))      # where it meets their back glass
		cost = zone_loss(from, dep, smoothstep(T.ZONE_WIDE[0], T.ZONE_WIDE[1], absf(line)))
	var far_net := x4_loss(from) if x4 else 0.0
	var grade := maxf(0.0, c - cost - far_net) if k in [T.K.KICK, T.K.RULO] else -1.0
	if grade >= 0.0 and machine >= 0.0:
		grade = machine if x4 else maxf(0.0, machine - cost)      # the spot counts in the lab too
	var full: bool = k == T.K.KICK and grade >= T.tune.kick_finish      # leaves the court, or comes home for good
	var need: float = x3_need(dep, from) if idea >= 0 else T.tune.kick_finish      # and over the side from here
	# a hard ball met without much preparation only pops up. A real volley holds better.
	var heat := 0.0
	if k == T.K.BLOCK or k == T.K.VOLLEY:
		heat = smoothstep(T.HOT[0], T.HOT[1], in_speed) * (1.0 if k == T.K.BLOCK else 0.7 - 0.4 * c)
	# a poor ground shot or volley floats back short and soft
	var weak := 0.0
	var under := not q.over or k in [T.K.FLAT, T.K.BLOCK]      # not struck as an overhead
	if under and k in [T.K.FLAT, T.K.SLICE, T.K.BLOCK, T.K.VOLLEY, T.K.BAJADA]:
		weak = 0.5 * (1.0 - q.last_q) if k == T.K.BLOCK else clampf((0.65 - c) * 1.3, 0.0, 1.0)      # a tap is short on pace as it is

	# target
	var tx := q.ax * T.half_w * 0.93 * (1.0 if over_there or serving else 1.0 - 0.35 * (1.0 - c))      # a poor one drifts to the middle
	var short := maxf(maxf(weak, heat), 0.0 if serving or k == T.K.JUMP else 0.6 * (1.0 - c))
	var clean := c                                            # how good a lob
	if lob:
		if machine >= 0.0:
			clean = machine
		if pop:
			clean = 0.0                    # as poor a lob as there is, however well it was struck
		grade = clean
		if not over_there:
			dep = lerpf(T.tune.lob_d0, T.tune.lob_d1, clean)     # its depth is earned, not aimed
	elif not over_there:
		dep = maxf(dep * (1.0 - 0.35 * short), minf(dep, 3.2))
		if push:
			dep = clampf(dep, 4.0, T.PUSH[2])
	if k in [T.K.DROP, T.K.CHIQUITA] and not over_there:      # these go wrong the other way: too deep
		dep = minf(aimed + 1.6 * (1.0 - c), 5.5)
	if serving:
		var bx := -serve_x()
		tx = bx * clampf((q.ax * bx) * T.half_w, 0.35, T.half_w - 0.25)
		var kind: Array = T.SERVES.get(q.b & (Inp.TOP | Inp.SLICE), [])
		var late_by := maxi(0, -q.err - T.SERVE_OK)
		if q.b & Inp.SLICE:                                   # aimed left or right only
			dep = T.SLICE_AT + late_by * T.SERVE_LATE * 1.5
			tx = clampf(tx, T.SLICE_IN - T.half_w, T.half_w - T.SLICE_IN)
		else:
			dep = lerpf(dep, float(d[5]), 1.0 - c) if q.err > 0 else dep + late_by * T.SERVE_LATE
		if kind.size() > 0:
			d = [minf(d[0], kind[0]), kind[0], kind[1], kind[2], kind[3], d[5], d[6], 0.0, d[8]]
	var tgt := Vector3(tx, T.R, -z * dep)
	var flat := tgt - ball.p
	flat.y = 0
	flat = flat.rotated(Vector3.UP, sgn * q.side * z * z * sev * T.ERR_ANGLE)
	flat = flat.normalized() * maxf(1.0, flat.length() + sgn * sev * T.ERR_DEPTH * (1.0 if sgn > 0 else 0.55))
	tgt = ball.p + flat
	tgt.y = T.R
	var clr: float = d[4]
	if sgn < 0:
		clr -= sev * T.ERR_NET
	clr += weak * 0.7 + heat * 1.5
	if serving and q.err > 0:
		clr += 1.2 * (1.0 - c)
	if k in [T.K.DROP, T.K.CHIQUITA]:
		clr += 0.5 * (1.0 - c)

	var more: float = T.VIBORA_TOP[1] * clampf((c - T.VIBORA_TOP[0]) / (1.0 - T.VIBORA_TOP[0]), 0.0, 1.0) if k == T.K.VIBORA else 0.0
	var pace := (lerpf(d[0], d[1], c) + more) * lerpf(0.72, 1.0, good) * (1.05 if perfect else 1.0)
	if k == T.K.BLOCK or k == T.K.VOLLEY or k == T.K.CHIQUITA:
		pace += minf(in_speed, 25.0) * 0.12
	pace *= 1.0 - (0.1 if k == T.K.VOLLEY else 0.3) * weak - 0.35 * heat
	var lobbed := last_kind == T.K.LOB and bounces > 0 and k in [T.K.FLAT, T.K.SLICE, T.K.BANDEJA, T.K.VIBORA, T.K.SMASH]      # waited out: there is no pace in it to use
	if lobbed:
		pace *= 1.0 - T.LOB_SOFT * bite
	if under and k in [T.K.FLAT, T.K.SLICE, T.K.VOLLEY, T.K.BAJADA]:
		var ease := ease_of(ball.p.y, ball.v, z)
		if lobbed or k == T.K.VOLLEY and ease > 1.0:
			ease = lerpf(1.0, ease, q.charge) if k == T.K.VOLLEY else minf(1.0, ease)      # an easy ball only helps a volley as far as it is prepared
		pace *= ease
		if k != T.K.SLICE:
			pace *= saved(attack, ball.p.y, from, off_wall)
	var top: float = d[2]
	if lob:
		pace = maxf(4.0, flat.length() / (lerpf(T.tune.lob_t0, T.tune.lob_t1, clean)))
		top = lerpf(top, T.tune.lob_top, clean)
	elif k == T.K.KICK:
		pace = lerpf(T.tune.kick_p0, T.tune.kick_p1, grade) * (1.05 if full or flight else 1.0)
	elif k == T.K.RULO:
		pace = lerpf(d[0], d[1], grade)
	# a good chiquita or drop shot is at their feet: whoever takes it in the air has to get under it, or push it back with slice
	var dig := smoothstep(T.DIG[0], T.DIG[1], ball.p.y) if dip and bounces == 0 and not lob and not q.over and not push else 0.0
	clr += 1.3 * dig
	pace = lerpf(pace, minf(pace, 9.0), dig)
	if push:
		pace = lerpf(T.PUSH[0], T.PUSH[1], c)
		clr += T.PUSH[3] - d[4]
	var side: float = d[3] * -z * signf(tx if absf(tx) > 0.3 else -z * q.side)
	if k == T.K.KICK:                # a right hander always brushes it the same way: off the glass it drifts to the hitter's right
		side = side / d[3] * T.OLD_DRIFT if _idea() == T.Idea.OLD else d[3] * lerpf(1.0 - T.KICK_DRIFT, 1.0 + T.KICK_DRIFT, Ball._h(tick * 11 + i, rally + 3))
	if k == T.K.SMASH or k == T.K.KICK:      # a really bad one is a present: slow, and it sits up
		var bad := 1.0 - smoothstep(T.SITTER[0], T.SITTER[1], c if k == T.K.SMASH else grade)
		pace *= minf(lerpf(1.0, T.SITTER[2], bad), lerpf(T.BACKSWING, 1.0, minf(q.charge / T.KICK_SWING, 1.0)) if k == T.K.KICK else swing_pace(q.charge))
		clr += T.SITTER[3] * bad
	if k == T.K.VOLLEY and last_kind in [T.K.SMASH, T.K.KICK]:      # a sitter leaves nothing to volley back hard: what pace there is, you prepare
		var bad := 1.0 - smoothstep(T.SITTER[0], T.SITTER[1], bite)
		pace *= lerpf(1.0, lerpf(T.SITTER_VOLLEY[0], T.SITTER_VOLLEY[1], q.charge), bad)
	var air := T.AIR if under and k in [T.K.FLAT, T.K.SLICE, T.K.BLOCK, T.K.VOLLEY, T.K.BAJADA] else (T.DROP_AIR[0] if k == T.K.DROP else (T.DROP_AIR[1] if k == T.K.CHIQUITA else 99.0))
	if kill:
		sev = 1.0 - c
		var into := Vector3(q.ax * T.half_w * 0.93, 0.45, z * 0.1)
		var way := (into - ball.p).rotated(Vector3.UP, sgn * q.side * sev * T.ERR_ANGLE * T.SAVE_STRAY[0]) + Vector3.UP * sev * T.SAVE_STRAY[1]      # nothing is decided here: the further off the beat, the further it strays
		if ball.p.z * z > -0.1 or absf(ball.p.x) > T.half_w and not door_open(ball.p, into):      # the feet are past the net, the ball is not: dropped just over it instead
			tgt = Vector3(into.x, T.R, -z * 1.4) + (way - into + ball.p) * Vector3(1, 0, 1)
			pace = 8.0
			top = -8.0
		else:
			tgt = ball.p + way
			clr = -9.0
			top = 0.0
			pace = lerpf(11.0, 18.0, c) * (1.0 - 0.3 * minf(sev, 1.0))
	if k == T.K.RULO:
		var sx := signf(q.ax)
		tgt = Vector3(sx * (T.half_w - T.RULO_IN), T.R, -z * rulo_depth(ball.p, z, Vector2(q.ax, q.az)))
		if grade < T.RULO_GOOD:
			clr = -9.0
			tgt = Vector3(sx * (T.half_w + 0.4), 0.9, tgt.z) if grade > 0.6 else ball.p.lerp(tgt, ball.p.z / (ball.p.z - tgt.z)) * Vector3(1, 0, 1) + Vector3(0, 0.5, z * 0.1)
	# a real smash or vibora wants the right moment; stopped without much preparation it goes back slowly, at a height nobody can foresee
	var ok := T.FREE if serving or k in [T.K.SAVE, T.K.JUMP] else block_ok(last_kind, bite, ball.v, from, z, bounces > 0)
	var kicked := last_kind == T.K.KICK and bite > T.DANGER[T.K.KICK][0] and ball.v.z * z > 0.0 and (bounces == 0 or in_speed > T.HARD)      # too heavy to swing at before the glass, it can only be stopped
	var beaten := ok < T.FREE and (absi(q.err) + q.mash > ok or ok == 0 and q.last_q <= T.FOOT_OK)
	var hard := beaten or (kicked or last_kind in T.DANGER and in_speed > T.HARD and (q.charge < 0.5 or ok < T.FREE and last_kind != T.K.VIBORA)) and k in [T.K.BLOCK, T.K.VOLLEY, T.K.FLAT, T.K.SLICE, T.K.DROP, T.K.CHIQUITA]
	if beaten:                       # late it drops into the net, early it flies into their fence
		tgt = Vector3(tx, 1.6, -z * (T.HALF_L + 0.5)) if sgn > 0.0 else ball.p.lerp(tgt, ball.p.z / (ball.p.z - tgt.z)) * Vector3(1, 0, 1) + Vector3(0, 0.4, z * 0.1)
		clr = -9.0
		air = 99.0
		pace = 14.0
		top = 0.0
		lob = false
		perfect = false
	elif hard:
		var up := maxf(lerpf(T.HARD_UP[0], T.HARD_UP[1], Ball._h(tick * 7 + i, rally) ** 2), ball.p.y + 0.1)
		tgt.z = -z * lerpf(T.HARD_DEEP[0], T.HARD_DEEP[1], Ball._h(tick * 3 + i, rally + 5))
		tgt.x = clampf(tgt.x, 0.6 - T.half_w, T.half_w - 0.6)
		var way := Vector2(tgt.x - ball.p.x, tgt.z - ball.p.z).length()
		pace = way / maxf(way / lerpf(T.HARD_PACE[0], T.HARD_PACE[1], Ball._h(tick * 5 + i, rally + 9)), sqrt(2.0 * (up - ball.p.y) / T.G) + sqrt(2.0 * up / T.G))
		clr = 0.2
		air = 99.0
		top = 0.0
		lob = false
	elif pop and q.charge < T.POP_PREP:      # nothing behind it: the ball pushes the racket back
		tgt = ball.p.lerp(tgt, ball.p.z / (ball.p.z - tgt.z)) * Vector3(1, 0, 1) + Vector3(0, 0.4, z * 0.1)
		pace = 12.0
		clr = -9.0
		air = 99.0
		top = 0.0
		lob = false
	elif pop:                        # no telling how high or how deep
		tgt.z = -z * lerpf(T.POP_DEEP[0], T.POP_DEEP[1], Ball._h(tick * 3 + i, rally + 5))
		var up := lerpf(T.POP_UP[0], T.POP_UP[1], Ball._h(tick * 7 + i, rally))
		pace = Vector2(tgt.x - ball.p.x, tgt.z - ball.p.z).length() / (sqrt(2.0 * maxf(up - ball.p.y, 0.1) / T.G) + sqrt(2.0 * up / T.G))
		clr = 0.5
		air = 99.0
		top = 0.0
	var out := tap_out(q)
	var gone := out > 0
	if k == T.K.JUMP:                # hammered down so hard that it leaves over their back wall, or just touched back over
		perfect = gone
		if gone:
			tgt = Vector3(ball.p.x * 0.9, T.R, -z * T.X4_AIM)
			pace = T.X4_TOP
			top = T.SHOT[T.K.KICK][2]
			clr = 0.1
		else:
			tgt = Vector3(q.ax * T.half_w * 0.6, T.R, -z * lerpf(d[5], d[6], minf(absf(q.err) / T.JUMP_ERR, 1.0)))
			tgt.x = clampf(tgt.x + (Ball._h(tick * 3 + i, rally + 5) - 0.5) * 7.0 * far, 0.8 - T.half_w, T.half_w - 0.8)      # a leap from far off only just gets there
			var up := maxf(T.JUMP_UP, ball.p.y + 0.3)      # over them, not into their racket
			for n in 25:                 # one met low has to climb steeper to be over their racket as it crosses the net
				var rise := sqrt(2.0 * T.G * (up - ball.p.y))
				var fly := rise / T.G + sqrt(2.0 * up / T.G)
				var t := fly * (absf(ball.p.z) + 0.05) / absf(tgt.z - ball.p.z)
				pace = Vector2(tgt.x - ball.p.x, tgt.z - ball.p.z).length() / fly
				if t > rise / T.G or ball.p.y + rise * t - 0.5 * T.G * t * t > T.Y_MAX + 0.1:
					break
				up += 0.1
			top = 0.0
	if k == T.K.SAVE and absf(ball.p.x) > T.half_w:
		top = minf(top, 4.0)
		if lob:                                  # still a lob: up there for a while
			pace = minf(pace, Vector2(tgt.x - ball.p.x, tgt.z - ball.p.z).length() / 1.8)
		if not door_open(ball.p, tgt):           # over the fence: not straight up and down behind it
			var sx := signf(ball.p.x)
			var gap := absf(ball.p.x) - T.half_w
			tgt.x = sx * clampf(tgt.x * sx, minf(absf(ball.p.x) - gap / 0.14, T.half_w - 2.5), maxf(absf(ball.p.x) - gap / 0.4, 0.8 - T.half_w))
	var r := Shots.solve(ball.p, tgt, top, side, pace, clr, air)
	for n in 16 if k == T.K.DROP and not hard else 0:
		var up: float = r[2] + T.DROP_LIFT * (1.0 - smoothstep(T.DROP_NEAR[0], T.DROP_NEAR[1], from))
		if up > r[2]:                    # from right at the net it would be on the floor before anybody could get there
			r = Shots.solve(ball.p, tgt, top, side, Vector2(tgt.x - ball.p.x, tgt.z - ball.p.z).length() / up, clr, up)
		if roundi(c * 100.0) >= T.DROP_DOOR:
			break
		Shots.back(ball.p, r[0], r[1], 0.0)
		if not Shots.door:
			break
		tgt.x -= signf(r[0].x) * 0.35    # not good enough to leave by the door
		r = Shots.solve(ball.p, tgt, top, side, pace, clr, air)
	for n in 24 if x4 or gone else 0:        # straight down it would be gone before anybody saw it
		if r[0].length() <= T.X4_TOP:
			break
		pace *= 0.94
		r = Shots.solve(ball.p, tgt, top, side, pace, clr, air)
	for n in 14 if serving and q.err >= -T.SERVE_OK else 0:      # aimed so wide that it would hop into the wire, which is a fault: a little less
		if not _wires(ball.p, r[0], r[1]):
			break
		tgt.x -= signf(tgt.x) * 0.2
		r = Shots.solve(ball.p, tgt, top, side, pace, clr, air)
	ball.v = r[0]
	ball.s = r[1]
	ball.tired = false
	ball.kick = T.LOB_BOUNCE if lob else float(d[7]) * (0.35 + 0.65 * c) * good
	if k == T.K.SMASH:
		ball.kick *= 1.0 + clampf(c * 2.0 - 1.0, 0.0, 1.0)      # a well hit flat one jumps, a vibora never does
		ball.kick = (1.0 + ball.kick) * sqrt(lerpf(1.0, T.FLAT_UP, smoothstep(0.4, 0.6, c))) - 1.0      # not a hopeless one
	if serving and q.b & Inp.SLICE:
		ball.kick = T.SLICE_BOUNCE - c
	# back over the net off their glass, or out over the walls, is a finisher: a loaded, well-timed kick smash, or a perfect flat one from up close
	var may := full or k == T.K.RULO or k == T.K.SMASH and perfect and ball.p.z * z < T.KICK_FROM
	if k == T.K.KICK:
		may = true
	if out == 1:
		may = true
		pace = _over_side(q, z)
	elif gone or x4 and full:
		may = true
		ball.kick = 0.35
		while ball.kick < 1.6 and not (Shots.escapes(ball.p, ball.v, ball.s, ball.kick) and Shots.over_back):
			ball.kick += 0.07
	if x4 and not full:              # tapped down, but not well enough: it jumps high and stays over there
		ball.kick = lerpf(-0.5, ball.kick, grade)
		while ball.kick > -0.85 and Shots.escapes(ball.p, ball.v, ball.s, ball.kick):
			ball.kick -= 0.05
	elif flight:
		ball.kick = jump_of(grade, Vector2(tgt.x - ball.p.x, tgt.z - ball.p.z).length())
		_kick_limits(grade, need)
	elif idea == T.Idea.OLD:
		if not (full and _home_for_good(grade)):
			for n in 5:              # aimed too short to come back: it bounces deeper, as far as it has to
				if _kick_back(grade) or machine >= 0.0:      # the lab wants it exactly there
					break
				tgt.z -= z * 0.8
				if absf(tgt.z) > T.HALF_L - 0.8:
					break
				r = Shots.solve(ball.p, tgt, top, side, pace, clr, air)
				ball.v = r[0]
				ball.s = r[1]
	elif idea == T.Idea.MIXED and not (grade >= need and range(8).any(func(n: int) -> bool: return _leaves_wide(T.tune.kick_jump - 0.07 * n))):      # from close up all the jump there is would take it over the back
		var way := _soft_home(grade, tgt.z, top, pace, clr)
		if way[1] != pace:
			r = Shots.solve(ball.p, tgt, top, side, way[1], clr, air)
			ball.v = r[0]
			ball.s = r[1]
		ball.kick = way[0]
		_kick_limits(grade, need)
	elif idea == T.Idea.B and not (grade >= need and _leaves_wide(T.tune.kick_jump * (0.35 + 0.65 * c) * good)):
		var jump := _straight(grade - aim_loss(maxf(aim_off, 0.0)), tgt.z, top, pace, clr, T.tune.kick_jump * (0.35 + 0.65 * c) * good)
		if jump[1] != tgt.z:
			tgt.z = jump[1]
			r = Shots.solve(ball.p, tgt, top, side, pace, clr, air)
			ball.v = r[0]
			ball.s = r[1]
		ball.kick = jump[0]
		_kick_limits(grade, need)
	var corner := false
	if k == T.K.KICK:                # into the side glass: two walls take the jump out of it, however good it was
		Shots.back(ball.p, ball.v, ball.s, ball.kick)
		corner = Shots.corner
		var pick := ball.kick
		var least := 99.0
		for n in 25 if corner else 0:
			var bad := 20.0 if Shots.escapes(ball.p, ball.v, ball.s, ball.kick) else (10.0 if Shots.door else 0.0)
			bad += maxf(Shots.top, T.CORNER_TOP)
			if bad < least:
				least = bad
				pick = ball.kick
			if bad <= T.CORNER_TOP:
				break
			ball.kick -= 0.06
		ball.kick = pick
	while k == T.K.SMASH and ball.kick > T.FLAT_LOW and _too_far(k):
		ball.kick -= 0.05             # a flat one may come back low, coming home high is what the kick smash is for
	if not may and not serving and not lob:
		for n in 8:
			if not _too_far(k):
				break
			pace *= 0.9
			top *= 0.85
			ball.kick = ball.kick * 0.8 if ball.kick > 0.0 else -0.5
			r = Shots.solve(ball.p, tgt, top, side, pace, clr, air)
			ball.v = r[0]
			ball.s = r[1]

	if k == T.K.SAVE and ball.v.y > 15.0:      # higher than it needs: the same way, flatter
		ball.v = Vector3(ball.v.x * ball.v.y / 15.0, 15.0, ball.v.z * ball.v.y / 15.0)
	q.last_k = k
	q.hits += 1
	if perfect:
		q.perfects += 1
	if k == T.K.SAVE:
		q.saves += 1
	q.mash = 0
	q.tap_at = -99
	last_team = tm
	last_slot = i
	last_kind = k
	bite = grade if k == T.K.KICK or last_kind == T.K.LOB else c
	attack = pressing(ball.v.length(), from) if not serving else 0.0
	bounces = 0
	walled = false
	crossed = ball.p.z * z < 0.0 and not serving      # struck from outside their half: it is over there already
	cord = false
	dip = k in [T.K.CHIQUITA, T.K.DROP] and c >= 0.7 and not hard
	sure = (gone or x4 and full) and Shots.back(ball.p, ball.v, ball.s, ball.kick) == Shots.OUT and (Shots.over_back or gone)
	exited = 0
	is_serve = serving
	must_bounce = serving
	traj += 1
	rally = 1 if serving else rally + 1
	if serving:
		_go(Ph.RALLY)
	pt = 0
	for j in 4:                      # split-step: set feet get a flying start
		if team(j) != tm and pl[j].on and pl[j].v.length() < 1.6:
			pl[j].split = T.SPLIT_T
		if team(j) != tm:
			pl[j].need = prep_time(k, ball.p, ball.v, pl[j].p)
		if lob and perfect and team(j) != tm and pl[j].on and absf(pl[j].p.z) < T.FLAT_NET and absf(pl[j].p.x) < T.half_w and pl[j].v.z * -z < T.FLAT_BACK:      # whoever read it is already going back
			pl[j].flat = T.FLAT_T
			pl[j].split = 0
			pl[j].dash = 0
			ev("flat", {"slot": j})
	ev("hit", {"slot": i, "kind": k, "err": q.err, "perfect": perfect, "power": pace, "charge": q.charge, "load": q.charge, "q": c, "foot": q.last_q, "heat": heat,
		"p": ball.p, "wall": off_wall, "over": q.over, "side": q.side, "btn": q.b, "grade": grade, "aim_off": aim_off, "far_net": far_net, "cost": cost, "aimed": aimed, "need": need, "stand": q.p.z * z, "corner": corner, "dig": dig, "pct": grade if grade >= 0.0 else (good if k == T.K.JUMP else c), "hard": hard, "beaten": beaten, "exact": serving or k == T.K.JUMP or ok < T.FREE, "in": in_speed, "mash": mash, "pop": pop})

## Does this serve meet the fence right after its bounce?
func _wires(p: Vector3, v: Vector3, s: Vector3) -> bool:
	_tmp.p = p; _tmp.v = v; _tmp.s = s; _tmp.kick = 0.0; _tmp.tired = false
	var bn := 0
	for k in 100 * T.SUB:
		match _tmp.step(T.DT / T.SUB):
			Ball.MESH: return bn == 1
			Ball.GLASS: return false
			Ball.FLOOR:
				bn += 1
				if bn == 2: return false
	return false

## Does this shot leave the court, or come back over the net? A flat smash may come back low.
func _too_far(k: int) -> bool:
	var y := Shots.back(ball.p, ball.v, ball.s, ball.kick)
	return y > (Ball.net_h(0.0) + T.FLAT_OVER if k == T.K.SMASH else 0.0)

## Taps the ball down hard so that it bounces over there and leaves over a side, but never out over the back. Aimed is only the side: where it crosses
## the fence, how high it climbs and how far outside it comes down is different every time. Returns its pace.
func _over_side(q: Pl, z: float) -> float:
	var p := ball.p
	var sx := tap_way(q)
	var gap := T.half_w - p.x * sx
	var near := absf(p.z)
	var deep := lerpf(T.TAP_SIDE[0], T.TAP_SIDE[1], Ball._h(tick * 5 + 1, rally + 7))
	for m in 8:
		var at := maxf(T.TAP_AT, (near + T.TAP_PAST) / (near + deep))      # it has to clear the net first
		var way := Vector3(sx * T.half_w - p.x, 0, -z * deep - p.z)
		var high := Ball.wall_h(deep) + 0.3
		var wide := gap * (1.0 - at) * 2.0 * high / T.G      # m outside times the square of the seconds it takes from the bounce to the fence
		var most: float = minf(T.TAP_OUT[1], wide / T.TAP_FLY[1] ** 2)      # from close to the fence it cannot go that far
		var want := lerpf(clampf(wide / T.TAP_FLY[0] ** 2, minf(T.TAP_OUT[0], most), most), most, Ball._h(tick * 7 + 3, rally))
		var t := maxf(sqrt(wide / want), way.length() * (1.0 - at) / T.TAP_GRIP / T.TAP_TOP)
		var up := high / t + 0.5 * T.G * t
		var least := up * up / (2.0 * T.G)
		var peak := lerpf(least, maxf(least, high - 0.3 + T.TAP_OVER), Ball._h(tick * 13 + 5, rally + 2))
		up = sqrt(2.0 * T.G * peak)
		var on := way * (1.0 - at) / t
		var fall := way.length() * at / (on.length() / T.TAP_GRIP)
		ball.v = on / T.TAP_GRIP + Vector3.UP * ((T.R - p.y) / fall + 0.5 * T.G * fall)
		ball.s = Vector3.ZERO
		var down := T.G * fall - ball.v.y
		ball.kick = up / (down * (T.E_FLOOR - maxf(0.0, down - 6.0) * 0.006)) - 1.0
		for n in 10:                 # the air takes some of it
			var got := _tap_flight()
			if got > peak - 0.1 or got > least - 0.1 and n > 5:
				return ball.v.length()
			ball.kick = (1.0 + ball.kick) * clampf(sqrt(peak / got), 1.02, 1.2) - 1.0 if got > 0.0 else ball.kick + 0.05
		deep = lerpf(T.TAP_SIDE[0], T.TAP_SIDE[1], Ball._h(tick * 5 + 31 + m * 17, rally + 7))      # not from here: another spot
	return ball.v.length()

## How high this tap climbs on its way out over a side, 0 if it does not leave there.
func _tap_flight() -> float:
	_tmp.copy_from(ball)
	var bn := 0
	var peak := 0.0
	var gone := false
	for i in 300 * T.SUB:
		var e := _tmp.step(T.DT / T.SUB)
		peak = maxf(peak, _tmp.p.y) if bn == 1 else 0.0
		if e == Ball.FLOOR:
			bn += 1
			if bn == 2: break
		elif e == Ball.EXIT and bn == 1 and not gone:
			gone = absf(_tmp.p.x) >= T.half_w and absf(_tmp.p.z) > T.DOOR
			if not gone: break
		elif e != Ball.NONE and not gone:
			break
	return peak if gone else 0.0

## How hard a kick smash of this quality jumps off the floor. That goes by the quality alone, never by where it is aimed: it is what brings the same smash,
## struck from the middle and dead straight, home at the height it has earned. Just good enough is a gift for whoever stands there, nearly perfect only just
## within reach at the net. What it does on any other line is the ball's own business. Returns [Ball.kick, where it has to bounce for that].
func _straight(grade: float, deep: float, top: float, pace: float, clr: float, most: float) -> Array:
	var lo: float = T.tune.kick_cross
	if grade < lo:
		return [-0.2 + 0.25 * grade / maxf(lo, 0.01), deep]
	var z := signf(ball.p.z)
	var p := Vector3(0, ball.p.y, ball.p.z)
	var up := (grade - lo) / maxf(T.tune.kick_high - lo, 0.01)
	var want: float = lerpf(T.tune.kick_h0, T.tune.kick_h1, minf(up, 1.0)) + (1.2 if up >= 1.0 else 0.0)
	var pick := 0.3
	for m in 6:                      # aimed too short to come back: it bounces deeper, as far as it has to
		var r := Shots.solve(p, Vector3(0, T.R, deep), top, T.SHOT[T.K.KICK][3], pace, clr)
		if up >= 1.0:
			var y := Shots.back(p, r[0], r[1], most)
			if y > 0.0 and not Shots.over_back:
				return [most, deep]
		var by := 0.3
		var best := 99.0
		var k := 0.35
		for n in 10:
			var y := Shots.back(p, r[0], r[1], k)
			if y > 0.0 and y < Shots.OUT and absf(y - want) < best:
				best = absf(y - want)
				pick = k
			if best < 0.12:
				break
			k += by if y < want else -by
			by *= 0.7
		if best < 0.6 or machine >= 0.0 or absf(deep - z * 0.8) > T.HALF_L - 0.8:      # the lab wants it exactly there
			break
		deep -= z * 0.8
	return [pick, deep]

## Mixed: the jump that brings a straight one home at the height it has earned, landing where it was aimed. Too close to the net for that height it is hit softer.
## Returns [Ball.kick, pace].
## shortcut: up to 130 look-aheads in one tick, fine for the lab; make it cheaper before matches use it, a rollback may repeat it.
func _soft_home(grade: float, deep: float, top: float, pace: float, clr: float) -> Array:
	var lo: float = T.tune.kick_cross
	if grade < lo:
		return [-0.2 + 0.25 * grade / maxf(lo, 0.01), pace]
	var p := Vector3(0, ball.p.y, ball.p.z)
	var up := (grade - lo) / maxf(T.tune.kick_high - lo, 0.01)
	var want: float = lerpf(T.tune.kick_h0, T.tune.kick_h1, minf(up, 1.0)) + (1.2 if up >= 1.0 else 0.0)
	var pick := [0.3, pace]
	var best := 99.0
	for m in 8:
		var r := Shots.solve(p, Vector3(0, T.R, deep), top, T.SHOT[T.K.KICK][3], pace, clr)
		var mid := 0.0
		for n in 16:                 # every 0.1 first, then closer around the best one
			if n == 12:
				if pick[1] != pace: break
				mid = pick[0]
			var k: float = -0.6 + 0.1 * n if n < 12 else mid + [-0.066, -0.033, 0.033, 0.066][n - 12]
			var y := Shots.back(p, r[0], r[1], k)
			if y > 0.0 and y < Shots.OUT and absf(y - want) < best:
				best = absf(y - want)
				pick = [k, pace]
		if best < 0.5:
			break
		pace *= 0.94
	return pick

## Like 2.0: a finisher left as it flies, over the side or home so high that nobody jumps to it.
func _home_for_good(grade: float) -> bool:
	var y := Shots.back(ball.p, ball.v, ball.s, ball.kick)
	return y > 0.0 and not Shots.over_back and (y >= Shots.OUT or grade >= T.tune.kick_high)

## Like 2.0: any other comes home as high as it has earned on whatever line it was aimed, a poor one stays over there. False if it cannot from there.
func _kick_back(grade: float) -> bool:
	var lo: float = T.tune.kick_cross
	if grade < lo:
		ball.kick = -0.2 + 0.25 * grade / maxf(lo, 0.01)
		for n in 14:
			if not Shots.escapes(ball.p, ball.v, ball.s, ball.kick):
				break
			ball.kick -= 0.06
		return true
	var up := (grade - lo) / maxf(T.tune.kick_high - lo, 0.01)
	var want: float = lerpf(T.tune.kick_h0, T.tune.kick_h1, minf(up, 1.0)) + (1.2 if up >= 1.0 else 0.0)
	var by := 0.3
	var best := 99.0
	var pick := 0.3
	var k := 0.35
	for n in 10:
		var y := Shots.back(ball.p, ball.v, ball.s, k)
		if y > 0.0 and y < Shots.OUT and absf(y - want) < best:
			best = absf(y - want)
			pick = k
		if best < 0.12:
			break
		k += by if y < want else -by
		by *= 0.7
	ball.kick = pick
	for n in 8:                      # a wide one must not sneak out over the side
		if Shots.back(ball.p, ball.v, ball.s, ball.kick) < Shots.OUT:
			break
		ball.kick -= 0.12
	return best < 0.6

## From kick_finish on a line that is wide enough for it goes out over the side, with all the jump there is and the drift on top.
func _leaves_wide(most: float) -> bool:
	ball.kick = most
	return Shots.back(ball.p, ball.v, ball.s, most) >= Shots.OUT and not Shots.over_back

## What a quality can never do, however it is aimed: under kick_cross it stays over there, under `need` it does not leave the court, under kick_high it does not
## fly home over everybody, and over the back wall goes only the x4.
func _kick_limits(grade: float, need: float) -> void:
	for n in 30:
		var y := Shots.back(ball.p, ball.v, ball.s, ball.kick)
		if not (y > 0.0 and grade < T.tune.kick_cross or y >= Shots.OUT and (grade < need or Shots.over_back) \
				or y < Shots.OUT and y > T.tune.kick_h1 + 0.3 and grade < T.tune.kick_high):
			return
		ball.kick -= 0.05

# ------------------------------------------------------------------ look-ahead (bots, the colour of the ball, landing marker)

const PATH_N := 200

## Ball position per tick from now on; index 0 is the current tick.
func path_at(k: int) -> Vector3:
	return _path[_ahead(k)]

## Floor bounces of the live ball by tick k from now (counting those already made).
func path_bounces(k: int) -> int:
	return _path_ev[_ahead(k)]

## Where in the look-ahead the tick k from now is. The ball is flown only as far as somebody asks: most questions are answered
## within a few ticks, and a rollback throws the rest away. Loops call this once and then _fly() when they run off the end.
func _ahead(k: int) -> int:
	if _path_traj != traj or tick < _path_t0 or tick - _path_t0 >= 60:
		_path_traj = traj
		_path_t0 = tick if _moved else tick - 1
		_scout.copy_from(ball)
		_path.clear()
		_path_ev.clear()
		_path.append(ball.p)
		_path_ev.append(bounces)
	var i := clampi(tick - _path_t0 + k, 0, PATH_N - 1)
	if i >= _path.size():
		_fly(i)
	return i

func _fly(to: int) -> void:
	var bn := _path_ev[-1]
	for n in range(_path.size(), mini(to + 8, PATH_N)):
		for s in T.SUB if bn < 3 else 0:
			if _scout.step(T.DT / T.SUB) == Ball.FLOOR:
				bn += 1
		_path.append(_scout.p)
		_path_ev.append(bn)

## Can someone at p still get up to this high ball? Too far back is forgiven, in part.
static func over_reach(b: Vector3, p: Vector3, z: float) -> bool:
	var g := Vector2(b.x - 0.28 * z - p.x, (b.z - p.z) * z + 0.3)
	if g.y < 0.0:
		g.y *= T.OVER_BACK[1]
	return g.length() < T.REACH_OVER + T.GLIDE * T.LEAD_MIN * T.DT

## Where to stand for the smash and when it comes: [ticks, place], or [-1, ...] if this ball gives none.
func smash_spot(slot: int) -> Array:
	var out := [-1, Vector3.ZERO]
	var z := zs(team(slot))
	if ph != Ph.RALLY or team(slot) == last_team or must_bounce or bounces > 0 or exited > 0 or sure:
		return out
	var bc := 99.0
	var o := _ahead(0)
	var was := _path[o]
	for k in range(1, PATH_N):
		var i := mini(o + k, PATH_N - 1)
		if i >= _path.size():
			_fly(i)
		if _path_ev[i] > 0:
			break
		var b := _path[i]
		var c := absf(b.y - T.Y_OVER)
		if b.y > T.OVER_MIN and b.y <= T.Y_MAX and b.y <= was.y and b.z * z > 0.5 and Ball.inside(b) and c < bc:
			bc = c
			out = [k, Vector3(b.x - 0.28 * z, 0, b.z + 0.3 * z)]
		was = b
	return out

## Where to jump for a kick smash that flies home over the net: [ticks, place to stand, where it is met, place to stand right at
## the net], or [-1, ZERO, ZERO, ZERO] if this ball gives none, being too low or too high at the net. It is met over the head of
## whoever waits under it, up to JUMP_BACK from the net; ticks below 0 say it has gone past them.
func jump_spot(slot: int) -> Array:
	var out := [-1, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	if ph != Ph.RALLY or team(slot) == last_team or bounces > 1 or exited > 0 or is_serve:
		return out
	var z := zs(team(slot))
	var o := _ahead(0)
	var was := _path[o]
	for k in range(1, PATH_N):
		var i := mini(o + k, PATH_N - 1)
		if i >= _path.size():
			_fly(i)
		if _path_ev[i] > 1:
			break
		var b := _path[i]
		if _path_ev[i] == 1 and b.z * z <= T.JUMP_Z and was.z * z > T.JUMP_Z:
			if b.y >= T.JUMP_LOW and b.y <= T.JUMP_TOP and absf(b.x) < T.half_w - 0.3:
				out = _jump_at(slot, z, o, i, (was.z - b.z) * z)
			break
		was = b
	return out

## From where it crosses at the net, _path[i], back along its way to over the head of the one in `slot`. `per` is m a tick.
func _jump_at(slot: int, z: float, o: int, i: int, per: float) -> Array:
	var want := _jump_depth(slot, z)
	var j := i
	while j > o and _path_ev[j - 1] == 1 and _path[j - 1].z * z <= want and _path[j - 1].y >= T.JUMP_LOW and _path[j - 1].y <= T.JUMP_TOP:
		j -= 1
	var k := j - o
	if k == 0:
		k = -maxi(0, roundi((want - _path[o].z * z) / per))
	var b := _path[j]
	return [k, Vector3(b.x, 0, b.z + 0.3 * z), b, Vector3(_path[i].x, 0, _path[i].z + 0.3 * z)]

## Which way a ball that has bounced is about to leave the cage: 0 not at all, 1 over the side, 2 over the back.
func leaving() -> int:
	if exited > 0:
		return exited
	if bounces == 0:
		return 0
	var o := _ahead(0)
	for k in 150:
		var i := mini(o + k, PATH_N - 1)
		if i >= _path.size():
			_fly(i)
		if _path_ev[i] > 1:
			break
		var p := _path[i]
		if absf(p.x) > T.half_w + 0.05:
			return 1
		if absf(p.z) > T.HALF_L + 0.05:
			return 2
	return 0

## Where to play a ball that leaves the cage: [ticks, place to stand]. The easiest height we can still run to, or the last chance.
func chase_spot(s: int) -> Array:
	var z := zs(team(s))
	var q := pl[s]
	var out := [-1, Vector3.ZERO]
	var bc := 99.0
	var o := _ahead(0)
	for k in range(4, 190):
		var i := mini(o + k, PATH_N - 1)
		if i >= _path.size():
			_fly(i)
		if _path_ev[i] > 1:
			break
		var c := _path[i]
		if c.y > 1.9 or c.y < 0.3 or absf(c.x) < T.half_w + 0.5 and absf(c.z) < T.HALF_L + 0.5:
			continue
		var st := Vector3(c.x - T.LAT * z, 0, c.z + T.FWD * z)
		if absf(st.x) < T.half_w + T.P_RADIUS and absf(st.z) < T.HALF_L + T.P_RADIUS:      # that side is the fence: take it on the other hand
			st.x = c.x + T.LAT * z
		var miss := maxf(0.0, st.distance_to(q.p) - T.SPEED * T.ADRENALINE * maxi(k - 8, 0) * T.DT)      # a standing start costs about 8 ticks
		var cost := absf(c.y - T.Y_GROUND) + miss * 4.0
		if cost < bc:
			bc = cost
			out = [k, st]
	return out

## Their kick smash was good enough to fly home: while it is still going up it can only be popped up.
func great_kick() -> bool:
	return last_kind == T.K.KICK and bite >= T.tune.kick_cross

## Will such a ball come within reach on its way down? Then that is the moment to wait for.
func _comes_down(q: Pl, z: float, horizon: int) -> bool:
	var o := _ahead(0)
	var was := _path[maxi(o - 1, 0)]
	for k in horizon:
		var i := mini(o + k, PATH_N - 1)
		if i >= _path.size():
			_fly(i)
		var b := _path[i]
		if _path_ev[i] > 1:
			break
		if _path_ev[i] == 1 and b.y <= was.y and k >= T.LEAD_MIN and b.y <= T.Y_MAX and absf(b.x - q.p.x) <= 2.2 and _my_side(b, z) and in_reach(q.p, b) and swing_cost(b, q.p, z, b.y > T.OVER_MIN, false) < 1.3:
			return true
		was = b
	return false

## Is this player on the footprints? Then they light up, and whatever is hit from there has perfect footwork.
func lit(s: int, more := 0.0) -> bool:
	if ph != Ph.RALLY or team(s) == last_team:
		return false
	var at := chase_spot(s) if leaving() > 0 else smash_spot(s)
	return at[0] >= 0 and _off_spot(pl[s], at[1]) < T.LIT + more

## Settles when this player meets the ball, T.SHOW ticks before it is time to let go.
func _settle(i: int) -> void:
	var q := pl[i]
	if ph != Ph.RALLY or team(i) == last_team:
		q.meet = 0
		return
	if q.st == Pl.SWING:
		return
	if q.meet > 0 and (q.meet_tr != traj or q.meet - tick < -T.LATE or not (q.st == Pl.CHARGE and q.t > 1) and not _gets_to(q, q.meet - tick, zs(team(i)))):      # once the button is down it stays
		q.meet = 0
	if bounces == 1:                         # under a ball to jump for: that is the moment
		var js := jump_spot(i)
		if js[0] >= T.LEAD_MIN and js[0] <= T.SHOW + T.LEAD and _in_jump(q, js):
			q.meet = tick + js[0]
			q.meet_tr = traj
			return
	if q.meet == 0 and (tick + i) % 2 == 0:
		var k := best_contact(i, 90)
		if k >= T.LEAD_MIN and k <= T.SHOW + T.LEAD:
			q.meet = tick + k
			q.meet_tr = traj

## Can they be where the ball is k ticks from now, in time?
func _gets_to(q: Pl, k: int, z: float) -> bool:
	var b := path_at(k)
	var over := b.y > T.OVER_MIN
	var lat := 0.28 if over else T.LAT * (1.0 if (b.x - q.p.x) * z > -0.12 else -1.0)
	var gap := Vector2(b.x - lat * z - q.p.x, b.z + z * (0.3 if over else T.FWD) - q.p.z)
	if over and gap.y * z < 0.0:             # standing too far back is forgiven, just as the swing does
		gap.y *= T.OVER_BACK[1]
	return gap.length() < (T.REACH_OVER if over else T.REACH) + T.GLIDE * T.STEP_T * T.DT + T.SPEED * maxi(0, k - T.LEAD) * T.DT * (T.CHARGE_SLOW if q.st == Pl.CHARGE else 1.0)

## Ticks until the contact to play for, or -1 when it is gone. Drives the colour of the ball, and _plan commits to the same one.
## Each pass of the ball is one chance: the first good one counts, `second` asks for the next, the one off the glass.
## Once settled it is the same tick for good, unless the ball changes its way or can no longer be reached there.
func best_contact(slot: int, horizon := 80, second := false) -> int:
	if ph != Ph.RALLY or team(slot) == last_team or (must_bounce and slot != receiver()):
		return -1
	if not second and pl[slot].meet > tick and pl[slot].meet_tr == traj:
		return pl[slot].meet - tick if pl[slot].meet - tick <= horizon else -1
	var z := zs(team(slot))
	var q := pl[slot]
	if bounces == 1:                         # under a ball to jump for
		var js := jump_spot(slot)
		if _in_jump(q, js):
			if js[0] < 0:                     # gone past them, and there is no other shot at it
				return -1
			if js[0] <= horizon:
				return -1 if second else js[0]
	var ks: Array[int] = []                  # the closest moment of every pass, and its cost
	var cs: Array[float] = []
	var low := 99.0
	var over := false                        # a high ball within reach: smash it, do not leave it to drop into a block
	var overs := 0                           # how many of the passes are that
	var c1 := 99.0
	var c2 := 99.0
	var o := _ahead(0)
	var was := _path[maxi(o - 1, 0)]
	var wait := great_kick() and _comes_down(q, z, horizon)
	for k in horizon + 1:
		var i := mini(o + k, PATH_N - 1)
		if i >= _path.size():
			_fly(i)
		var b := _path[i]
		var bn := _path_ev[i]
		var c := 99.0
		if absf(b.x - q.p.x) <= 2.2 and b.y <= T.Y_MAX and bn <= 1 and k < horizon and not (must_bounce and bn == 0) and not (wait and bn == 1 and b.y > was.y) and _my_side(b, z):
			var on := q.p + q.v * (clampf(k - T.LEAD, 0, 10) * T.DT)      # where the feet will be when it is time to let go
			c = swing_cost(b, on, z, b.y > T.OVER_MIN, bn == 0) if in_reach(q.p, b) else 99.0
			if bn == 0 and b.y > T.OVER_MIN:
				if b.y < T.OVER_MIN + T.FLOAT[0] and (b.y - was.y) * T.HZ > -T.FLOAT[1] and feet_at(on, b, T.STEP_T, z, true) <= T.FOOT_OK:
					c = 99.0                       # it floats in just over the head and too far in front: a step later it is a volley at head height, no stretched smash
				elif over_reach(b, on, z):
					over = over or k >= T.LEAD_MIN and c < 1.3      # a poor one must not hide the volley after it
				else:
					c += 0.9
			elif bn == 0 and over:
				c = 99.0
			elif b.y > T.OVER_MIN and c < 99.0 and feet_at(on, b, T.STEP_T, z, true) <= T.FOOT_OK:
				c += 0.9                          # off the glass and still up there, but out of the way: a moment later it is better
		if c1 < 1.3 and c1 <= c2 and c1 < c and k - 1 >= T.LEAD_MIN:
			if not ks.is_empty() and k - 1 - ks[-1] < 8 and overs == 0:
				if c1 < cs[-1]:
					ks[-1] = k - 1
					cs[-1] = c1
			else:
				ks.append(k - 1)
				cs.append(c1)
				if over and ks.size() == 1:
					overs = 1
			low = minf(low, c1)
		if bn > 1:
			break
		c2 = c1
		c1 = c
		was = b
	var n := 0
	for j in ks.size():
		if cs[j] <= low + 0.35 or j < overs:
			if n == int(second):
				return ks[j]
			n += 1
	return -1
