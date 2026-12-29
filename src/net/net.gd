extends Node
## Autoload "Net": rooms, roster, seats, and the running match (solo, host or client).

signal changed                    # roster / seats / status
signal started                    # a match began (roll is new)
signal ended                      # back to the lobby
signal closed(reason: String)
signal note(text: String)

const VERSION := 46
const LETTERS := "ABCDEFGHJKLMNPQRSTUVWXYZ"
const DIRECT_WAIT := 7000.0       # ms before giving up on P2P
const STALE := 2500.0
const CUT := 2000.0              # ms of silence from a player on court, after which the point is replayed
const GIVE_UP := 15000.0         # ... after which a bot takes the seat and the match goes on
const MOVE := 10000.0            # ms of silence from the host, after which a guest takes over
const GHOST := 100               # ids from here on: people a new host still waits for
const COME_BACK := 12000.0       # ms spent trying to get back into a room we were already in

var mode := "off"                 # off | solo | host | client
var code := ""
var my_id := 0
var me := {"name": "Player", "char": 0}
var players := {}                 # id -> {name, char, ping, kind}
var seats := [0, -1, -1, -1]      # slot -> player id, -1 = bot
var queue: Array = []             # spectating ids
var hands: Array = []             # spectators who asked for a seat, first come first
var swaps := {}                   # slot -> spectator who takes it before the next serve
var cfg := {"duel": false, "narrow": false, "games": 3, "sets": 1}
var roll: Roll
var gen := 0
var status := ""
var away: Array = []              # names of those on court whose connection is gone: the match waits for them

var moving := false               # guest: the host is gone, we are on the way to the next room

# test hooks
var force_relay := false
var lag_ms := 0.0
var jitter_ms := 0.0
var loss := 0.0
var local_input: Callable = func() -> int: return Inp.none()

var _ws: WebSocketPeer
var _ws_open := false
var _ws_ping := 0.0
var _ws_born := 0.0
var _slow := false               # it takes long, and that is written down
var _log_at := 0.0
var _retry := 0.0
var _orphan := false             # the room said the host is gone, while the direct line may still be alive
var _entered := false            # the room has let us in at least once
var _lost := 0.0                 # when the room socket last went away
var _token := ""
var _next := ""                  # the room everybody goes to when the host is gone
var _move_at := 0.0
var _claim := false              # we knock as the new host
var _rank := 0                   # whose turn it is to become the host
var _began := 0.0                # tick of the host's last word
var _ghosts_until := 0.0
var _pong_at := INF              # the server's first answer since the host went silent, INF = none yet
var _probe: WebSocketPeer        # host whom nobody talks to: have they moved on without us?
var _probe_at := 0.0
var _heard_any := -1.0           # host: the last word from any guest, -1 = we have none
var _peers := {}                  # id -> {rtc, relay, path, heard, born, echo, sent, left, drops, probe}
var _frame := 0
var _t0 := 0.0
var _over_t := 0
var _waited := -1e9              # host: when the match was last on hold
var _was_cut := false
var _awake := 0.0                # host: when the last frame of the match was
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

func solo(duel := false, narrow := false) -> void:
	leave()
	mode = "solo"
	cfg.duel = duel
	cfg.narrow = narrow
	players = {0: _me_entry()}
	_reset_seats()
	changed.emit()

func host() -> void:
	leave()
	mode = "host"
	NetLog.begin("Opening a room")
	cfg.duel = false
	cfg.narrow = false
	code = _new_code()
	_next = _new_code()
	players = {0: _me_entry()}
	_reset_seats()
	_connect()

func _new_code() -> String:
	var c := ""
	for i in 4:
		c += LETTERS[randi() % LETTERS.length()]
	return c

func join(room: String) -> void:
	leave()
	mode = "client"
	code = room.strip_edges().to_upper()
	NetLog.begin("Joining room " + code)
	_connect()

