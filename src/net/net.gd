extends Node
## Autoload "Net": rooms, roster, seats, and the running match (solo, host or client).

signal changed                    # roster / seats / status
signal started                    # a match began (roll is new)
signal ended                      # back to the lobby
signal closed(reason: String)
signal note(text: String)

const VERSION := 1
const LETTERS := "ABCDEFGHJKLMNPQRSTUVWXYZ"
const DIRECT_WAIT := 7000.0       # ms before giving up on P2P
const STALE := 2500.0

var mode := "off"                 # off | solo | host | client
var code := ""
var my_id := 0
var me := {"name": "Player", "char": 0}
var players := {}                 # id -> {name, char, ping, kind}
var seats := [0, -1, -1, -1]      # slot -> player id, -1 = bot
var queue: Array = []             # waiting / spectating ids, next first
var cfg := {"duel": false, "games": 3, "sets": 1}
var roll: Roll
var gen := 0
var status := ""
var winners_stay := true

# test hooks
var force_relay := false
var lag_ms := 0.0
var jitter_ms := 0.0
var loss := 0.0
var local_input: Callable = func() -> int: return Inp.none()

var _ws: WebSocketPeer
var _ws_open := false
var _ws_ping := 0.0
var _retry := 0.0
var _orphan := false             # the room said the host is gone, while the direct line may still be alive
var _token := ""
var _peers := {}                  # id -> {rtc, relay, path, heard, echo, hello}
var _frame := 0
var _t0 := 0.0
var _over_t := 0
var _key := ""
var _url := ""

func _ready() -> void:
	process_priority = -10
	_token = Crypto.new().generate_random_bytes(12).hex_encode()
	var c := ConfigFile.new()
	if c.load("res://secret.cfg") == OK:
		_key = c.get_value("net", "key", "")
		_url = c.get_value("net", "url", "")

## The WebRTC library deadlocks when Windows unloads it, leaving a ghost process. Everything is saved by now, so just go.
func _exit_tree() -> void:
	leave()
	if RtcLink.used:
		OS.kill(OS.get_process_id())

func can_online() -> bool:
	return _key != "" and _url != ""

# ------------------------------------------------------------------ entering / leaving

func solo(duel := false) -> void:
	leave()
	mode = "solo"
	cfg.duel = duel
	players = {0: _me_entry()}
	_reset_seats()
	changed.emit()

func host() -> void:
	leave()
	mode = "host"
	cfg.duel = false
	code = ""
	for i in 4:
		code += LETTERS[randi() % LETTERS.length()]
	players = {0: _me_entry()}
	_reset_seats()
	_connect()

func join(room: String) -> void:
	leave()
	mode = "client"
	code = room.strip_edges().to_upper()
	_connect()

func leave(reason := "") -> void:
	for id in _peers:
		_close_peer(_peers[id])
	_peers.clear()
	if _ws:
		_ws.close()
		_ws = null
	_ws_open = false
	_retry = 0.0
	_orphan = false
	var was := mode
	mode = "off"
	my_id = 0
	roll = null
	players = {}
	queue = []
	status = ""
	if was != "off" and reason != "":
		closed.emit(reason)

func _me_entry() -> Dictionary:
	return {"name": me.name, "char": me.char, "ping": 0, "kind": "host"}

func _reset_seats() -> void:
	seats = [0, -1, -1, -1]
	queue = []

func _connect() -> void:
	if not can_online():
		leave.call_deferred("This build has no online key (secret.cfg).")
		return
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 1 << 18
	_ws.outbound_buffer_size = 1 << 18
	var hd := PackedStringArray(["x-yb-key: " + _key])
	if mode == "host":
		hd.append("x-yb-host: " + _token)
	_ws.handshake_headers = hd
	_ws_open = false
	_t0 = Link.now()
	status = "Opening the club..." if mode == "host" else "Knocking on the door..."
	if _ws.connect_to_url(_url + "/room/" + code) != OK:
		leave.call_deferred("Could not reach the server.")
	changed.emit()

# ------------------------------------------------------------------ signalling

func _poll_ws() -> void:
	if _ws == null:
		if _retry > 0.0 and Link.now() > _retry and mode in ["host", "client"]:
			_retry = 0.0
			_connect()
		return
	_ws.poll()
	var st := _ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		if not _ws_open:
			_ws_open = true
			_ws.set_no_delay(true)
		if Link.now() > _ws_ping:
			_ws_ping = Link.now() + 25000.0
			_ws.send_text("ping")
	while _ws and _ws.get_available_packet_count() > 0:
		var b := _ws.get_packet()
		if _ws.was_string_packet():
			var s := b.get_string_from_utf8()
			if s != "pong":
				var d: Variant = JSON.parse_string(s)
				if d is Dictionary:
					_signal(d)
		elif b.size() > 1 and _peers.has(b[0]):
			_peers[b[0]].relay._got(b.slice(1), true)
	if _ws and st == WebSocketPeer.STATE_CLOSED:
		_ws_closed(_ws.get_close_code())

