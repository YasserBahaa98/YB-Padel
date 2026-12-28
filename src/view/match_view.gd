class_name MatchView extends Node3D
## Shows a running match: players, ball, camera, effects, sound cues and slow-motion replays.
## It only reads the simulation; everything here may differ between machines without affecting play.

signal happened(e: Dictionary)                # every match event, for the tutorial
signal said(slot: int, text: String)          # emote line, for the HUD
signal called(text: String, sub: String, col: Color)
signal popped(text: String, at: Vector3, col: Color, size: int)

const BALL_R := 0.075                          # drawn larger than the real thing so it reads at speed
## How hard the ball was hit, told by the colour of its trail. The controls list and the help page use the same colours.
const TRAIL := {"soft": Color(0.25, 0.75, 1.0), "plain": Color(1.0, 0.98, 0.9), "power": Color(1.0, 0.13, 0.12), "kick": Color(0.2, 1.0, 0.3)}
const REC := 420                               # ticks kept for replays

const TALK := {
	1: ["VAMOS!", "YALLA!", "That's rent money!", "Who ordered THAT?", "Read it and weep."],
	2: ["Come get it.", "I'm standing right here.", "Any day now, sweetheart.", "Hit it at me. I dare you."],
	3: ["Bravo. Truly.", "Somebody call their mother.", "Get that one a medal. A small one."],
	4: ["HA!", "You PAID for lessons?", "My grandmother is a raisin and she gets that.", "Is that your swing or a cry for help?"],
	5: ["They never lie.", "Four beers, one physio.", "This is my cardio."],
	6: ["Wake me at 40-0.", "I've seen faster compost.", "Zzz.", "Is it still going?"],
	7: ["Goodnight, darling.", "Send my regards to the blender.", "Safe drive home.", "Say hi to the parking lot."],
}

var arena: Arena
var fx: Fx
var cam: Camera3D
var controls: Controls
var power := -1.0                              # how loaded your own shot is; -1 is none
var sweep := -1.0                              # where the line on the arc of your serve is, 0..1; -1 is none
var ring := -1.0                               # how far the ring around a ball that wants its exact moment is from closing, 1..0; -1 is none
var roll: Roll
var _seat := -1                                # the seat this view is set up for
var side := 1.0                                # which end the camera sits behind
var fruits: Array[Fruit] = [null, null, null, null]
var who: Array[Dictionary] = [{}, {}, {}, {}]  # slot -> {name, char, bot, me}
var tags: Array[Label3D] = []
var ball: Node3D
var in_replay := false
const SEE := 1.0                               # ticks between drawing the ball and seeing it on a screen
const RING := 32.0                             # ticks the ring takes to close
var green := 0.0                               # 1: let go now
var _disc: MeshInstance3D
var _pop := 0.0                                # it swells for a moment as it turns green
var _felt: ShaderMaterial
var _turn := [0.0, 0.0, 0.0, 0.0]              # body angle away from the net
var teach := false                             # tutorial and shot lab: the ball changes colour even when that is switched off, and there is help with the best aim of a kick smash and the way to a rulo
var auto_cam := true                           # false: something else (menu, screenshots) owns the camera

var _hold := [0.0, 0.0, 0.0, 0.0]              # ticks of hit-stop owed per player
var _stop := 0.0                               # seconds the ball is still pinned to the racket
var _off := Vector3.ZERO                       # visual ball offset, decays after hit-stop
var _pin := Vector3.ZERO
var _trauma := 0.0
var _kick := 0.0                               # fov punch
var _squash := 0.0
var _squash_n := Vector3.UP
var _spin_rot := Basis.IDENTITY
var _cam_p := Vector3(0, 5.6, 15.2)
var _cam_t := Vector3(0, 0.6, -1.5)
var _cam_pv := Vector3.ZERO                    # and how fast they move, so a new target never jerks the camera
var _cam_tv := Vector3.ZERO
var _fov := 46.0
# name, height, distance from the net, looked-at depth, fov, how much it follows sideways, how much it looks up after a lob (Opt.tilt).
# All but Courtside keep your own back glass in the picture.
const VIEWS := [
	["Club", 6.6, 18.2, 0.7, 45.0, 0.8, 0.40],
	["TV", 10.2, 21.5, 1.3, 36.0, 0.35, 0.20],
	["Balcony", 17.5, 15.5, 2.9, 46.0, 0.3, 0.0],
	["Courtside", 5.6, 15.2, -1.5, 46.0, 1.0, 0.45],
	["Fixed", 6.6, 18.2, 0.7, 45.0, 0.0, 0.0],         # still while you are inside the cage, so a resting mouse keeps its aim
]
var _cut := false                              # next live frame starts on its target instead of travelling there
var _from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]     # where the walk back to position began
var _from_t := -1.0
var _t := 0.0
var _last_tick := -1
var _rec: Array = []                           # [tick, ball, [[pos, vel, st, t, charge, hit_at, over, side, contact, b, yaw], ...]]
var _rec_ev: Array[Dictionary] = []
var _rp := 0.0                                 # replay cursor in ticks
var _rp_end := 0.0
var _rp_hit := 0.0
var _rp_slot := 0
var _rp_kind := 0
var _rp_ev := 0
var _rp_i := 0
var _rp_done := false
var _d: Array[Dictionary] = []
var _smash_glow := 0.0

func _init(a: Arena) -> void:
	arena = a

func _ready() -> void:
	fx = Fx.new()
	add_child(fx)
	cam = Camera3D.new()
	cam.fov = 46
	cam.near = 0.1
	cam.far = 1400
	add_child(cam)
	controls = Controls.new()
	controls.cam = cam
	add_child(controls)
	ball = load("res://assets/models/ball.glb").instantiate()
	add_child(ball)
	_felt = load("res://assets/models/ball_felt.tres").duplicate()
	for mi: MeshInstance3D in ball.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = _felt
	_disc = fx._quad(1.0, "disc")
	_disc.extra_cull_margin = 3.0
	_disc.visible = false
	for i in 4:
		_d.append(Fruit.still())
		var l := Label3D.new()
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.fixed_size = true
		l.pixel_size = 0.00052
		l.font = UI.font(700, 80)
		l.font_size = 40
		l.outline_size = 12
		l.outline_modulate = Color(UI.INK, 0.8)
		l.render_priority = 4
		add_child(l)
		tags.append(l)
	hide()

# ------------------------------------------------------------------ who is playing

## Look from the end we play on.
func _face() -> void:
	_seat = roll.seat
	side = MatchSim.zs(MatchSim.team(_seat)) if _seat >= 0 else 1.0
	controls.side = side
	fx.stand.rotation.y = 0.0 if side > 0.0 else PI      # toes to the net
	if not in_replay:
		arena.hide_back(int(side))

func begin(r: Roll) -> void:
	roll = r
	in_replay = false
	arena.set_court(r.sim.narrow)
	_face()
	arena.set_time("night" if Opt.time == 2 or (Opt.time == 0 and Net.gen % 2 == 0) else "sunset")
	_rec.clear()
	_rec_ev.clear()
	_last_tick = -1
	_stop = 0.0
	_off = Vector3.ZERO
	_from_t = -1.0
	fx.reset_trail()
	roster()
	show()
	cam.make_current()
	_cut = false
	_cam_p = Vector3(6.0 * side, 9.0, 21.0 * side)
	_cam_t = Vector3(0, 1.0, 0)
	_cam_pv = Vector3.ZERO
	_cam_tv = Vector3.ZERO