func leave(reason := "") -> void:
	if mode == "client" and _peers.has(0) and _ws_open:
		_peers[0].relay.send(Wire.json({"t": "quit"}), true)      # so that nobody waits for us
	for id in _peers:
		_close_peer(_peers[id])
	_peers.clear()
	if _ws:
		_ws.close()
		var t := Link.now()          # see the goodbye through, or the room takes this for a broken network and waits for us
		while _ws_open and _ws.get_ready_state() != WebSocketPeer.STATE_CLOSED and Link.now() - t < 400.0:
			OS.delay_msec(4)
			_ws.poll()
		_ws = null
	_ws_open = false
	_retry = 0.0
	_orphan = false
	_entered = false
	var was := mode
	if was in ["host", "client"]:
		NetLog.add("left the room" + (": " + reason if reason != "" else ""))
	mode = "off"
	my_id = 0
	roll = null
	players = {}
	queue = []
	hands = []
	swaps = {}
	away = []
	_gone = {}
	moving = false
	_claim = false
	_next = ""
	_probe = null
	_heard_any = -1.0
	status = ""
	if was != "off" and reason != "":
		closed.emit(reason)

func _me_entry() -> Dictionary:
	return {"name": me.name, "char": me.char, "ping": 0, "kind": "host", "token": _tag(_token)}

## What others may know of somebody's token: enough to recognise them, not to pass for them.
static func _tag(token: String) -> String:
	return token.sha256_text().left(16)

func _reset_seats() -> void:
	seats = [0, -1, -1, -1]
	queue = []
	hands = []
	swaps = {}

func _connect() -> void:
	if not can_online():
		leave.call_deferred("This build has no online key (secret.cfg).")
		return
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 1 << 18
	_ws.outbound_buffer_size = 1 << 18
	var hd := PackedStringArray(["x-yb-key: " + _key])
	if mode == "host" or _claim:
		hd.append("x-yb-host: " + _token)
	_ws.handshake_headers = hd
	_ws_open = false
	_t0 = Link.now()
	_ws_born = _t0
	_slow = false
	NetLog.add("room line: calling the server" + (" again" if _entered else ""))
	if not _entered:                 # getting the socket back is not the player's business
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
			NetLog.add("room line: open after %d ms" % (Link.now() - _ws_born))
		if Link.now() > _ws_ping or cut_off() and _ws_ping > Link.now() + 1000.0:
			_ws_ping = Link.now() + (1000.0 if cut_off() else 25000.0)
			_ws.send_text("ping")
	elif not _slow and Link.now() - _ws_born > 5000.0:
		_slow = true
		NetLog.add("room line: no answer for 5 s")
	while _ws and _ws.get_available_packet_count() > 0:
		var b := _ws.get_packet()
		if _ws.was_string_packet():
			var s := b.get_string_from_utf8()
			if s == "pong":
				if _pong_at == INF:
					_pong_at = Link.now()
			else:
				var d: Variant = JSON.parse_string(s)
				if d is Dictionary:
					_signal(d)
		elif b.size() > 1:
			if mode == "host" and not _peers.has(b[0]):      # someone we gave up on, still in the room
				_add_peer(b[0], false)
			if _peers.has(b[0]):
				_peers[b[0]].relay._got(b.slice(1), true)
	if _ws and st == WebSocketPeer.STATE_CLOSED:
		_ws_closed(_ws.get_close_code())

