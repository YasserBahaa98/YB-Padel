extends Node
## Bot-driven online client for the real Worker:
##   -- autotest host file=code.txt humans=3 games=2 [relay] [lag=60] [loss=0.02]
##   -- autotest join file=code.txt [relay] ...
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

func _finish(s: String) -> void:
	if done:
		return
	done = true
	print("RESULT ", role, " ", o.get("name", ""), " ", s)
	await get_tree().create_timer(4.0 if role == "host" else 0.5).timeout
	get_tree().quit()