func _ws_closed(c: int) -> void:
	var was := _ws_open
	_ws = null
	_ws_open = false
	if c == 4009:                  # code collision: pick another
		host()
	elif c == 4004:
		leave("The host left." if _orphan else "No room with code %s. Check the letters, or ask the host to open it." % code)
	elif c == 4008:
		leave("That room is full.")
	elif _any_direct():            # the match survives on P2P; quietly get the room back
		_orphan = _orphan or c == 4001
		_retry = Link.now() + 3000.0
	elif c == 4001:
		leave("The host left.")
	elif not was:
		leave("Could not enter the room. Check your internet, or ask for the latest zip.")
	elif mode == "host" and not _peers.is_empty() or mode == "host":
		_retry = Link.now() + 2000.0
	else:
		leave("Connection to the room was lost.")

func _any_direct() -> bool:
	for id in _peers:
		if _peers[id].path == "direct" and Link.now() - _peers[id].heard < STALE:
			return true
	return false

func _sig(to: int, d: Dictionary) -> void:
	if _ws and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		d["to"] = to
		_ws.send_text(JSON.stringify(d))

func _signal(d: Dictionary) -> void:
	match str(d.get("t", "")):
		"hi":
			_orphan = false
			if mode == "client":
				if _peers.has(0) and _peers[0].path == "direct":
					return          # only the room socket was re-made
				my_id = int(d.id)
				_add_peer(0, true)
				status = "Finding a direct line..."
			else:
				status = ""
			changed.emit()
		"join":
			if mode == "host":
				_drop(int(d.id), false)
				_add_peer(int(d.id), false)
		"leave":
			var id := int(d.id)
			if _peers.has(id) and not (_peers[id].path == "direct" and Link.now() - _peers[id].heard < STALE):
				_drop(id)
		"sdp", "ice":
			var from := int(d.get("from", -1))
			if _peers.has(from) and _peers[from].rtc:
				_peers[from].rtc.signal_in(d)

func _add_peer(id: int, offer: bool) -> void:
	var p := {"rtc": null, "relay": RelayLink.new(_ws, id), "path": "wait", "heard": Link.now(), "born": Link.now(), "echo": 0, "hello": false, "sent": 0}
	if not force_relay and ClassDB.class_exists("WebRTCLibPeerConnection"):
		var r := RtcLink.new(offer)
		r.out.connect(func(s: Dictionary) -> void: _sig(id, s))
		p.rtc = r
	for l: Link in [p.rtc, p.relay]:
		if l:
			l.lag_ms = lag_ms; l.jitter_ms = jitter_ms; l.loss = loss
	_peers[id] = p

func _close_peer(p: Dictionary) -> void:
	if p.rtc:
		p.rtc.close()

func _drop(id: int, tell := true) -> void:
	if not _peers.has(id):
		return
	_close_peer(_peers[id])
	_peers.erase(id)
	if mode == "client":
		leave("Lost the connection to the host.")
		return
	if players.has(id):
		if tell:
			note.emit("%s went to the juice bar." % players[id].name)
		_gone[players[id].token] = {"slot": seats.find(id), "gen": gen}
		players.erase(id)
	queue.erase(id)
	var s := seats.find(id)
	if s >= 0:
		seats[s] = -1
		if roll:
			roll.set_bot(s, true)
	_share()

var _gone := {}                   # token -> seat to give back on reconnect

# ------------------------------------------------------------------ peer traffic

func _link(p: Dictionary) -> Link:
	return p.rtc if p.path == "direct" else (p.relay if p.path == "relay" else null)

func _send_json(id: int, d: Dictionary) -> void:
	if _peers.has(id):
		var l := _link(_peers[id])
		if l:
			l.send(Wire.json(d), true)