func _ws_closed(c: int) -> void:
	NetLog.add("room line: %s after %d ms, code %d %s" % ["closed" if _ws_open else ("turned away" if c >= 4000 else "NEVER OPENED, gave up"), Link.now() - _ws_born, c, _ws.get_close_reason() if _ws else ""])
	if _ws_open:
		_lost = Link.now()
	_ws = null
	_ws_open = false
	if moving:
		if Link.now() - _move_at > 40000.0:
			leave("The host left, and nobody could take over.")
			return
		_claim = c == 4004 and not _claim and Link.now() - _move_at >= _rank * 4000.0      # nobody there yet, and it is our turn. Taken: then as a guest
		_retry = Link.now() + (1.0 if c == 4009 or _claim else 700.0)
	elif c == 4009:                  # code collision: pick another
		host()
	elif c == 4008:
		leave("That room is full.")
	elif _any_direct():            # the match survives on P2P; quietly get the room back
		_orphan = _orphan or c in [4001, 4004]
		_retry = Link.now() + 3000.0
	elif c == 4001:
		_host_gone("The host left.")
	elif _entered and (mode == "host" or Link.now() - _lost < COME_BACK):      # a short break in the network, ours or the host's
		_retry = Link.now() + 2000.0
	elif c == 4004 and _entered:
		_host_gone("The host left.")
	elif _entered:
		leave("Connection to the room was lost.")
	elif c == 4004:
		leave("No room with code %s. Check the letters, or ask the host to open it." % code)
	else:
		leave("Could not enter the room. Check your internet, or ask for the latest zip.")

func _any_direct() -> bool:
	return _peers.keys().any(_is_direct)

func _is_direct(id: int) -> bool:
	return _peers.has(id) and _peers[id].path == "direct" and Link.now() - _peers[id].heard < STALE

func _sig(to: int, d: Dictionary) -> void:
	if _ws and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		d["to"] = to
		_ws.send_text(JSON.stringify(d))

func _signal(d: Dictionary) -> void:
	match str(d.get("t", "")):
		"hi":
			_orphan = false
			_entered = true
			if _claim:
				_take_over()
				return
			NetLog.add("the room let us in as %s" % ("host" if mode == "host" else "guest %d" % int(d.id)))
			if mode == "client":
				if _any_direct():
					return          # only the room socket was re-made
				my_id = int(d.id)
				_add_peer(0, true)
				if moving:
					roll.restart()
				status = "Finding a direct line..."
			else:
				status = ""
			changed.emit()
		"join":
			if mode == "host":
				var id := int(d.id)
				NetLog.add("guest %d came to the door" % id)
				if _is_direct(id):       # a player on a live direct line re-made their room socket
					_peers[id].left = false
				else:
					_drop(id, false)
					_add_peer(id, false)
		"leave":
			var id := int(d.id)
			NetLog.add("guest %d: their room line closed" % id)
			if _is_direct(id):           # only their room socket, or are they gone? the direct line will tell
				_peers[id].left = true
			else:
				_drop(id)
		"sdp", "ice":
			var from := int(d.get("from", -1))
			if _peers.has(from) and _peers[from].rtc:
				_peers[from].rtc.signal_in(d)

func _add_peer(id: int, offer: bool) -> void:
	if _peers.has(id):
		_close_peer(_peers[id])
	var p := {"rtc": null, "relay": RelayLink.new(_ws, id), "path": "wait", "heard": Link.now(), "got": Link.now(), "born": Link.now(), "echo": 0, "echo_at": 0.0, "ask": 0, "line": {}, "left": false, "drops": 0, "probe": 0.0}
	if not force_relay and ClassDB.class_exists("WebRTCLibPeerConnection"):
		var r := RtcLink.new(offer)
		r.out.connect(func(s: Dictionary) -> void: _sig(id, s))
		p.rtc = r
	for l: Link in [p.rtc, p.relay]:
		if l:
			l.lag_ms = lag_ms; l.jitter_ms = jitter_ms; l.loss = loss
	if p.rtc == null:
		NetLog.add("no direct lines: " + ("switched off" if force_relay else "THE LIBRARY IS MISSING"))
	_peers[id] = p

func _close_peer(p: Dictionary) -> void:
	if p.rtc:
		p.rtc.close()

func _drop(id: int, tell := true, quit := false) -> void:
	if not _peers.has(id):
		return
	NetLog.add("lost %s, silent for %d ms. %s" % ["the host" if id == 0 else "guest %d" % id, Link.now() - _peers[id].heard, _road(_peers[id])])
	var got: float = _peers[id].got
	_close_peer(_peers[id])
	_peers.erase(id)
	if mode == "client":
		leave("Lost the connection to the host.")
		return
	_out(id, tell, quit, got)