func finish() -> void:
	roll = null
	in_replay = false
	hide()
	for i in 4:
		if fruits[i]:
			fruits[i].queue_free()
			fruits[i] = null
	arena.hide_back(0)
	arena.set_court(false)

## Humans keep their pick; bots take the first characters nobody else has, the same on every machine.
static func cast(seats: Array, players: Dictionary, my_id: int, duel: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = [{}, {}, {}, {}]
	var used := []
	for i in 4:
		if seats[i] >= 0 and players.has(seats[i]):
			var p: Dictionary = players[seats[i]]
			out[i] = {"name": str(p.name), "char": int(p.char), "bot": false, "me": seats[i] == my_id}
			used.append(int(p.char))
	for i in 4:
		if out[i].is_empty() and not (duel and i & 1):
			var c := i * 2 + 1
			while used.has(c % Looks.CHARS.size()):
				c += 1
			used.append(c % Looks.CHARS.size())
			out[i] = {"name": Looks.ch(c).name + " (bot)", "char": c % Looks.CHARS.size(), "bot": true, "me": false}
	return out

func roster() -> void:
	if roll == null:
		return
	if roll.seat != _seat:
		_face()
		_cut = true
	var w := cast(Net.seats, Net.players, Net.my_id, roll.sim.duel)
	for i in 4:
		if w[i].is_empty():
			if fruits[i]:
				fruits[i].queue_free()
				fruits[i] = null
			tags[i].hide()
			who[i] = {}
			continue
		if fruits[i] == null or who[i].get("char", -1) != w[i].char:
			if fruits[i]:
				fruits[i].queue_free()
			fruits[i] = Fruit.make(w[i].char)
			fruits[i].step_cb = _on_step.bind(i)
			add_child(fruits[i])
		who[i] = w[i]
		tags[i].text = "▼" if w[i].me else str(w[i].name)
		tags[i].modulate = UI.LEMON if w[i].me else UI.TEAM[MatchSim.team(i)]
		tags[i].show()

func voice(i: int) -> float:
	return float(Looks.ch(who[i].get("char", 0)).voice)

func _on_step(p: Vector3, strength: float, i: int) -> void:
	Sfx.at("step", p, -20.0 + 9.0 * strength)
	if strength > 0.6 and roll and not in_replay:
		if roll.sim.pl[i].dash > 0:
			fx.burst("dust", p + Vector3(0, 0.05, 0), Vector3.UP, Color(0, 0, 0, 0), 0.7)

# ------------------------------------------------------------------ every frame

func _process(dt: float) -> void:
	if roll == null:
		return
	advance(dt)

func advance(dt: float) -> void:
	_t += dt
	var m := roll.sim
	for e in roll.events:
		_event(e)
	roll.events.clear()
	_log.flush(m, who)
	_record()
	var hot := m.ph == MatchSim.Ph.POINT and m.hot > 0 and m.replays
	if m.ph != MatchSim.Ph.POINT:
		_rp_done = false
	if hot and not _rp_done and not in_replay and m.pt >= 95 and m.pt < T.REPLAY_T - 60:
		_rp_done = true
		_replay_start()
	if in_replay and (not hot or m.pt >= T.REPLAY_T - 8):
		_replay_stop()
	if in_replay:
		_replay(dt)
	else:
		_live(dt)
	_smash_glow = maxf(0.0, _smash_glow - dt * 1.6)

var _log := TimingLog.new()

func _live(dt: float) -> void:
	var m := roll.sim
	var now := float(m.tick) - 1.0 + roll.alpha
	# --- ball
	var bp := roll.ball_pos()
	if _stop > 0.0:
		_stop -= dt
		_off = _pin - bp
		if _off.length() > 5.0 or m.ph == MatchSim.Ph.RESET:
			_stop = 0.0
			_off = Vector3.ZERO
	else:
		_off *= exp(-dt * 24.0)
	var shown := bp + _off
	if m.ph == MatchSim.Ph.SERVE and fruits[m.server()]:           # the free hand holds it, then lets it drop
		var lh := fruits[m.server()].left_pos + Vector3(0, 0.05, 0)
		if lh.distance_to(bp) < 1.2:
			_off = lh - bp
			shown = lh
	elif m.ph == MatchSim.Ph.TOSS:
		shown = bp + _off
	_ball_at(shown, m.ball.v, m.ball.s, dt)
	var live := m.ph in [MatchSim.Ph.SERVE, MatchSim.Ph.TOSS, MatchSim.Ph.RALLY, MatchSim.Ph.POINT]
	ball.visible = live or m.ph == MatchSim.Ph.OVER and m.pt < 60
	fx.trail.visible = m.ph == MatchSim.Ph.RALLY or m.ph == MatchSim.Ph.POINT
	if fx.trail.visible:
		fx.draw_trail(shown, dt, cam.global_position)
	else:
		fx.reset_trail()
	# --- players
	for i in 4:
		var q := m.pl[i]
		if fruits[i] == null or not q.on:
			continue
		if _stop <= 0.0:
			_hold[i] = maxf(0.0, _hold[i] - dt * 60.0 * 0.6)
		else:
			_hold[i] += dt * 60.0 if _hold[i] > 0.0 else 0.0
		var tm := MatchSim.team(i)
		var d := _d[i]
		d.pos = _walk(i, m, now) if m.ph == MatchSim.Ph.RESET else roll.pl_pos(i)
		d.vel = q.v
		d.st = q.st
		var tt := float(q.t) + roll.alpha - 1.0
		d.t = maxf(0.0, tt - _hold[i])
		d.charge = q.charge
		d.hit_in = (float(q.hit_at) - now + _hold[i]) if q.hit_at > 0 else 99.0
		if q.st == Pl.RECOVER and q.hit_at > 0:
			d.hit_in = minf(d.hit_in, 0.0)
		if q.st == Pl.CHARGE:
			_wind_up(m, i, d)
		else:
			d.over = q.over
			d.side = q.side
		d.jump = q.jump and q.st in [Pl.SWING, Pl.RECOVER]
		d.tap = -MatchSim.zs(tm) * signf(q.ax if absf(q.ax) > T.DOOR_AIM else q.hx) if d.jump and q.b & Inp.SLICE else 0.0
		d.contact = Vector3(q.hx, q.hy, q.hz)
		d.btn = q.b
		d.look = shown if live else d.pos + Vector3(0, 1.25, -MatchSim.zs(tm) * 5.0)
		d.emote = q.emote if q.emote_t > 0 else 0
		d.emote_t = float(q.emote_t) - roll.alpha
		d.mood = 0
		if (m.ph == MatchSim.Ph.POINT and m.pt > 20) or m.ph == MatchSim.Ph.OVER:
			d.mood = (1 if m.winner == tm else -1) if m.winner >= 0 else 0
		d.serve = m.ph == MatchSim.Ph.SERVE and i == m.server()
		d.reach = 1.0 - q.last_q if q.hit_at > 0 and not (m.ph == MatchSim.Ph.TOSS) else 0.0
		d.live = m.ph in [MatchSim.Ph.SERVE, MatchSim.Ph.TOSS, MatchSim.Ph.RALLY]
		d.calm = teach and i == 2 and m.ph != MatchSim.Ph.RALLY      # a coach who waits for ever stands, instead of bouncing on his toes for ever
		d.style = int(who[i].char) + m.pts[0] + m.pts[1] * 3 + m.games[0] + i
		if d.mood < 0 and m.last_team == tm and m.last_slot != i and m.last_slot >= 0:      # the partner's look
			d.look = fruits[m.last_slot].position + Vector3(0, 1.3, 0)
		_reflexes(m, i, q, tm, shown, now)
		if _leap[i] > 0.0:
			_leap_on(i, q, d, dt)
		d.yaw = _facing(i, tm, m, shown)
		fruits[i].drive(d, dt)
		tags[i].visible = who[i].me or d.live      # names step aside for the call-out
		tags[i].global_position = fruits[i].position + Vector3(0, 2.35 if not who[i].me else 2.25, 0)
	if m.ph != MatchSim.Ph.RESET:
		_from_t = -1.0
	if m.ph == MatchSim.Ph.SERVE and _off != Vector3.ZERO:         # the hand has moved since the ball was placed
		ball.position = fruits[m.server()].left_pos + Vector3(0, 0.05, 0)
	for i in [0, 2]:                    # partners close together: lift one name over the other
		if tags[i].visible and tags[i + 1].visible and absf(tags[i].global_position.x - tags[i + 1].global_position.x) < 2.0 and absf(tags[i].global_position.z - tags[i + 1].global_position.z) < 3.0:
			tags[i].global_position.y += 0.42
	_aids(m, dt, shown)
	if auto_cam:
		_camera(m, dt, shown)

## Split-step as an opponent is about to strike; flinch when a fast ball goes by close.
func _reflexes(m: MatchSim, i: int, q: Pl, tm: int, b: Vector3, now: float) -> void:
	if m.ph != MatchSim.Ph.RALLY or q.st != Pl.IDLE:
		return
	for j in 4:
		var o := m.pl[j]
		if o.on and MatchSim.team(j) != tm and o.st == Pl.SWING and o.hit_at > 0 and float(o.hit_at) - now > 1.0 and float(o.hit_at) - now < 9.0 and q.v.length() < 3.0:
			fruits[i].hop()
	var rel := b - (q.p + Vector3(0, 1.1, 0))
	if m.ball.v.length() > 13.0 and rel.length() < 1.25 and rel.dot(m.ball.v) < 0.0:
		fruits[i].flinch(b)

## The sim decides forehand, backhand or overhead at release; the wind-up has to know earlier, so ask where the ball will be met.
func _wind_up(m: MatchSim, i: int, d: Dictionary) -> void:
	if m.ph == MatchSim.Ph.TOSS:
		d.over = false
		d.side = 1
		return
	var k := m.best_contact(i)
	if k < 0:
		return
	var b := m.path_at(k)
	var rel := (b.x - m.pl[i].p.x) * MatchSim.zs(MatchSim.team(i))
	d.over = b.y > T.OVER_MIN
	if d.over:
		d.side = -1 if rel < -0.12 and m.bounces == 1 and m.jump_spot(i)[0] == k else 1
	elif absf(rel + 0.12) > 0.2 or m.pl[i].t < 2:              # do not dither on a ball at the body
		d.side = 1 if rel > -0.12 else -1

## Between points the sim only gets everyone home in time. On screen they set off, run and arrive, through the door if they were outside.
func _walk(i: int, m: MatchSim, now: float) -> Vector3:
	if _from_t < 0.0:
		_from_t = now
		for j in 4:
			_from[j] = _d[j].pos if fruits[j] and fruits[j]._placed else m.spot(j)
	var a := _from[i]
	var b := m.spot(i)
	var u := smoothstep(_from_t, maxf(_from_t + 1.0, minf(m.tick - m.pt + T.RESET_T - 4, _from_t + T.RESET_T)), now)      # on hold the first never comes
	if absf(a.x) < T.half_w:
		return a.lerp(b, u)
	var z := MatchSim.zs(MatchSim.team(i))
	var sx := signf(a.x)
	var way: Array[Vector3] = [a]
	if absf(a.z) > T.HALF_L and absf(a.x) < T.half_w + 0.8:                 # from behind the glass: round the corner first
		way.append(Vector3(sx * (T.half_w + 0.8), 0, a.z))
	way.append(Vector3(sx * T.half_w, 0, clampf(a.z * z, 0.9, T.DOOR - 0.5) * z))
	way.append(b)
	var total := 0.0
	for j in way.size() - 1:
		total += way[j].distance_to(way[j + 1])
	var gone := u * total
	for j in way.size() - 1:
		var leg := way[j].distance_to(way[j + 1])
		if gone <= leg:
			return way[j].move_toward(way[j + 1], gone)
		gone -= leg
	return b

func _facing(i: int, tm: int, m: MatchSim, b: Vector3) -> float:
	var q := m.pl[i]
	var p: Vector3 = _d[i].pos
	var base := PI if tm == 0 else 0.0
	if m.ph == MatchSim.Ph.RESET and fruits[i].vel.length() > 1.2:
		return atan2(fruits[i].vel.x, fruits[i].vel.z)
	if m.ph == MatchSim.Ph.OVER or (m.ph == MatchSim.Ph.POINT and m.pt > 30):
		var c := cam.global_position - p
		return atan2(c.x, c.z)
	# Eyes on the ball, never the back to the net: with the ball behind, stand sideways and look over the shoulder.
	var to := b - p
	var want := wrapf(atan2(to.x, to.z) - base, -PI, PI)
	if absf(want) > 1.9 and want * _turn[i] < 0.0:                   # straight behind: do not spin from one side to the other
		want = signf(_turn[i]) * PI
	var lim := 1.6
	if q.st in [Pl.SWING, Pl.RECOVER]:
		lim = 0.5
	elif q.st == Pl.CHARGE and m.ph != MatchSim.Ph.TOSS:             # racket back, shoulder to the net, then it unwinds into the shot
		var sd := -float(_d[i].side)
		want = sd * clampf(want * sd, 0.55, 1.35)
	_turn[i] = clampf(want, -lim, lim)
	return base + _turn[i]

func _ball_at(p: Vector3, v: Vector3, spin: Vector3, dt: float) -> void:
	_squash = maxf(0.0, _squash - dt * 9.0)
	_spin_rot = Basis(spin.normalized() if spin.length() > 0.1 else Vector3.RIGHT, minf(spin.length() * 2.2, 40.0) * dt) * _spin_rot
	_spin_rot = _spin_rot.orthonormalized()
	var sp := clampf(v.length() / 38.0, 0.0, 1.0)
	var ax := v.normalized() if v.length() > 0.5 else Vector3.UP
	var st := 1.0 + 0.75 * sp * sp
	if _squash > 0.01:
		ax = _squash_n
		st = 1.0 - 0.45 * _squash
	var side_s := 1.0 / sqrt(st)
	var up := ax
	var x := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	var fr := Basis(x, up, x.cross(up))
	var k := BALL_R * (1.0 + 0.12 * green + 0.35 * _pop)      # the model is a unit sphere
	ball.global_transform = Transform3D(fr * Basis.from_scale(Vector3(side_s, st, side_s) * k) * fr.inverse() * _spin_rot, p)
	_disc.global_position = p

# ------------------------------------------------------------------ reading aids

## The ball itself says it: its own colour until the moment to let go, then it turns white in a small disc of green light.
## A ball that wants the exact moment (a jump, a well hit smash or vibora) gets a ring on top that closes on it: closed is that moment.
func _signal(m: MatchSim, s: int, dt: float) -> void:
	var c := Vector3(-1, 0, 0)
	if s >= 0 and (Opt.timing == 0 or teach) and m.pl[s].st in [Pl.IDLE, Pl.CHARGE] and m.pl[s].meet > 0:
		c = m.cue(s, roll.alpha + SEE)
	var was := green
	_light(float(c.x >= 0.0 and c.y >= 0.98))      # from a bad spot it stays as it is: it can be hit, but not well
	ring = clampf(c.z / RING, 0.0, 1.0) if c.x >= 0.0 and c.z < T.FREE and (c.z > 0.0 or green > 0.0) else -1.0
	if green > was:
		_pop = 1.0
	_pop = move_toward(_pop, 0.0, dt * 6.0)

const LEAP_UP := 10.0             # ticks up and down of a jump at a ball nobody can reach
const LEAP_DOWN := 21.0
var _leap := [0.0, 0.0, 0.0, 0.0]   # ticks left of it, per player: a picture only, the game just sees a miss
var _leap_to: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]