func _poll_peers() -> void:
	var t := Link.now()
	for id in _peers.keys():
		if not _peers.has(id):
			continue
		var p: Dictionary = _peers[id]
		p.relay.ws = _ws if _ws else p.relay.ws
		if p.rtc:
			p.rtc.poll()
		for l: Link in [p.rtc, p.relay]:
			if l == null:
				continue
			for b in l.take():
				p.heard = t
				if mode == "host":
					p.path = l.kind          # answer on whatever path the client uses
				_packet(id, p, b)
				if not _peers.has(id):
					break
			if not _peers.has(id):
				break
		if not _peers.has(id):
			continue
		if mode == "client":
			if p.path == "wait":
				if p.rtc and p.rtc.up:
					_use(p, "direct")
				elif p.rtc == null or t - p.born > DIRECT_WAIT:
					_use(p, "relay")
			elif p.path == "direct" and _orphan and (not p.rtc.up or t - p.heard > 700.0):
				leave("The host left.")
				return
			elif p.path == "direct" and (not p.rtc.up or t - p.heard > STALE):
				_use(p, "relay")
				note.emit("Direct line dropped, using the relay.")
			if p.path == "relay" and t - p.heard > 12000.0:
				leave("Lost the connection to the host.")
				return
		elif t - p.heard > 20000.0:
			_drop(id)

func _use(p: Dictionary, path: String) -> void:
	p.path = path
	p.heard = Link.now()
	status = ""
	_link(p).send(Wire.json({"t": "hello", "v": VERSION, "name": me.name, "char": me.char, "token": _token, "gen": gen if roll else -1}), true)
	changed.emit()

func _packet(id: int, p: Dictionary, b: PackedByteArray) -> void:
	if b.is_empty():
		return
	match b[0]:
		Wire.INPUT:
			if mode == "host" and roll and players.has(id):
				var r := roll.host_input(seats.find(id), Wire.open(b))
				p.echo = r.time
				players[id].ping = r.rtt
				players[id].kind = p.path
		Wire.SNAP:
			if mode == "client" and roll:
				roll.client_snap(Wire.open(b))
		Wire.JSON_MSG:
			var d: Variant = JSON.parse_string(b.slice(1).get_string_from_utf8())
			if d is Dictionary:
				_msg(id, d)

func _msg(id: int, d: Dictionary) -> void:
	var t := str(d.get("t", ""))
	if mode == "host":
		match t:
			"hello":
				if int(d.get("v", 0)) != VERSION:
					_send_json(id, {"t": "bye", "why": "Different game versions. Everyone needs the same zip."})
					return
				_hello(id, d)
			"seat":
				if players.has(id):
					take_seat(int(d.get("slot", -1)), id)
			"me":
				if players.has(id):
					players[id].name = _clean(d.get("name", ""))
					players[id].char = clampi(int(d.get("char", 0)), 0, 63)
					_share()
			"ping":
				_send_json(id, {"t": "pong", "ms": d.get("ms", 0)})
				if players.has(id):
					players[id].ping = int(d.get("rtt", 0))
					players[id].kind = _peers[id].path
	else:
		match t:
			"room":
				players = {}
				for k in d.players:
					players[int(k)] = d.players[k]
				seats = d.seats.map(func(x: float) -> int: return int(x))
				queue = d.queue.map(func(x: float) -> int: return int(x))
				cfg = {"duel": bool(d.cfg.duel), "games": int(d.cfg.games), "sets": int(d.cfg.sets)}
				if roll:
					roll.seat = seats.find(my_id)
				changed.emit()
			"start":
				gen = int(d.gen)
				_make_roll()
			"end":
				roll = null
				ended.emit()
			"pong":
				lobby_ping = Link.now() - float(d.ms)
			"bye":
				leave(str(d.why))

var lobby_ping := 0.0

static func _clean(s: Variant) -> String:
	var r := str(s).strip_edges().left(14)
	return r if r != "" else "Mystery Fruit"

func _hello(id: int, d: Dictionary) -> void:
	var tok := str(d.get("token", ""))
	var fresh := not players.has(id)
	if fresh:
		for old in players.keys():     # same person on a new socket
			if old != 0 and players[old].token == tok:
				_drop(old, false)
	players[id] = {"name": _clean(d.get("name", "")), "char": clampi(int(d.get("char", 0)), 0, 63), "ping": 0, "kind": _peers[id].path, "token": tok}
	if fresh:
		var slot := -1
		if _gone.has(tok) and _gone[tok].slot >= 0 and seats[_gone[tok].slot] == -1:
			slot = _gone[tok].slot
		elif roll == null:
			for s in [2, 3, 1, 0]:
				if seats[s] == -1 and not (cfg.duel and s & 1):
					slot = s
					break
		_gone.erase(tok)
		if slot >= 0:
			seats[slot] = id
			if roll:
				roll.set_bot(slot, false)
		else:
			queue.append(id)
		note.emit("%s rolled in." % players[id].name)
	_share()
	if roll and int(d.get("gen", -1)) != gen:
		_send_json(id, {"t": "start", "gen": gen})

## Host: send the roster to everyone.
func _share() -> void:
	if mode == "host":
		var pub := {}
		for id in players:
			pub[id] = {"name": players[id].name, "char": players[id].char, "ping": players[id].ping, "kind": players[id].kind}
		for id in _peers:
			_send_json(id, {"t": "room", "players": pub, "seats": seats, "queue": queue, "cfg": cfg})
	changed.emit()