## Host: a player is no longer reachable, or never came along to the new room.
func _out(id: int, tell: bool, quit: bool, got: float) -> void:
	if players.has(id):
		var wait := roll != null and seats.has(id) and not quit and Link.now() - got < GIVE_UP
		if tell and not wait:
			note.emit("%s went to the juice bar." % players[id].name)
		_gone[players[id].token] = {"slot": seats.find(id), "gen": gen, "name": players[id].name, "got": got, "wait": wait}
		players.erase(id)
	if players.size() == 1 and quit:
		_heard_any = -1.0          # they went home, not to another room
	queue.erase(id)
	_lower(id)
	var s := seats.find(id)
	if s >= 0:
		seats[s] = -1
		if roll:
			roll.set_bot(s, true)
	_share()

var _gone := {}                   # token -> seat to give back on reconnect

## Host: whoever is on court and has gone silent stops the match, until they are back or a bot takes over for good.
func _watch() -> void:
	var t := Link.now()
	var names := []
	var since := t
	if t - _awake > CUT and _awake != 0.0:      # this computer stood still, so nobody could play on
		roll.hold(roll.sim.tick)
	if roll.sim.pt < 0:
		_waited = t
	_awake = t
	for id: int in _peers:
		if seats.has(id) and players.has(id) and t - _peers[id].got > CUT:
			names.append(players[id].name)
			since = minf(since, _peers[id].got)
	for g: Dictionary in _gone.values():
		if g.wait and t - g.got >= GIVE_UP:
			g.wait = false
			note.emit("%s went to the juice bar." % g.name)
		if g.wait and g.gen == gen and g.slot >= 0 and seats[g.slot] == -1 and t - g.got > CUT:
			names.append(g.name)
			since = minf(since, g.got)
	if t < _ghosts_until:
		for id: int in seats:
			if id >= GHOST:
				names.append(players[id].name)
	else:
		for id: int in seats.duplicate():
			if id >= GHOST:
				_out(id, true, false, t - GIVE_UP)
	if names:
		if not roll.hold(roll.sim.tick - (t - since) * T.HZ / 1000.0):
			return                    # a point that was fair is still being shown
		_over_t = 0
	else:
		roll.release()
	if names != away:
		away = names
		NetLog.add("the match waits for %d" % names.size() if names else "the match goes on")
		_share()

## Guest: nothing from the host for so long that what we see is only guesswork.
func cut_off() -> bool:
	return mode == "client" and roll != null and (moving or _peers.has(0) and Link.now() - _peers[0].got > CUT)

# ------------------------------------------------------------------ a new host

## Guest: without its host a match moves on to the room everybody knows about. The first in the row opens it, the server lets nobody
## else have it. If the first does not come, the next one tries.
func _host_gone(why: String) -> void:
	if roll == null or _next == "":
		leave(why)
		return
	var row := seats.filter(func(id: int) -> bool: return id > 0 and id < GHOST) + queue.filter(func(id: int) -> bool: return id > 0)
	_rank = maxi(0, row.find(my_id))
	_began = roll.sim.tick - minf(Link.now() - _peers[0].got if _peers.has(0) else CUT, CUT) * T.HZ / 1000.0
	NetLog.add("the host is gone (%s). Moving on to room %s, number %d in the row" % [why, _next, _rank + 1])
	for id in _peers:
		_close_peer(_peers[id])
	_peers.clear()
	if _ws:
		_ws.close()
	moving = true
	_move_at = Link.now()
	_claim = _rank == 0
	_orphan = false
	_ws_open = false
	_retry = 0.0
	code = _next
	_connect()

