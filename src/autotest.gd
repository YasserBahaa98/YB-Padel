extends Node
## Bot-driven online client for the real Worker:
##   -- autotest host file=code.txt humans=3 games=2 [relay] [lag=60] [loss=0.02]
##   -- autotest join file=code.txt [relay] [gap=4000] ...
## gap: every 15 s the program freezes that long, or in turn the direct line goes dead that long, so points have to be replayed.
## Prints one RESULT line and quits.

var o := {}
var role := ""
var t := 0.0
var joined := false
var done := false
var wait := 0.0
var rtts := []

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	role = a[1]
	for x in a.slice(2):
		var kv := x.split("=")
		o[kv[0]] = kv[1] if kv.size() > 1 else "1"
	NetLog.path = "user://connection_%s.log" % o.get("name", role)
	Net.force_relay = o.has("relay")
	Net.lag_ms = float(o.get("lag", "0"))
	Net.jitter_ms = Net.lag_ms * 0.15
	Net.loss = float(o.get("loss", "0"))
	Net.me = {"name": o.get("name", role), "char": 0}
	Net.local_input = func() -> int: return Bot.think(Net.roll.sim, Net.roll.seat) if Net.roll and Net.roll.seat >= 0 else Inp.none()
	Net.closed.connect(func(r: String) -> void: _finish("CLOSED " + r))
	Net.note.connect(func(s: String) -> void: print(role, " note: ", s))
	if role == "host":
		Net.cfg.games = int(o.get("games", "2"))
		Net.host()
		Net.cfg.duel = o.has("swap")
		Net.cfg.narrow = o.has("narrow")

func _process(d: float) -> void:
	t += d
	if role != "host" and not joined:
		if FileAccess.file_exists(o.file):
			var c := FileAccess.get_file_as_string(o.file)
			if c.length() == 4:
				joined = true
				Net.join(c)
	if role == "host" and not joined and Net._ws_open and Net.status == "":
		joined = true
		var f := FileAccess.open(o.file, FileAccess.WRITE)
		f.store_string(Net.code)
		f.close()
	if role == "host" and Net.roll == null and not done and Net.players.size() >= int(o.get("humans", "3")):
		wait += d
		if wait > 1.0:
			wait = -1e9
			print("host start, seats ", Net.seats)
			Net.start_match()
			Net.roll.sim.replays = false
	if Net.roll and o.has("gap") and not done:
		_gap -= d
		if _gap < 0.0:
			_gap = 15.0
			_gaps += 1
			print(role, " gap ", _gaps, " pts ", Net.roll.sim.pts, " ph ", Net.roll.sim.ph)
			if _gaps % 2:
				OS.delay_msec(int(o.gap))
			elif Net._peers.has(0) and Net._peers[0].rtc:
				var l: Link = Net._peers[0].rtc
				l.loss = 1.0
				get_tree().create_timer(float(o.gap) / 1000.0).timeout.connect(func() -> void: l.loss = Net.loss)
	if Net.roll and o.has("end") and t > 20.0 and not _ended:      # the host goes away for good or for a while
		_ended = true
		print(role, " ends by ", o.end, " pts ", Net.roll.sim.pts, " ph ", Net.roll.sim.ph)
		match o.end:
			"quit": Net.leave("bye")
			"crash": OS.kill(OS.get_process_id())
			_: OS.delay_msec(int(o.end))
	if Net.roll and Net.mode + Net.code != _where:
		_where = Net.mode + Net.code
		print(role, " ", Net.me.name, " is ", Net.mode, " at %.1f s, pts " % t, Net.roll.sim.pts, " seats ", Net.seats)
	if Net.roll and str(Net.away) != _away:
		_away = str(Net.away)
		print(role, " away ", _away, " at tick ", Net.roll.sim.tick, " pts ", Net.roll.sim.pts, " games ", Net.roll.sim.games, " pt ", Net.roll.sim.pt)
	if Net.roll and o.has("swap") and not done:
		_swaps()
	if Net.roll and not done:
		if Engine.get_process_frames() % 60 == 0 and Net.roll.rtt > 0:
			rtts.append(Net.roll.rtt)
		if Net.roll.sim.ph == MatchSim.Ph.OVER:
			wait = maxf(wait, 0.0) + d
			if wait > 3.0:
				var m := Net.roll.sim
				rtts.sort()
				_finish("sets %s games %s winner %d points_won %d,%d hits %s | path %s rtt %d corrections %d rewinds %d" % [m.sets, m.games, m.winner,
					m.pl[0].winners + m.pl[1].winners, m.pl[2].winners + m.pl[3].winners, m.pl.map(func(p: Pl) -> int: return p.hits),
					Net.conn_kind() if role != "host" else str(Net.players.values().map(func(p: Dictionary) -> String: return p.kind)),
					rtts[rtts.size() / 2] if rtts else 0, Net.roll.corrections, Net.roll.rewinds])
	if Net.roll and Engine.get_process_frames() % 1800 == 0:
		var m := Net.roll.sim
		print("%s at %d s: tick %d ph %d pt %d games %s pts %s rally %d hits %s" % [role, t, m.tick, m.ph, m.pt, m.games, m.pts, m.rally, m.pl.map(func(p: Pl) -> int: return p.hits)])
	if t > float(o.get("max", "1800")):
		_finish("TIMEOUT ph %s" % (Net.roll.sim.ph if Net.roll else -1))

## swap: singles for three. The one on the bench asks, a guest gives up a seat, then the host does, then the last one.
var _from := []
func _swaps() -> void:
	if _from.is_empty():
		_from = Net.seats.duplicate()
	if Net.seats != _from:
		print(role, " seats ", Net.seats, " bench ", Net.queue, " at tick ", Net.roll.sim.tick)
		_from = Net.seats.duplicate()
		_n += 1
	if Net.queue.has(Net.my_id) and not _asked and Net.roll.sim.ph == MatchSim.Ph.RALLY:
		_asked = true
		Net.hand_key()
	elif Net.seats.has(Net.my_id) and not _gave and not Net.offer().is_empty() and Net.roll.sim.ph == MatchSim.Ph.RALLY and _n == (1 if role == "host" else 2 if _asked else 0):
		_gave = true
		Net.hand_key()
	var m := Net.roll.sim
	if _n == 3 and _hit0 < 0:
		_hit0 = m.pl.reduce(func(a: int, p: Pl) -> int: return a + p.hits, 0)
	elif _n == 3 and m.pl.reduce(func(a: int, p: Pl) -> int: return a + p.hits, 0) >= _hit0 + 12 and m.ph == MatchSim.Ph.SERVE:
		_finish("sets seats %s bench %s | mine %d, games %s pts %s rtt %d" % [Net.seats, Net.queue, Net.roll.seat, m.games, m.pts, Net.roll.rtt])

var _gap := 15.0
var _gaps := 0
var _away := "[]"
var _ended := false
var _where := ""
var _hit0 := -1
var _n := 0
var _asked := false
var _gave := false

func _finish(s: String) -> void:
	if done:
		return
	if Net.roll:
		s += " relayed %.1f/s" % (RelayLink.count / maxf(1.0, Net.roll.sim.tick / 60.0))
	done = true
	print("RESULT ", role, " ", o.get("name", ""), " ", s)
	await get_tree().create_timer(4.0 if role == "host" else 0.5).timeout
	get_tree().quit()