## A swing from inside the service line at a ball that will pass high over the net: they go up for it all the same.
func _too_high(m: MatchSim, i: int) -> bool:
	var z := MatchSim.zs(MatchSim.team(i))
	return m.ph == MatchSim.Ph.RALLY and m.bounces == 1 and MatchSim.team(i) != m.last_team and m.ball.p.z * z > -0.05 and m.ball.v.z * z < 0.0 \
		and absf(m.pl[i].p.z) <= T.SERVICE and _way_up(m)

func _leap_on(i: int, q: Pl, d: Dictionary, dt: float) -> void:
	_leap[i] = 0.0 if q.st == Pl.CHARGE else maxf(0.0, _leap[i] - dt * 60.0)
	if _leap[i] <= 0.0:
		return
	d.hit_in = _leap[i] - LEAP_DOWN
	d.st = Pl.SWING if d.hit_in > 0.0 else Pl.RECOVER
	d.t = LEAP_UP + LEAP_DOWN - _leap[i]
	d.over = true
	d.jump = true
	d.side = 1
	d.tap = 0.0
	d.reach = 0.0
	d.contact = _leap_to[i]

var _high := false               # this kick smash comes home over the net higher than anybody can jump

func _way_up(m: MatchSim) -> bool:
	var z := MatchSim.zs(m.last_team)
	if m.ball.p.z * z > 0.0:         # it is over already
		return _high
	_high = false
	for k in range(1, 150):
		if m.path_bounces(k) > 1:
			break
		if m.path_at(k).z * z > 0.0:
			_high = m.path_at(k).y > T.JUMP_TOP
			break
	return _high