func _take_over() -> void:
	NetLog.add("we are the host now")
	var was := players
	var sat := seats.duplicate()
	var old := my_id
	moving = false
	_claim = false
	mode = "host"
	my_id = 0
	players = {0: _me_entry()}
	seats = [-1, -1, -1, -1]
	queue = [] if sat.has(old) else [0]
	hands = []
	swaps = {}
	_gone = {}
	_heard_any = -1.0
	for s in 4:
		var id: int = sat[s]
		if id == old:
			seats[s] = 0
		elif id == 0:                    # the old host: a bot plays until they are back
			_gone[was[0].token] = {"slot": s, "gen": gen, "name": was[0].name, "got": 0.0, "wait": false}
		elif was.has(id):
			players[GHOST + id % GHOST] = was[id]
			seats[s] = GHOST + id % GHOST
	_ghosts_until = Link.now() + 20000.0
	_next = _new_code()
	_relay_line = {}
	_awake = 0.0
	_waited = Link.now()
	roll.me = 0
	roll.take_over(seats.find(0), seats.map(func(x: int) -> bool: return x == -1), _began)
	note.emit("The host left. You run the match now, room " + code)
	_share()

## Host: no guest has said a word for so long that they may have moved on without us, while we were frozen or offline. Then go after them.
func _look_for_them() -> void:
	var t := Link.now()
	if _probe:
		_probe.poll()
		if _probe.get_ready_state() == WebSocketPeer.STATE_CLOSED:      # nobody there, or we are still offline
			_probe = null
			_probe_at = t + 3000.0
		elif _probe.get_available_packet_count() > 0:
			_follow()
		return
	if _heard_any < 0.0 or t - _heard_any < MOVE or t - _heard_any > 300000.0 or t < _probe_at:
		return
	_probe = WebSocketPeer.new()
	_probe.inbound_buffer_size = 1 << 18
	_probe.outbound_buffer_size = 1 << 18
	_probe.handshake_headers = PackedStringArray(["x-yb-key: " + _key])
	if _probe.connect_to_url(_url + "/room/" + _next) != OK:
		_probe = null
		_probe_at = t + 3000.0

func _follow() -> void:
	NetLog.add("the others play on in room %s, going there as a guest" % _next)
	for id in _peers:
		_close_peer(_peers[id])
	_peers.clear()
	if _ws:
		_ws.close()
	_ws = _probe                     # it is our line to the new room now, its greeting is still to be read
	_probe = null
	_ws_born = Link.now()
	_ws_open = true
	_ws.set_no_delay(true)
	_retry = 0.0
	mode = "client"
	code = _next
	moving = true
	_rank = 9
	_move_at = Link.now()
	_gone = {}
	away = []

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
				p.got = t
				_heard_any = t
				if mode == "host":
					if p.path != l.kind:
						NetLog.add("guest %d talks to us by %s. %s" % [id, l.kind, _road(p)])
					p.path = l.kind          # answer on whatever path the client uses
				elif p.path == "relay" and l == p.rtc and p.drops < 3:      # the direct line works after all
					p.path = "direct"
					changed.emit()
				_packet(id, p, b)
				if not _peers.has(id):
					break
			if not _peers.has(id):
				break
		if not _peers.has(id):
			continue
		if mode == "client":
			if t - p.got < CUT:
				_pong_at = INF
			elif roll and not moving and t - p.got > MOVE and t - _pong_at > 3000.0:      # we do reach the server, only the host does not
				_host_gone("Lost the connection to the host.")
				return
			if p.path == "wait":
				if p.rtc and p.rtc.up:
					_use(p, "direct")
				elif p.rtc == null or t - p.born > (2000.0 if roll else DIRECT_WAIT):      # nobody waits long during a match, the direct line may still follow
					_use(p, "relay")
			elif p.path == "direct" and _orphan and (not p.rtc.up or t - p.heard > 700.0):
				_host_gone("The host left.")
				return
			elif p.path == "direct" and (not p.rtc.up or t - p.heard > STALE):
				p.drops += 1
				_use(p, "relay")
				note.emit("Direct line dropped, using the relay.")
			if p.path == "relay" and p.rtc and p.rtc.up and p.drops < 3 and t > p.probe:      # it may only have been a freeze: keep knocking
				p.probe = t + 2000.0
				p.rtc.send(Wire.json({"t": "ping", "ms": t, "rtt": int(roll.rtt if roll else lobby_ping)}), true)
			if p.path == "relay" and t - p.heard > COME_BACK:
				leave("Lost the connection to the host.")
				return
		elif t - p.heard > GIVE_UP or (p.left and (not p.rtc.up or t - p.heard > STALE)):
			_drop(id)

