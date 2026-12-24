extends RefCounted
## Room bookkeeping without a server: peers hang on fake lines that only remember what was sent.
var h

class Line extends RelayLink:
	var out := []
	func _init(k: String) -> void:
		super(WebSocketPeer.new(), 0)
		kind = k
		up = true
	func send(b: PackedByteArray, _reliable := false) -> void:
		if b[0] == Wire.JSON_MSG:
			out.append(JSON.parse_string(b.slice(1).get_string_from_utf8()))
	func said(t: String) -> bool:
		return out.any(func(d: Dictionary) -> bool: return d.t == t)

func _net(mode: String) -> Node:
	var n: Node = load("res://src/net/net.gd").new()
	n.force_relay = true
	n.mode = mode
	n._ws = WebSocketPeer.new()
	n._entered = true
	n.players = {0: {"name": "Host", "char": 0, "ping": 0, "kind": "host"}} if mode == "host" else {}
	return n

func _peer(n: Node, id: int, path := "relay") -> Dictionary:
	n._add_peer(id, false)
	var p: Dictionary = n._peers[id]
	p.rtc = Line.new("direct")
	p.relay = Line.new("relay")
	p.path = path
	return p

func _hi(n: Node, id: int, tok: String, gen := -1) -> void:
	n._msg(id, {"t": "hello", "v": n.VERSION, "name": tok, "char": 1, "token": tok, "gen": gen})

func test_direct_line_outlives_the_room_socket() -> void:
	var c := _net("client")
	_peer(c, 0, "direct")
	for code in [1006, 4004, 4001]:
		c._ws_open = true
		c._ws_closed(code)
		h.ok(c.mode == "client" and c._retry > 0.0, "close %d does not end a match that runs on a direct line" % code)
	c._signal({"t": "hi", "id": 5})
	h.ok(c.status == "" and c._peers[0].path == "direct" and not c._orphan, "getting the socket back changes nothing")
	c.leave()
	c.free()
	var n := _net("host")
	var p := _peer(n, 1, "direct")
	_hi(n, 1, "ann")
	n._signal({"t": "leave", "id": 1})
	n._signal({"t": "join", "id": 1})
	h.ok(n._peers[1] == p and n.seats.has(1), "same player, same line, same seat")
	n._signal({"t": "leave", "id": 1})
	p.rtc.up = false
	n._poll_peers()
	h.ok(not n.seats.has(1), "and a bot takes over at once when they really left")
	n.free()

func test_relay_player_gets_a_second_chance() -> void:
	var c := _net("client")
	_peer(c, 0)
	c._ws_open = true
	c._ws_closed(1006)
	h.ok(c.mode == "client" and c._retry > 0.0, "a short break is not the end")
	c._lost -= c.COME_BACK
	c._ws_closed(4004)
	h.ok(c.mode == "off", "a long one is")
	c.free()

func test_back_to_direct_after_a_freeze() -> void:
	var c := _net("client")
	var p := _peer(c, 0, "direct")
	for k in 4:
		p.heard = Link.now() - 3000.0
		c._poll_peers()
		h.ok(p.path == "relay", "silence moves us to the relay")
		p.probe = 0.0
		c._poll_peers()
		p.rtc._got(Wire.json({"t": "pong", "ms": 0}), true)
		c._poll_peers()
		h.ok(p.path == ("direct" if k < 2 else "relay"), "an answer on the direct line moves us back, but not forever (%d)" % k)
	h.ok(p.rtc.said("ping"), "we asked")
	c.leave()
	c.free()

func test_coming_back() -> void:
	var n := _net("host")
	for id in [1, 2]:
		_peer(n, id)
		_hi(n, id, "t%d" % id)
	h.ok(n.seats == [0, -1, 1, 2], "two guests sit down: %s" % [n.seats])
	n._drop(2)
	n.set_cfg("duel", true)
	_peer(n, 3)
	_hi(n, 3, "t2")
	h.ok(n.seats == [0, -1, 1, -1] and n.queue == [3], "singles has no third seat to give back: %s %s" % [n.seats, n.queue])
	n.set_cfg("duel", false)
	n.start_match()
	n._drop(1)
	h.ok(n.roll._bots[2], "a bot fills in")
	_peer(n, 4)
	_hi(n, 4, "t1", n.gen)
	h.ok(n.seats[2] == 4 and not n.roll._bots[2] and not n._peers[4].relay.said("start"), "the seat is waiting, the match goes on")
	n._drop(4)
	n.end_match()
	_peer(n, 5)
	_hi(n, 5, "t1", n.gen)
	h.ok(n._peers[5].relay.said("end"), "someone who missed the end is told")
	_hi(n, 5, "somebody else")
	h.ok(n.players[5].name == "somebody else" and n.players.size() == 3, "a number can pass to another person: %s" % [n.players])
	n.free()