func _light(on: float) -> void:
	green = on
	_disc.visible = on > 0.0 and ball.visible
	_felt.set_shader_parameter("tone", on)

var _smash := false              # the smash spot is showing

func _aids(m: MatchSim, dt: float, b: Vector3) -> void:
	var s := roll.seat
	_signal(m, s, dt)
	fx.shadow.visible = ball.visible
	fx.shadow.position = Vector3(b.x, 0.012, b.z)
	fx.shadow.scale = Vector3.ONE * clampf(1.6 - b.y * 0.10, 0.7, 1.6)
	(fx.shadow.material_override as ShaderMaterial).set_shader_parameter("amount", clampf(1.25 - b.y * 0.09, 0.45, 1.2))
	# landing spot of anything coming our way
	var mine := s >= 0 and m.ph == MatchSim.Ph.RALLY and m.last_team != MatchSim.team(s)
	fx.land.visible = false
	if (mine or s < 0) and m.ph == MatchSim.Ph.RALLY and m.bounces == 0:
		for k in range(1, 150):
			if m.path_bounces(k) > 0:
				var p := m.path_at(k)
				fx.land.visible = Ball.inside(p) or absf(p.x) < T.half_w + 1.0
				fx.land.position = Vector3(p.x, 0.014, p.z)
				fx.land.scale = Vector3.ONE * clampf(0.55 + k * 0.012, 0.55, 1.3)
				(fx.land.material_override as ShaderMaterial).set_shader_parameter("col", UI.LEMON if Ball.inside(p) else UI.CORAL)
				(fx.land.material_override as ShaderMaterial).set_shader_parameter("amount", 0.85)
				break
	# a high ball is met long before it lands: show where to stand for the smash instead, as long as we can get there
	fx.stand.visible = false
	var sp: Array = m.smash_spot(s) if mine else [-1, Vector3.ZERO]
	var way_to := (sp[1] as Vector3) - m.pl[s].p if mine else Vector3.ZERO
	_smash = sp[0] >= 0 and way_to.length() < T.SPEED * (T.BACKPEDAL if way_to.z * MatchSim.zs(MatchSim.team(s)) > 0.0 else 1.0) * sp[0] * T.DT + (0.9 if _smash else 0.5)
	if _smash:
		var there := m.lit(s)
		fx.land.visible = false
		fx.stand.visible = true
		fx.stand.position = Vector3(sp[1].x, 0.018, sp[1].z)
		fx.stand.scale = Vector3.ONE * (1.3 if there else 1.3 + 0.08 * sin(_t * 9.0))
		var hs := fx.stand.material_override as ShaderMaterial
		hs.set_shader_parameter("col", UI.MINT if there else UI.CREAM)
		hs.set_shader_parameter("amount", 1.0)
	# one that can be jumped at right at the net needs no footprints: the ring around the ball says when
	var js: Array = m.jump_spot(s) if mine and not _smash else [-1]
	fx.drop.visible = false
	if m.ph == MatchSim.Ph.RALLY and m.last_kind == T.K.KICK and m.bounces == 1 and m.exited == 0 and _way_up(m):      # up there nobody can tell where it is
		fx.dots(fx.drop, Vector3(b.x, 0.03, b.z), b, 0.06, UI.CREAM, 0.0, 0.16)
	fx.reticle.visible = false
	power = -1.0
	sweep = -1.0
	fx.arrow.visible = false
	if s < 0:
		return
	var q := m.pl[s]
	var serving := m.server() == s and m.ph in [MatchSim.Ph.SERVE, MatchSim.Ph.TOSS]
	if m.ph in [MatchSim.Ph.RALLY, MatchSim.Ph.SERVE, MatchSim.Ph.TOSS] and (mine or serving):
		controls.point()
		var a := controls.aim
		var tgt := Vector2(a.x * T.half_w * 0.93, clampf(a.y * T.HALF_L, 2.6, 9.5))
		# outside on their half: with a clear way through the door the aim goes all the way to the net
		var kill := false
		var on_spot := false
		controls.to_net = false
		if mine and m.exited > 0:
			controls.to_net = m.pl[s].p.z * side < 0.0 and absf(m.pl[s].p.x) > T.half_w      # from their half it goes where it is aimed
			kill = MatchSim.net_kill(m.pl[s].p, side, a)
			if controls.to_net:
				tgt.y = clampf(a.y * T.HALF_L, T.SAVE_MIN, 9.0)
			if kill:
				tgt.y = 0.12
		if serving:
			var bx := -m.serve_x()
			tgt = Vector2(bx * clampf(a.x * bx * T.half_w, 0.35, T.half_w - 0.25), clampf(a.y * T.HALF_L, 4.2, 6.6))
			if m.ph == MatchSim.Ph.TOSS:
				if q.b & Inp.SLICE:
					tgt = Vector2(clampf(tgt.x, T.SLICE_IN - T.half_w, T.half_w - T.SLICE_IN), T.SLICE_AT)
				sweep = clampf((m.pt + roll.alpha + SEE if q.st == Pl.CHARGE else float(T.SERVE_AT - q.err)) / T.SERVE_SWEEP, 0.0, 1.0)      # once let go it stays, to see how close it was
		elif q.b & Inp.LOB and q.st == Pl.CHARGE and not controls.to_net:
			tgt.y = T.tune.lob_d1      # where a clean one lands
		elif q.b & Inp.TOUCH and q.st == Pl.CHARGE:
			tgt.y = clampf(a.y * T.HALF_L, 1.2, 2.8) if q.b & Inp.SLICE else clampf(a.y * T.HALF_L, 2.2, 4.8)
		elif q.st == Pl.CHARGE and _smash and (q.b == Inp.TOP or q.b == Inp.FLAT and absf(m.path_at(m.smash_spot(s)[0]).z) <= T.X4_FROM):
			var c0 := m.path_at(m.smash_spot(s)[0])
			var far := absf(c0.z)
			controls.to_net = far <= T.X4_FROM                                     # the stick has to reach right under you for an x4
			tgt.y = clampf(a.y * T.HALF_L, MatchSim.kick_min(far), 9.3)
			var rd := MatchSim.rulo_depth(c0, side, a) if teach and q.b == Inp.TOP else 0.0
			if rd > 0.0:                                                           # wide enough for a rulo: the marker jumps to the fence
				kill = true
				tgt = Vector2(signf(a.x) * (T.half_w - T.RULO_IN), rd)
			elif teach and (q.b == Inp.TOP or tgt.y <= T.X4_DEEP):                                        # where it has to land to jump highest; green when aimed there. In a match there is no help, for the rulo neither
				var best := MatchSim.kick_best(far, tgt.y)
				on_spot = MatchSim.aim_loss(tgt.y - best) <= 0.0
				fx.land.visible = true
				fx.land.position = Vector3(tgt.x, 0.016, -side * best)
				fx.land.scale = Vector3.ONE * 1.3
				(fx.land.material_override as ShaderMaterial).set_shader_parameter("col", UI.MINT if on_spot else UI.CREAM)
				(fx.land.material_override as ShaderMaterial).set_shader_parameter("amount", 0.85)
		fx.reticle.visible = true
		fx.reticle.position = fx.reticle.position.lerp(Vector3(tgt.x, 0.02, -side * tgt.y), 1.0 - exp(-dt * 40.0))
		if q.st == Pl.CHARGE and js[0] < 0 and not serving:            # a jump goes by its moment only
			power = q.charge
		var rc := fx.reticle.material_override as ShaderMaterial
		rc.set_shader_parameter("charge", 0.0)          # the preparation has its own arc, this one is only the aim
		rc.set_shader_parameter("col", UI.LEMON if kill else (UI.MINT if on_spot else UI.CREAM))
		rc.set_shader_parameter("amount", 0.95 if q.st == Pl.CHARGE else 0.55)
	# out of the cage there are no lines or walls to judge a ball by: show what is under it and where to wait
	# from its bounce on, not only once it is over the wall: every step counts
	var way := m.leaving() if mine else 0
	if way > 0:
		if m.exited > 0:
			fx.dots(fx.drop, Vector3(b.x, 0.03, b.z), b, 0.075, UI.CREAM, 0.0)
		var at := m.chase_spot(s)
		if at[0] >= 0:
			var st: Vector3 = at[1]
			fx.stand.visible = true
			fx.stand.position = Vector3(st.x, 0.02, st.z)
			var there := m.lit(s)
			fx.stand.scale = Vector3.ONE * (1.3 if there else 1.3 + 0.08 * sin(_t * 9.0))
			var sm := fx.stand.material_override as ShaderMaterial
			sm.set_shader_parameter("col", UI.MINT if there else UI.CREAM)
			sm.set_shader_parameter("amount", 1.0)
	# out of the side door, now
	if way == 1 and absf(m.pl[s].p.x) < T.half_w:
		var sx := signf(m.path_at(0 if m.exited > 0 else 60).x)
		fx.arrow.visible = true
		fx.arrow.position = Vector3(sx * (T.half_w - 0.4), 0.03, 0)
		fx.arrow.rotation = Vector3(-PI / 2, 0.0 if sx > 0 else PI, 0)
		(fx.arrow.material_override as ShaderMaterial).set_shader_parameter("col", UI.LEMON)
		(fx.arrow.material_override as ShaderMaterial).set_shader_parameter("amount", 1.0)