## How a peer is reached, for the connection log.
func _road(p: Dictionary) -> String:
	return "By %s. Direct line: %s" % [p.path, p.rtc.summary() if p.rtc else "none"]

func _use(p: Dictionary, path: String) -> void:
	NetLog.add("using %s after %d ms. %s" % [path, Link.now() - p.born, _road(p)])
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
				if r.time > p.echo:      # they can overtake each other
					p.echo = r.time
					p.echo_at = Link.now()
				p.ask = r.ask
				players[id].ping = r.rtt
				players[id].kind = p.path
		Wire.SNAP:
			if mode == "client" and roll:
				roll.client_snap(Wire.open(b))
		Wire.NEWS:
			if mode == "client" and roll:
				roll.client_news(Wire.open(b))
		Wire.JSON_MSG:
			var d: Variant = JSON.parse_string(b.slice(1).get_string_from_utf8())
			if d is Dictionary:
				_msg(id, d)

func _msg(id: int, d: Dictionary) -> void:
	var t := str(d.get("t", ""))
	if mode == "host":
		match t:
			"hello":
				if not players.has(id):
					NetLog.add("guest %d says hello, version %d" % [id, int(d.get("v", 0))])
				if int(d.get("v", 0)) != VERSION:
					_send_json(id, {"t": "bye", "why": "Different game versions. Everyone needs the same zip."})
					return
				_hello(id, d)
			"cut":                       # they heard nothing for a while. We may not have noticed, if only our packets got lost
				if roll and seats.has(id) and Link.now() - _waited > 3000.0:
					roll.hold(roll.sim.tick - 150)
			"quit":
				_drop(id, true, true)
			"seat":
				if players.has(id):
					take_seat(int(d.get("slot", -1)), id)
			"hand":
				if players.has(id):
					raise_hand(bool(d.get("up", false)), id)
			"give":
				if players.has(id):
					give_seat(int(d.get("slot", -1)), int(d.get("to", -1)), id)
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
				if moving:
					moving = false
					note.emit("%s runs the match now, room %s" % [d.players["0"].name, code])
				_next = str(d.next)
				players = {}
				for k in d.players:
					players[int(k)] = d.players[k]
				seats = d.seats.map(func(x: float) -> int: return int(x))
				queue = d.queue.map(func(x: float) -> int: return int(x))
				hands = d.hands.map(func(x: float) -> int: return int(x))
				swaps = {}
				for k in d.swaps:
					swaps[int(k)] = int(d.swaps[k])
				cfg = {"duel": bool(d.cfg.duel), "narrow": bool(d.cfg.narrow), "games": int(d.cfg.games), "sets": int(d.cfg.sets)}
				away = d.away
				my_id = int(d.get("you", my_id))      # the host's word: a re-made socket may carry another number
				if roll:
					roll.me = my_id
					roll.sit(seats.find(my_id))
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
	var tok := _tag(str(d.get("token", "")))
	if players.has(id) and players[id].token != tok:       # this number was handed to someone else while its owner was offline
		_drop(id, false)
		_add_peer(id, false)
		_peers[id].path = "relay"
	var fresh := not players.has(id)
	if fresh:
		for old in players.keys():     # same person on a new socket
			if old != 0 and players[old].token == tok:
				if old >= GHOST:
					_out(old, false, false, Link.now())
				else:
					_drop(old, false)
	players[id] = {"name": _clean(d.get("name", "")), "char": clampi(int(d.get("char", 0)), 0, 63), "ping": 0, "kind": _peers[id].path, "token": tok}
	if fresh:
		var slot := -1
		if not _gone.has(tok):         # after a crash they are only known by name
			for g: String in _gone.keys():
				if _gone[g].name == _clean(d.get("name", "")):
					_gone[tok] = _gone[g]
					_gone.erase(g)
					break
		if _gone.has(tok) and _gone[tok].slot >= 0 and seats[_gone[tok].slot] == -1 and not (cfg.duel and _gone[tok].slot & 1):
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
	elif roll == null and int(d.get("gen", -1)) >= 0:      # the match ended while they were away
		_send_json(id, {"t": "end"})

