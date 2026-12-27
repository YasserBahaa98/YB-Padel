extends RefCounted
## Scripted-input proofs: a human-like input script (hold, release on the timing ring) produces every shot.
var h

## Opponent feeds a ball; slot 0 plays it with `btn`, releasing `off` ticks from perfect. Everyone else stands still.
static func setup(m: MatchSim, o: Dictionary) -> void:
	m.replays = false
	m.pl[1].on = false
	m.ph = MatchSim.Ph.RALLY
	m.last_team = 1
	m.last_slot = 2
	m.last_kind = o.get("fk", T.K.FLAT)
	m.bite = o.get("bite", 1.0)
	m.rally = 5
	m.ball.p = o.get("from", Vector3(0, 1, -7))
	var r := Shots.solve(m.ball.p, o.to, o.get("top", 0.0), 0.0, o.get("pace", 12.0), o.get("clr", 0.4))
	m.ball.v = r[0]; m.ball.s = r[1]; m.ball.kick = o.get("kick", 0.0)
	m.pl[0].p = o.at
	m.pl[2].p = o.get("opp", Vector3(-4, 0, -1))
	m.pl[3].p = o.get("opp2", Vector3(-4, 0, -2))
	o["run"] = o.get("run", []).duplicate()         # waypoints to run to first

## What the scripted human presses this tick.
static func press(m: MatchSim, o: Dictionary, hit_done: bool) -> int:
	var hold: int = o.get("hold", 40)
	var run: Array = o.run
	var btn := 0
	var mv := Vector2.ZERO
	var q := m.pl[0]
	if run.size() > 0:
		var d: Vector3 = run[0] - q.p
		mv = Vector2(d.x, d.z) * 4.0
		if d.length() < 0.25 and run.size() > 1:
			run.pop_front()
		elif d.length() > 2.0 and q.dash_cd == 0:
			btn |= Inp.DASH
	var best := m.best_contact(0, 90)
	if q.st == Pl.CHARGE:
		if best < 0 or best > T.LEAD + int(o.get("off", 0)):
			btn |= o.btn
	elif {"": true, "wall": m.walled and m.bounces > 0, "exit": m.exited > 0}[o.get("wait", "")] and q.st == Pl.IDLE and not hit_done and best >= 0 and best <= T.LEAD + hold + int(o.get("off", 0)):
		btn |= o.btn
	return Inp.pack(mv, o.get("aim", Vector2(0, 0.7)), btn)

static func scenario(o: Dictionary) -> Dictionary:
	var m := MatchSim.new()
	setup(m, o)
	var res := {"events": [], "hit": {}, "point": {}, "x": 0, "m": m}
	for k in 900:
		m.step([press(m, o, not res.hit.is_empty()), Inp.none(), Inp.none(), Inp.none()])
		for e in m.events:
			res.events.append(e)
			if e.type == "hit" and e.slot == 0:
				res.hit = e
			elif e.type == "exit":
				res.x = e.kind
			elif e.type == "point":
				res.point = e
				return res
		m.events.clear()
	return res

const BASE := {"to": Vector3(0.7, 0, 5.2), "at": Vector3(0, 0, 8.6), "pace": 12.0}
const OVERH := {"to": Vector3(0.3, 0, 4.6), "at": Vector3(0, 0, 2.8), "pace": 6.0, "clr": 3.0}

func _is(o: Dictionary, base: Dictionary, kind: int, win := true) -> Dictionary:
	var d := base.duplicate(true)
	d.merge(o, true)
	var r := scenario(d)
	var name := T.K_NAME[kind]
	h.ok(not r.hit.is_empty() and r.hit.kind == kind, "%s: got %s" % [name, T.K_NAME[r.hit.kind] if r.hit else "no contact"])
	if win and r.hit:
		h.ok(r.point and r.point.team == 0, "%s should land in: %s" % [name, r.point])
	return r

func test_ground_shots() -> void:
	_is({"btn": Inp.FLAT}, BASE, T.K.FLAT)
	_is({"btn": Inp.TOP}, BASE, T.K.FLAT)
	_is({"btn": Inp.SLICE}, BASE, T.K.SLICE)
	_is({"btn": Inp.LOB}, BASE, T.K.LOB)
	_is({"btn": Inp.TOP | Inp.TOUCH}, BASE, T.K.CHIQUITA)
	_is({"btn": Inp.SLICE | Inp.TOUCH}, BASE, T.K.DROP)
	_is({"btn": Inp.FLAT, "hold": 3}, BASE, T.K.BLOCK)