# ------------------------------------------------------------------ camera

func shake(v: float) -> void:
	_trauma = minf(1.0, _trauma + v * Opt.shake)

func _camera(m: MatchSim, dt: float, b: Vector3) -> void:
	var s := roll.seat
	if not ball.visible:                           # between points it lies wherever it stopped
		b = Vector3.ZERO
	var me := fruits[s].position if s >= 0 and fruits[s] else Vector3(b.x * 0.5, 0, 5.0 * side)
	var out := clampf(absf(me.x) - T.half_w, 0.0, 4.0)
	var v: Array = VIEWS[Opt.view]
	var p := Vector3(clampf(me.x * 0.30 + b.x * 0.10, -2.0, 2.0) * v[5] + signf(me.x) * out * 0.8, v[1] + out * 0.25, v[2] * side)
	var t := Vector3(clampf(me.x * 0.24 + b.x * 0.16, -2.2, 2.2) * v[5] + signf(me.x) * out * 0.8, 0.6 + (clampf(b.y - 3.6, 0.0, 5.0) * v[6] if Opt.tilt else 0.0), v[3] * side)
	var fov: float = v[4] + (6.0 if m.exited > 0 and m.ph == MatchSim.Ph.RALLY else 0.0)
	if s >= 0 and out > 0.0:                       # chasing it round to their half: come along
		var past := clampf(-me.z * side, 0.0, 10.0)
		p += Vector3(signf(me.x) * past * 0.55, 0.0, -side * past * 0.9)
		t += Vector3(signf(me.x) * past * 0.25, 0.0, -side * past * 0.5)
	if m.ph == MatchSim.Ph.OVER:
		var a := sin(m.pt * 0.006) * 0.55
		var w := maxi(m.winner, 0)
		var c := fruits[w * 2].position
		if not m.duel:
			c = (c + fruits[w * 2 + 1].position) * 0.5
		var gap := 5.2 + fruits[w * 2].position.distance_to(c) * 0.9
		t = c + Vector3(0, 0.75, 0)
		p = c + Vector3(sin(a) * gap, 1.9, -cos(a) * gap * MatchSim.zs(w))
		p.x = clampf(p.x, 0.3 - T.half_w, T.half_w - 0.3)
		fov = 46.0
	if v[5] == 0.0:                                # no shake or punch either
		_trauma = 0.0
		_kick = 0.0
	var w := 6.4 if m.ph != MatchSim.Ph.RALLY else 9.0
	if _cut:
		_fov = fov
	_fov = lerpf(_fov, fov, 1.0 - exp(-dt * w * 0.5))
	_travel(p, t, w, dt)
	_place(dt)

func next_view() -> void:
	Opt.view = (Opt.view + 1) % VIEWS.size()
	Opt.save_all()
	Sfx.ui("ui_move")

## Critically damped, so the camera eases into motion as well as out of it.
func _travel(p: Vector3, t: Vector3, w: float, dt: float) -> void:
	if _cut:
		_cut = false
		_cam_p = p
		_cam_t = t
		_cam_pv = Vector3.ZERO
		_cam_tv = Vector3.ZERO
	var k := 1.0 / (1.0 + 2.0 * w * dt + w * w * dt * dt)
	_cam_pv = (_cam_pv + (p - _cam_p) * w * w * dt) * k
	_cam_tv = (_cam_tv + (t - _cam_t) * w * w * dt) * k
	_cam_p += _cam_pv * dt
	_cam_t += _cam_tv * dt