## Host: send the roster to everyone.
func _share() -> void:
	if mode == "host":
		var pub := {}
		for id in players:
			pub[id] = {"name": players[id].name, "char": players[id].char, "ping": players[id].ping, "kind": players[id].kind, "token": players[id].get("token", "")}
		for id in _peers:
			_send_json(id, {"t": "room", "you": id, "players": pub, "seats": seats, "queue": queue, "hands": hands, "swaps": swaps, "cfg": cfg, "away": away, "next": _next})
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

## Host, between matches: put anyone in any seat (or -1, the bench). Whoever sat there takes the place they came from.
func move(id: int, slot: int) -> void:
	if mode != "host" or roll or not players.has(id) or slot > 3 or (cfg.duel and slot & 1 and slot >= 0):
		return
	if slot < 0:
		take_seat(-1, id)
		return
	var from := seats.find(id)
	var other: int = seats[slot]
	if from >= 0:
		seats[from] = other
	elif other >= 0:
		queue[queue.find(id)] = other
	else:
		queue.erase(id)
	seats[slot] = id
	_share()

# ------------------------------------------------------------------ changing players during a match

## A spectator asks for a seat, or takes the hand down again.
func raise_hand(up: bool, id := my_id) -> void:
	if mode == "client":
		_send_json(0, {"t": "hand", "up": up})
		return
	if roll == null or up == hands.has(id) or not queue.has(id):
		return
	if up:
		hands.append(id)
	else:
		_lower(id)
	_share()

func _lower(id: int) -> void:
	hands.erase(id)
	for s in swaps.keys():
		if swaps[s] == id:
			swaps.erase(s)

## Someone on court hands over their seat, the host also a bot's. `to` -1 takes it back. It happens before the next serve.
func give_seat(slot: int, to: int, by := my_id) -> void:
	if mode == "client":
		_send_json(0, {"t": "give", "slot": slot, "to": to})
		return
	if roll == null or slot < 0 or slot > 3 or not (seats[slot] == by or by == 0 and bot_slots().has(slot)):
		return
	swaps.erase(slot)
	if hands.has(to) and not swaps.values().has(to):
		swaps[slot] = to
	_share()

func bot_slots() -> Array:
	return range(4).filter(func(s: int) -> bool: return seats[s] == -1 and not (cfg.duel and s & 1))

## Who the hand key says yes to, and which seat they get: {to, slot}, empty if there is nobody. The host offers a bot's seat first.
func offer() -> Dictionary:
	var to := hands.filter(func(id: int) -> bool: return not swaps.values().has(id) and players.has(id))
	var slot := seats.find(my_id)
	if my_id == 0:
		for s: int in bot_slots():
			if not swaps.has(s):
				slot = s
				break
	return {} if to.is_empty() or slot < 0 or swaps.has(slot) else {"to": to[0], "slot": slot}

func hand_key() -> void:
	var mine := seats.find(my_id)
	if mine < 0:
		raise_hand(not hands.has(my_id))
	elif swaps.has(mine):
		give_seat(mine, -1)
	elif not offer().is_empty():
		give_seat(offer().slot, offer().to)