func test_lob_clears_net_players() -> void:
	var d := BASE.duplicate(true)
	d.merge({"btn": Inp.LOB, "aim": Vector2(0, 1)})
	var m: Dictionary = scenario(d)
	h.ok(m.hit.p.y < 1.5, "lob from a normal ball")
	var r := Shots.solve(m.hit.p, Vector3(0, 0, -9.0), 1.0, 0.0, 5.0, 2.6)
	var b := Ball.new(); b.p = m.hit.p; b.v = r[0]; b.s = r[1]
	while b.p.z > -2.6: b.step(1.0 / 120)
	h.ok(b.p.y > 3.4, "lob height over a net player %.2f" % b.p.y)

func test_net_shots() -> void:
	_is({"btn": Inp.FLAT, "to": Vector3(0.7, 0, 6), "at": Vector3(0, 0, 2.6), "hold": 20, "pace": 15.0}, BASE, T.K.VOLLEY)

func test_overheads() -> void:
	_is({"btn": Inp.SLICE, "hold": 12}, OVERH, T.K.BANDEJA)
	_is({"btn": Inp.SLICE, "hold": 40}, OVERH, T.K.VIBORA)
	_is({"btn": Inp.FLAT, "aim": Vector2(0.5, 0.9)}, OVERH, T.K.SMASH)

const X4 := {"btn": Inp.TOP, "aim": Vector2(0, 0.16), "to": Vector3(0.35, 0, 3.6), "at": Vector3(0, 0, 2.3), "pace": 6.0, "clr": 3.0, "hold": 52}

func test_x4_over_the_back() -> void:
	var r := _is(X4, OVERH, T.K.KICK)
	h.ok(r.x == 2 and r.point.why == MatchSim.Why.X4, "x4: exit %s, %s" % [r.x, r.point])

func test_x3_over_the_side() -> void:
	var r := _is({"btn": Inp.TOP, "aim": Vector2(0.6, 0.4), "hold": 52}, OVERH, T.K.KICK)
	h.ok(r.x == 1 and r.point.why == MatchSim.Why.X3, "x3: exit %s, %s" % [r.x, r.point])

func test_x4_needs_skill() -> void:
	var r := scenario(OVERH.merged(X4, true).merged({"hold": 4}, true))
	h.ok(r.x != 2, "an uncharged smash must not go x4")
	r = scenario(OVERH.merged({"btn": Inp.TOP, "aim": Vector2(0, 0.4)}))
	h.ok(r.x != 2, "nor one aimed at the middle of their court")

func test_wall_returns() -> void:
	var r := _is({"wait": "wall", "btn": Inp.TOP, "to": Vector3(0.6, 0, 6.6), "at": Vector3(0, 0, 8.0), "pace": 16.0, "hold": 20}, BASE, T.K.FLAT)
	h.ok(r.hit and r.hit.wall, "played off the back glass")
	r = _is({"wait": "wall", "btn": Inp.FLAT, "to": Vector3(0.6, 0, 7.6), "at": Vector3(0, 0, 7.6), "pace": 15.0, "top": 6.0, "hold": 20}, BASE, T.K.BAJADA)
	h.ok(r.hit and r.hit.wall, "bajada comes off the back glass")

func test_exit_save() -> void:
	# opponent goes por tres over the right fence; slot 0 runs out of the door and brings it back
	var r := _is({"wait": "exit", "btn": Inp.TOP, "from": Vector3(-1, 2.8, -2.6), "fk": T.K.KICK, "to": Vector3(1.8, 0, 5.0), "pace": 18.0, "clr": 0.1, "top": 10.0, "kick": 0.4,
		"at": Vector3(3.2, 0, 5.5), "run": [Vector3(4.4, 0, 1.4), Vector3(5.6, 0, 1.4), Vector3(7.6, 0, 5.0)], "hold": 30, "aim": Vector2(0, 0.6)}, BASE, T.K.SAVE)
	h.ok(r.events.any(func(e): return e.type == "exit"), "the ball left the court first")

## The same preparation from the same spot is the same shot, whenever the button is let go.
func test_any_moment_is_the_same_shot() -> void:
	for x: Array in [[BASE, 0], [OVERH, 0], [{"to": Vector3(0.7, 0, 6), "at": Vector3(0, 0, 2.6), "pace": 15.0}, 0]]:
		var ps := []
		var land := []
		for off in [-4, -2, 0, 3, 6, 9]:
			var r := scenario(x[0].merged({"btn": Inp.FLAT, "off": off, "hold": 90}))
			h.ok(not r.hit.is_empty(), "off %d" % off)
			ps.append(snappedf(r.hit.power, 0.1))
			var at: Array = r.events.filter(func(e: Dictionary) -> bool: return e.type == "ball" and e.hit == Ball.FLOOR and e.p.z < 0.0)
			land.append(at[0].p if at else Vector3.ZERO)
		var far := land.map(func(p: Vector3) -> float: return p.distance_to(land[2])).max() as float
		print("    let go 4 ticks late to 10 early: %s m/s, lands within %.2f m" % [ps, far])
		h.ok(ps.max() - ps.min() < 2.2 and far < 0.5, "always the same, but for the little less preparation of who lets go early")