func _place(dt: float) -> void:
	_trauma = maxf(0.0, _trauma - dt * 2.1)
	_kick = lerpf(_kick, 0.0, 1.0 - exp(-dt * 11.0))
	var s := _trauma * _trauma
	cam.look_at_from_position(_cam_p, _cam_t)
	cam.fov = clampf(UI.fov(_fov - _kick, get_viewport().get_visible_rect().size), 18.0, 100.0)
	if s > 0.0001:
		cam.position += cam.basis * Vector3(sin(_t * 71.0) + sin(_t * 43.0 + 1.3), sin(_t * 83.0 + 0.7) + sin(_t * 37.0), 0) * 0.055 * s
		cam.rotation.z += (sin(_t * 61.0) + sin(_t * 29.0 + 2.0)) * 0.010 * s

# ------------------------------------------------------------------ events -> feel

static func shot_name(k: int, b: int) -> String:
	if k == T.K.SERVE:
		return "SPIN SERVE" if b & Inp.TOP else ("SLICE SERVE" if b & Inp.SLICE else "FLAT SERVE")
	return "DOOR TAP" if k == T.K.JUMP and b & Inp.SLICE else T.K_NAME[k]

static func family(k: int, b := 0) -> String:
	if k == T.K.KICK: return "kick"
	if k == T.K.JUMP and b & Inp.SLICE: return "soft"
	if k in [T.K.SMASH, T.K.VIBORA, T.K.RULO, T.K.BAJADA, T.K.JUMP]: return "power"
	if k in [T.K.SLICE, T.K.BANDEJA, T.K.DROP, T.K.CHIQUITA] or k == T.K.SAVE and b & (Inp.SLICE | Inp.LOB) == Inp.SLICE: return "soft"
	return "plain"

func _event(e: Dictionary) -> void:
	_rec_ev.append(e)
	if _rec_ev.size() > 60:
		_rec_ev.pop_front()
	happened.emit(e)
	if not teach and roll.sim.replays:
		_log.note(e)
	var m := roll.sim
	match e.type:
		"hit": _on_hit(e, false)
		"ball": _on_ball(e, false)
		"flat":
			popped.emit("FLAT-FOOTED", roll.pl_pos(e.slot) + Vector3(0, 2.2, 0), UI.CORAL, 26)
		"exit":
			arena.cheer(0.9)
			Sfx.crowd("ooh", -3.0)
			var ours := roll.seat >= 0 and MatchSim.team(roll.seat) != m.last_team
			if e.kind == 1 and m.last_kind == T.K.JUMP:
				called.emit("OUT THE DOOR", "Run! Through the side door!" if ours else "Tapped it straight through", UI.LEMON)
			elif e.kind == 1:
				called.emit("SAVE IT!" if ours else "OUT OF THE CAGE", "Through the side door!" if ours else "Over the side fence", UI.LEMON)
			else:
				called.emit("BYE BYE", "Over the back wall", UI.LEMON)
		"point": _on_point(e)
		"swing":
			var high: bool = not e.ok and _too_high(m, e.slot)
			if high:
				_leap[e.slot] = LEAP_UP + LEAP_DOWN
				_leap_to[e.slot] = m.pl[e.slot].p + Vector3(0, T.JUMP_TOP - 0.2, -0.2 * MatchSim.zs(MatchSim.team(e.slot)))
			if e.slot == roll.seat and not e.ok and m.playable(e.slot):
				popped.emit("TOO HIGH" if high else e.get("why", "OUT OF REACH"), roll.pl_pos(e.slot) + Vector3(1.5 * MatchSim.zs(MatchSim.team(e.slot)), 1.75, 0), UI.CORAL, 32)
		"fault": called.emit("FAULT", "Second serve", UI.DIM)
		"let": called.emit("LET", "Clipped the tape. Again.", UI.DIM)
		"dash":
			Sfx.at("dash", m.pl[e.slot].p, -9.0)
			fx.burst("dust", m.pl[e.slot].p + Vector3(0, 0.06, 0), Vector3.UP)
			Sfx.at("squeak", m.pl[e.slot].p, -12.0)
			if fruits[e.slot]: fruits[e.slot].bump(1.6)
		"emote":
			var pool: Array = TALK[e.id]
			said.emit(e.slot, pool[posmod(e.tick / 7, pool.size())])
			var v := voice(e.slot)
			var at := m.pl[e.slot].p + Vector3(0, 1.4, 0)
			match int(e.id):
				1: Sfx.at("yell_vamos", at, 1.0, v)
				2: Sfx.at("hey", at, 0.0, v)
				3:
					for i in 4:
						get_tree().create_timer(i * 0.55).timeout.connect(Sfx.at.bind("clap", at, -2.0, 0.9))
				4: Sfx.at("laugh", at, 1.0, v)
				5: Sfx.at("hey", at, -3.0, v * 1.15)
				6: Sfx.at("yawn", at, 0.0, v)
				7: Sfx.at("kiss", at, 2.0, v)
		"ready":
			if m.golden():
				called.emit("GOLDEN POINT", "Next one takes it. No pressure.", UI.LEMON)
				Sfx.ui("beep", -4.0)
			elif e.slot == roll.seat:
				Sfx.ui("beep", -12.0, 1.3)
		"gold": called.emit("SWITCH", "They'll take it on the %s side" % ("right" if e.side == 0 else "left"), UI.LEMON)
		"game":
			if m.ph != MatchSim.Ph.OVER:
				called.emit("GAME", team_name(e.team), UI.TEAM[e.team])
				Sfx.ui("game_win", -6.0)
		"set": pass
		"tiebreak": called.emit("TIE-BREAK", "First to seven, lead by two", UI.LEMON)
		"match":
			called.emit("GAME, SET, MATCH", team_name(e.team), UI.TEAM[e.team])
			Sfx.ui("match_win" if roll.seat < 0 or MatchSim.team(roll.seat) == e.team else "point_lose", -3.0)
			Sfx.crowd("roar", 1.0)
			arena.cheer(1.0)
			for x: float in [-3.0, 0.0, 3.0]:
				fx.burst("confetti", Vector3(x, 6.0, MatchSim.zs(e.team) * 4.5), Vector3.DOWN)

func team_name(tm: int) -> String:
	var n := []
	for i in [tm * 2, tm * 2 + 1]:
		if not who[i].is_empty():
			n.append(str(who[i].name).trim_suffix(" (bot)"))
	return " & ".join(n)