func _swap() -> void:
	if swaps.is_empty():
		return
	for s: int in swaps:
		var id: int = swaps[s]
		var out: int = seats[s]
		seats[s] = id
		queue.erase(id)
		hands.erase(id)
		if out >= 0:
			queue.append(out)
		roll.set_bot(s, false)
	swaps = {}
	roll.sit(seats.find(my_id))
	_relay_line = {}               # everybody starts from the whole state again
	for id in _peers:
		_peers[id].line = {}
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
	T.tune = T.defaults()          # what the shot lab changed stays in the lab: everybody plays by the same numbers
	var m := MatchSim.new(cfg.duel, cfg.games, cfg.sets, cfg.narrow)
	m.traj = gen * 97
	roll = Roll.new(m, mode != "client", seats.find(my_id), seats.map(func(x: int) -> bool: return x == -1))
	roll.gen = gen
	roll.me = my_id
	_relay_line = {}
	for id in _peers:
		_peers[id].line = {}
	_over_t = 0
	_awake = 0.0
	away = []
	started.emit()

func end_match() -> void:
	if mode == "client" or roll == null:
		return
	_swap()                        # agreed, but the match ended first
	hands = []
	roll = null
	for id in _peers:
		_send_json(id, {"t": "end"})
	_share()
	ended.emit()

func _process(delta: float) -> void:
	if mode == "off":
		return
	if mode != "solo":
		_poll_ws()
		_poll_peers()
		if Link.now() > _log_at:
			_log_at = Link.now() + 20000.0
			for id: int in _peers:
				var p: Dictionary = _peers[id]
				NetLog.add("%s: %s, ping %d ms, last heard %d ms ago%s" % ["host" if id == 0 else "guest %d" % id, p.path, int(players[id].ping) if mode == "host" and players.has(id) else int(roll.rtt if roll else lobby_ping), Link.now() - p.heard, "" if p.path == "direct" else ". " + _road(p)])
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
	if _was_cut and not cut_off():
		_send_json(0, {"t": "cut"})
	_was_cut = cut_off()
	if _was_cut:                       # stand still, and keep knocking
		if Link.now() - _t0 > 200.0:
			_t0 = Link.now()
			var l := _link(_peers[0]) if _peers.has(0) else null
			if l:
				l.send(roll.client_packet())
		return
	if mode == "host":
		_look_for_them()
		if mode != "host":
			return
		_watch()
	var n := roll.advance(delta, local_input)
	if n == 0 and mode != "host":      # what a guest wrote is passed on at once, also between two ticks
		return
	if mode == "host" and roll.sim.ph == MatchSim.Ph.RESET:      # the point is final and its replay is over
		_swap()
	if mode == "host":
		var far := []
		for id: int in _peers:
			var p: Dictionary = _peers[id]
			if not players.has(id):
				continue
			var who := [id, seats.find(id), int(p.echo + Link.now() - p.echo_at) if p.echo else 0, p.ask]      # the ping is the road, not our waiting
			if p.path == "relay":
				far.append(who)
			elif p.path == "direct":
				var b := roll.host_send(p.line, false, [who])
				if b:
					p.rtc.send(b)
		if far:
			var b := roll.host_send(_relay_line, true, far)
			if b:
				if far.size() > 1 and _peers.values().all(func(p: Dictionary) -> bool: return p.path == "relay"):
					_peers[far[0][0]].relay.send_all(b)      # one message, the room makes the copies. It would also reach those on a direct line
				else:
					for w: Array in far:
						_peers[w[0]].relay.send(b)
	elif mode == "client" and _peers.has(0):
		var p: Dictionary = _peers[0]
		if roll.client_due(p.path == "relay"):
			var l := _link(p)
			if l:
				l.send(roll.client_packet())
	if roll.sim.ph == MatchSim.Ph.OVER and mode != "client":
		_over_t += n
		if _over_t > T.MATCH_T:
			end_match()

var _relay_line := {}

func conn_kind() -> String:
	if mode == "client" and _peers.has(0):
		return _peers[0].path
	return mode