func set_me(name_: String, ch: int) -> void:
	me.name = _clean(name_)
	me.char = ch
	if mode in ["solo", "host"]:
		players[0].name = me.name
		players[0].char = ch
		_share()
	elif mode == "client":
		_send_json(0, {"t": "me", "name": me.name, "char": ch})

func set_cfg(k: String, v: Variant) -> void:
	cfg[k] = v
	if cfg.duel:
		for s in [1, 3]:
			if seats[s] >= 0:
				var id: int = seats[s]
				seats[s] = -1
				var alt := 2 if seats[2] == -1 else 0
				if seats[alt] == -1:
					seats[alt] = id
				else:
					queue.append(id)
	_share()

## Ask for a seat (slot 0-3) or the bench (-1).
func take_seat(slot: int, id := my_id) -> void:
	if mode == "client":
		_send_json(0, {"t": "seat", "slot": slot})
		return
	if roll or slot > 3 or (cfg.duel and slot & 1 and slot >= 0) or (slot >= 0 and seats[slot] != -1):
		return
	var old := seats.find(id)
	if old >= 0:
		seats[old] = -1
	queue.erase(id)
	if slot >= 0:
		seats[slot] = id
	else:
		queue.append(id)
	_share()

# ------------------------------------------------------------------ matches

func start_match() -> void:
	if mode not in ["solo", "host"]:
		return
	gen += 1
	for id in _peers:
		_send_json(id, {"t": "start", "gen": gen})
	_make_roll()

func _make_roll() -> void:
	var m := MatchSim.new(cfg.duel, cfg.games, cfg.sets)
	m.traj = gen * 97
	roll = Roll.new(m, mode != "client", seats.find(my_id), seats.map(func(x: int) -> bool: return x == -1))
	roll.gen = gen
	_over_t = 0
	started.emit()

func end_match() -> void:
	if mode == "client" or roll == null:
		return
	if roll.sim.ph == MatchSim.Ph.OVER and winners_stay:
		var r := rotate(seats, queue, roll.sim.winner, cfg.duel)
		seats = r[0]
		queue = r[1]
	roll = null
	for id in _peers:
		_send_json(id, {"t": "end"})
	_share()
	ended.emit()

## Winners stay on: waiting players replace the losing side; losers go to the back of the queue.
static func rotate(seats_: Array, queue_: Array, win_team: int, duel: bool) -> Array:
	var s := seats_.duplicate()
	var q := queue_.duplicate()
	if q.is_empty() or win_team < 0:
		return [s, q]
	var lose := (1 - win_team) * 2
	var slots := [lose] if duel else [lose, lose + 1]
	slots.sort_custom(func(a: int, b: int) -> bool: return s[a] == -1 and s[b] != -1)   # bots make way first
	var out := []
	for slot in slots:
		if q.is_empty():
			break
		if s[slot] != -1:
			out.append(s[slot])
		s[slot] = q.pop_front()
	q.append_array(out)
	return [s, q]

func _process(delta: float) -> void:
	if mode == "off":
		return
	if mode != "solo":
		_poll_ws()
		_poll_peers()
	if mode == "off":
		return
	_frame += 1
	if roll == null:
		if mode == "client" and Link.now() - _t0 > 1000.0:
			_t0 = Link.now()
			_send_json(0, {"t": "ping", "ms": Link.now(), "rtt": int(lobby_ping)})
		if mode == "host" and Link.now() - _t0 > 2000.0:
			_t0 = Link.now()
			_share()
		return
	var n := roll.advance(delta, local_input)
	if n == 0:
		return
	_tick += n
	if mode == "host":
		for id in _peers:
			var p: Dictionary = _peers[id]
			if not players.has(id):
				continue
			var gap := (3 if p.path == "relay" else 2) if seats.has(id) else 5
			if _tick - p.sent >= gap:
				p.sent = _tick
				var l := _link(p)
				if l:
					l.send(roll.host_snap(seats.find(id), p.echo))
	elif mode == "client" and _peers.has(0):
		var p: Dictionary = _peers[0]
		var gap := (2 if p.path == "relay" else 1) if roll.seat >= 0 else 30
		if _tick - p.sent >= gap:
			p.sent = _tick
			var l := _link(p)
			if l:
				l.send(roll.client_packet())
	if roll.sim.ph == MatchSim.Ph.OVER and mode != "client":
		_over_t += n
		if _over_t > T.MATCH_T:
			end_match()

var _tick := 0

func conn_kind() -> String:
	if mode == "client" and _peers.has(0):
		return _peers[0].path
	return mode