func _on_hit(e: Dictionary, rp: bool) -> void:
	var i: int = e.slot
	var p: Vector3 = e.p
	var pw := clampf((float(e.power) - 9.0) / 26.0, 0.0, 1.0)
	var k: int = e.kind
	var mine := i == roll.seat
	var z := MatchSim.zs(MatchSim.team(i))
	var fam := family(k, e.get("btn", 0))
	var pitch := 0.62 if rp else 1.0
	var heavy: bool = k in [T.K.SMASH, T.K.KICK, T.K.BAJADA, T.K.RULO] and e.charge > 0.3 or k == T.K.JUMP and e.perfect and fam == "power"
	Sfx.at("hit_hard" if pw > 0.52 or heavy else ("hit_mid" if pw > 0.2 else "hit_soft"), p, lerpf(-5.0, 4.0, pw), pitch * lerpf(1.08, 0.92, pw))
	if e.perfect:
		Sfx.at("perfect", p, 0.0 if mine else -8.0, pitch)
	if e.charge > 0.35 or heavy:
		Sfx.at("grunt2" if pw > 0.6 else ("grunt1" if pw > 0.35 else "grunt0"), p, -5.0 + 5.0 * pw, voice(i) * pitch)
	if heavy:
		Sfx.at("whoosh_big", p, 0.0, pitch)
	var dir := Vector3(0, 0.25, -z)
	var skin: Color = Looks.ch(who[i].char).racket[1]
	fx.burst("spark", p, dir, TRAIL[fam] if e.perfect else Color(1, 0.95, 0.75), 0.25 + 0.75 * pw)
	if pw > 0.35 or e.perfect:
		fx.burst("juice", p, dir + Vector3(0, 0.4, 0), skin, 0.2 + 0.8 * pw)
	if e.perfect:
		fx.wave(p, TRAIL[fam], 1.0, 1.0)
	fx.trail_col = TRAIL[fam]
	fx.trail_pow = clampf(pw * 1.1 + (0.25 if e.perfect else 0.0), 0.05, 1.0)
	_squash = 1.0
	_squash_n = Vector3(0, 0.1, z).normalized()
	if fruits[i]:
		fruits[i].bump(-1.2 - 2.2 * pw)
		if e.perfect or heavy:
			fruits[i].flash(0.5 + 0.5 * pw)
	if rp:
		return
	# weight: the ball sticks for a few frames, the camera jolts, then it leaves in a hurry
	_stop = (0.018 + 0.055 * pw) * (1.25 if e.perfect else 1.0) * (1.0 if mine or heavy else 0.6)
	_pin = p
	_hold[i] = 0.01
	shake((0.10 + 0.62 * pw * pw) * (1.0 if mine else 0.5) + (0.18 if heavy else 0.0))
	_kick = maxf(_kick, (4.5 * pw * pw) * (1.0 if mine or heavy else 0.4))
	if heavy:
		_smash_glow = 1.0
		arena.cheer(0.55)
		if e.perfect and e.charge > 0.6:
			Sfx.crowd("ooh", -8.0)
	if mine:
		var c := UI.MINT
		var tx := "PERFECT"
		if e.exact:                                    # a serve, a jump, a real smash or a vibora: the moment counts
			if k == T.K.SERVE and not e.perfect:
				tx = "%s  %d ms" % ["EARLY" if e.err > 0 else "LATE", roundi((absi(e.err) - T.SERVE_OK) * 16.67)]
				c = UI.LEMON if absi(e.err) <= T.SERVE_GOOD else UI.CORAL
			elif not e.perfect:
				tx = "GOOD" if absi(e.err) <= T.PERFECT else ("EARLY" if e.err > 0 else "LATE")
				c = UI.LEMON if absi(e.err) <= T.GOOD else UI.CORAL
				if absi(e.err) > 1:
					tx += "  %d ms" % roundi(absi(e.err) * 16.67)
		elif k == T.K.BLOCK and e.foot > T.FOOT_OK:    # a tap is not meant to be more than that
			tx = "BLOCKED"
			c = UI.CREAM
		elif not e.perfect:
			tx = "GOOD" if e.q >= 0.72 else ("SO-SO" if e.q >= 0.5 else "POOR")
			c = UI.LEMON if e.q >= 0.72 else (UI.CREAM if e.q >= 0.5 else UI.CORAL)
		if e.get("pop", false):
			c = UI.CORAL
			tx = "POPPED UP  · it was still going up"
		elif e.get("beaten", false):
			c = UI.CORAL
			tx += "  · that one wants it dead on time" if e.err != 0 else "  · that one wants you in the right spot"
		elif e.get("mash", 0) > 0:
			tx += "  · one press only"
		elif not e.perfect and k != T.K.SERVE:         # and what it lost most by
			var by_feet: float = 1.0 - MatchSim.placed(e.foot)
			var by_prep: float = 0.0 if k in [T.K.JUMP, T.K.BLOCK] else (1.0 - T.PREP_0) * (1.0 - e.load)
			if k == T.K.JUMP and e.foot <= T.FOOT_OK:
				tx += "  · just reached it"
			elif not e.exact and e.err + T.LEAD > T.OPEN + 1 and by_prep < 0.3:
				tx += "  · let go too soon"
			elif not e.exact and e.err + T.LEAD < T.LEAD_MIN:
				tx += "  · let go too late"
			elif by_feet > maxf(by_prep, 0.05):
				tx += "  · badly placed" if e.foot >= 0.35 else "  · way off the ball"
			elif by_prep > 0.05:
				tx += "  · %d%% prepared" % roundi(e.load * 100.0)
		if e.get("dig", 0.0) > 0.4:
			tx += "  · at your feet"
		var beside := roll.pl_pos(i) + Vector3(1.5 * z, 1.75, 0)        # next to me, clear of the far court
		popped.emit(tx, beside, c, 40 if e.perfect else 32)
		var pct := ""
		if k in [T.K.KICK, T.K.RULO]:                 # and what it lost most by, beyond timing and feet
			var by_load: float = (1.0 - T.PREP_0) * (1.0 - e.load)
			var by_aim := MatchSim.aim_loss(e.aim_off)
			pct = "  %d%%" % roundi(e.grade * 100.0)
			if e.far_net > maxf(0.04, maxf(by_load, by_aim)):
				pct += "  · closer to the net"
			elif maxf(by_load, by_aim) > 0.04:
				pct += ("  · aim deeper" if e.aim_off < 0.0 else "  · aim shorter") if by_aim > by_load else "  · only %d%% prepared" % roundi(e.load * 100.0)
			if e.corner:
				pct += "  · into the side glass"
		popped.emit(shot_name(k, e.btn) + pct + ("  OFF THE GLASS" if e.wall and k != T.K.JUMP else ""), beside - Vector3(0, 0.4, 0), UI.CREAM, 24)
		if controls.pad:
			for j in Input.get_connected_joypads():
				Input.start_joy_vibration(j, 0.3 + 0.5 * pw, 0.2 + 0.8 * pw * pw, 0.08 + 0.14 * pw)
	elif k in [T.K.SAVE, T.K.VIBORA, T.K.BANDEJA, T.K.SMASH, T.K.KICK, T.K.BAJADA, T.K.RULO, T.K.JUMP]:
		popped.emit(shot_name(k, e.btn), p + Vector3(0, 0.7, 0), UI.TEAM[MatchSim.team(i)], 26)
	if k == T.K.SAVE:
		arena.cheer(1.0)
		Sfx.crowd("roar", -3.0)
		called.emit("EXIT SAVE!", str(who[i].name).trim_suffix(" (bot)") + " went shopping and came back with it", UI.MINT)

func _on_ball(e: Dictionary, rp: bool) -> void:
	var p: Vector3 = e.p
	var n: Vector3 = e.n
	var sp := clampf(float(e.speed) / 22.0, 0.0, 1.0)
	var pitch := 0.62 if rp else 1.0
	var db := lerpf(-16.0, 1.0, sqrt(sp))
	_squash = maxf(_squash, sp * 0.9)
	_squash_n = n
	match int(e.hit):
		Ball.FLOOR:
			Sfx.at("bounce", p, db, pitch)
			if sp > 0.12:
				fx.burst("dust", p + Vector3(0, 0.02, 0), Vector3.UP, Color(0, 0, 0, 0), 0.3 + 0.7 * sp)
				if not rp: fx.mark(p, sp)
		Ball.GLASS:
			Sfx.at("glass", p, db + 1.0, pitch)
			arena.wall_hit(p)
			fx.burst("glass", p, n, Color(0, 0, 0, 0), 0.2 + 0.8 * sp)
			if not rp: shake(0.22 * sp)
		Ball.MESH:
			Sfx.at("mesh", p, db + 1.0, pitch)
			arena.wall_hit(p)
			fx.burst("spark", p, n, Color(0.9, 0.9, 1.0), 0.25)
		Ball.NET: Sfx.at("net", p, db + 2.0, pitch)
		Ball.CORD: Sfx.at("cord", p, 2.0, pitch)

func _on_point(e: Dictionary) -> void:
	var w: int = e.team
	var ours := roll.seat < 0 or MatchSim.team(roll.seat) == w
	var big: bool = e.hot > 0 or e.why in [MatchSim.Why.X3, MatchSim.Why.X4]
	var great := big or roll.sim.rally >= 14
	Sfx.crowd("roar" if great else "applause", (0.0 if big else -5.0) if great else -3.0)
	arena.cheer(1.0 if big else 0.45)
	if roll.seat >= 0:
		Sfx.ui("point_win" if ours else "point_lose", -10.0)
	var line: String = Hud.line(e.why, e.tick)
	match int(e.why):
		MatchSim.Why.X3: called.emit("POR TRES!", line, UI.LEMON)
		MatchSim.Why.X4: called.emit("POR CUATRO!", line, UI.LEMON)
		_:
			var tx: String = MatchSim.WHY_TXT[e.why].to_upper()
			if e.why == MatchSim.Why.OUTPLAYED and e.kind >= 0:
				tx = T.K_NAME[e.kind] + " WINNER"
			called.emit(tx, line, UI.TEAM[w])
	if big:
		fx.burst("confetti", Vector3(0, 5.5, MatchSim.zs(w) * 4.0), Vector3.DOWN)

# ------------------------------------------------------------------ replays

func _record() -> void:
	var m := roll.sim
	if m.tick == _last_tick or in_replay:
		return
	_last_tick = m.tick
	var ps := []
	for i in 4:
		var q := m.pl[i]
		ps.append([q.p, q.v, q.st, q.t, q.charge, q.hit_at, q.over, q.side, Vector3(q.hx, q.hy, q.hz), q.b, 1.0 - q.last_q])
	_rec.append([m.tick, m.ball.p, m.ball.v, ps])
	if _rec.size() > REC:
		_rec.pop_front()

func _replay_start() -> void:
	var hit := {}
	for e in _rec_ev:
		if e.type == "hit":
			hit = e
	if hit.is_empty() or _rec.size() < 60:
		return
	_rp_hit = hit.tick
	_rp_slot = hit.slot
	_rp_kind = hit.kind
	_rp = maxf(_rp_hit - 42.0, float(_rec[0][0]))
	_rp_end = float(_rec[-1][0]) - 1.0
	_rp_ev = 0
	_rp_i = 0
	while _rp_ev < _rec_ev.size() and _rec_ev[_rp_ev].tick <= _rp:
		_rp_ev += 1
	in_replay = true
	_cuts()
	fx.reset_trail()
	Sfx.ui("slowmo_in", -6.0)
	arena.hide_back(0)
	var h: Vector3 = hit.p
	var z := MatchSim.zs(MatchSim.team(_rp_slot))
	var out := absf(h.x) > T.half_w
	var sx := signf(h.x) if out else (-1.0 if h.x > 0.0 else 1.0)
	_cam_p = Vector3(h.x + sx * 3.1, 1.15, h.z - z * 3.0)
	if not out:
		_cam_p.x = clampf(_cam_p.x, 0.4 - T.half_w, T.half_w - 0.4)
		if _cam_p.z * z < 0.35:                        # stay on this side of the net tape
			_cam_p.y = 1.7
	_cut = true
	_fov = 50.0

func _replay_stop() -> void:
	in_replay = false
	_cuts()
	_rec.clear()
	fx.reset_trail()
	arena.hide_back(int(side))
	_off = Vector3.ZERO
	_stop = 0.0
	_cut = true

func _cuts() -> void:
	for f in fruits:
		if f:
			f.cut()

func _replay(dt: float) -> void:
	var gap := absf(_rp - _rp_hit)
	var speed := lerpf(0.22, 0.62 if _rp < _rp_hit else 0.5, smoothstep(4.0, 12.0, gap))
	_rp = minf(_rp + dt * 60.0 * speed, _rp_end)
	while _rp_i < _rec.size() - 2 and float(_rec[_rp_i + 1][0]) <= _rp:      # a slow frame may cover several ticks
		_rp_i += 1
	var a: Array = _rec[_rp_i]
	var b: Array = _rec[_rp_i + 1]
	var f := clampf((_rp - float(a[0])) / maxf(1.0, float(b[0] - a[0])), 0.0, 1.0)
	while _rp_ev < _rec_ev.size() and _rec_ev[_rp_ev].tick <= _rp:
		var e := _rec_ev[_rp_ev]
		_rp_ev += 1
		if e.type == "hit": _on_hit(e, true)
		elif e.type == "ball": _on_ball(e, true)
	var bp := Vector3(a[1]).lerp(b[1], f)
	if Vector3(a[1]).distance_to(b[1]) > 1.5:
		bp = b[1]
	var sdt := dt * speed
	ball.visible = true
	_ball_at(bp, a[2], Vector3.ZERO, sdt)
	fx.trail.visible = true
	fx.draw_trail(bp, sdt, cam.global_position)
	fx.shadow.visible = true
	fx.shadow.position = Vector3(bp.x, 0.012, bp.z)
	fx.land.visible = false; _light(0.0); ring = -1.0; fx.drop.visible = false; fx.stand.visible = false; fx.reticle.visible = false; fx.arrow.visible = false
	for i in 4:
		tags[i].visible = false
		if fruits[i] == null:
			continue
		var pa: Array = a[3][i]
		var pb: Array = b[3][i]
		var tm := MatchSim.team(i)
		var d := _d[i]
		d.pos = Vector3(pa[0]).lerp(pb[0], f)
		d.vel = pa[1]
		d.st = pa[2]
		d.t = float(pa[3]) + _rp - float(a[0])
		d.charge = pa[4]
		d.hit_in = float(pa[5]) - _rp if pa[5] > 0 else 99.0
		if d.st != Pl.CHARGE:
			d.over = pa[6]; d.side = pa[7]
		else:                                      # wind up for the stroke that is coming
			for j in range(_rp_i, _rec.size()):
				if _rec[j][3][i][2] == Pl.SWING:
					d.over = _rec[j][3][i][6]; d.side = _rec[j][3][i][7]
					break
		d.contact = pa[8]; d.btn = pa[9]
		d.look = bp
		d.emote = 0; d.mood = 0; d.serve = false; d.live = true; d.reach = pa[10]
		var base := PI if tm == 0 else 0.0
		var to: Vector3 = bp - d.pos
		var lim := 0.35 if d.st in [Pl.SWING, Pl.RECOVER] else 0.9
		d.yaw = base + clampf(wrapf(atan2(to.x, to.z) - base, -PI, PI), -lim, lim)
		fruits[i].drive(d, sdt)
	if auto_cam:
		var hp: Vector3 = Vector3(a[3][_rp_slot][0]) + Vector3(0, 1.35, 0)
		var w := smoothstep(_rp_hit - 4.0, _rp_hit + 16.0, _rp)
		var t := hp.lerp(bp, 0.35 + 0.65 * w)
		_travel(_cam_p, t, 14.0, dt)
		_cam_p += Vector3(0, 0.10 * dt, 0) + (_cam_t - _cam_p).normalized() * dt * 0.12
		_fov = lerpf(_fov, 44.0 if _rp < _rp_hit else 58.0, 1.0 - exp(-dt * 2.5))
		_place(dt)
	if _rp >= _rp_end:
		_replay_stop()
