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
	func summary() -> String:
		return "a fake"
	func said(t: String) -> bool:
		return out.any(func(d: Dictionary) -> bool: return d.t == t)

func _net(mode: String) -> Node:
	var n: Node = load("res://src/net/net.gd").new()
	n.force_relay = true
	n.mode = mode
	n._ws = WebSocketPeer.new()
	n._entered = true
	n.players = {0: {"name": "Host", "char": 0, "ping": 0, "kind": "host", "token": "h"}} if mode == "host" else {}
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

func test_seats_change_only_when_people_say_so() -> void:
	var n := _net("host")
	for id in [1, 2, 3, 4, 5]:
		_peer(n, id)
		_hi(n, id, "t%d" % id)
	h.ok(n.queue == [4, 5] and n.seats == [0, 3, 1, 2], "four play, two watch: %s %s" % [n.seats, n.queue])
	n.move(4, 2)
	h.ok(n.seats == [0, 3, 4, 2] and n.queue == [1, 5], "the host swaps bench and seat")
	n.move(4, 0)
	h.ok(n.seats == [4, 3, 0, 2], "and two seats")
	n.move(4, 2)
	n.start_match()
	n._msg(5, {"t": "give", "slot": 2, "to": 5})
	n._msg(2, {"t": "give", "slot": 3, "to": 5})
	h.ok(n.swaps.is_empty(), "nobody gets in without asking")
	n._msg(5, {"t": "hand", "up": true})
	n._msg(5, {"t": "give", "slot": 2, "to": 5})
	n._msg(2, {"t": "give", "slot": 0, "to": 5})
	n.give_seat(3, 5)
	h.ok(n.hands == [5] and n.swaps.is_empty(), "only whoever sits there can give the seat away, not even the host")
	n._msg(2, {"t": "give", "slot": 3, "to": 5})
	n._msg(3, {"t": "give", "slot": 1, "to": 5})
	h.ok(n.swaps == {3: 5} and n.seats[3] == 2, "one seat each, and not before the point is over")
	n._msg(2, {"t": "give", "slot": 3, "to": -1})
	h.ok(n.swaps.is_empty() and n.hands == [5], "changed my mind")
	n._msg(2, {"t": "give", "slot": 3, "to": 5})
	n._swap()
	h.ok(n.seats == [0, 3, 4, 5] and n.queue == [1, 2] and n.hands.is_empty(), "swapped: %s %s" % [n.seats, n.queue])
	n._drop(4)
	n._msg(1, {"t": "hand", "up": true})
	h.ok(n.offer() == {"to": 1, "slot": 2}, "the host offers the bot's seat first")
	n.hand_key()
	n._drop(1)
	h.ok(n.swaps.is_empty() and n.hands.is_empty(), "someone who left is not coming in")
	n._msg(2, {"t": "hand", "up": true})
	n.give_seat(0, 2)
	n._swap()
	h.ok(n.seats == [2, 3, -1, 5] and n.roll.seat == -1 and n.queue == [0], "the host can sit out too")
	n.roll.sim.ph = MatchSim.Ph.OVER
	n.end_match()
	h.ok(n.seats == [2, 3, -1, 5] and n.queue == [0], "nothing moves by itself after a match")
	n.free()

## Guests who are all on the relay share one message. With a direct line among them each gets a copy, or that one would hear everything twice.
func test_one_message_for_all_on_the_relay() -> void:
	var n := _net("host")
	var sent := []
	for id in [1, 2, 3]:
		var p := _peer(n, id)
		_hi(n, id, "t%d" % id)
		p.relay = Counter.new(id, sent)
	n.start_match()
	n._process(1.0 / 60)
	h.ok(sent == ["all"], "all three on the relay: %s" % [sent])
	sent.clear()
	n._peers[2].path = "direct"
	n._peers[2].rtc = Counter.new(-2, sent)
	for k in Roll.BEAT[1] + 1:
		n._process(1.0 / 60)
	h.ok(sent.has(1) and sent.has(3) and sent.has(-2) and not sent.has(2) and not sent.has("all"), "a mixed room: %s" % [sent])
	n.free()

class Counter extends RelayLink:
	var log_: Array
	func _init(i: int, l: Array) -> void:
		super(WebSocketPeer.new(), i)
		log_ = l
		up = true
	func send(b: PackedByteArray, _reliable := false) -> void:
		if b[0] != Wire.JSON_MSG:
			log_.append(id)
	func send_all(_b: PackedByteArray) -> void:
		log_.append("all")

## Two seconds of silence from someone on court stop the match, fifteen give the seat to a bot. Leaving on purpose stops nothing.
func test_the_match_waits_for_a_lost_player() -> void:
	var n := _net("host")
	for id in [1, 2]:
		_peer(n, id)
		_hi(n, id, "t%d" % id)
	n.start_match()
	var silent := func(id: int, ms: float) -> void:
		for k in ["got", "heard"]: n._peers[id][k] = Link.now() - ms
	silent.call(1, 1500.0)
	n._process(1.0 / 60)
	h.ok(n.away.is_empty() and n.roll.sim.pt >= 0, "1.5 s is not enough")
	silent.call(1, 2100.0)
	n._process(1.0 / 60)
	h.ok(n.away == ["t1"] and n.roll.sim.pt < 0, "2.1 s is: %s" % [n.away])
	h.ok(n._peers[2].relay.out[-1].away == ["t1"], "the others are told")
	n._peers[1].got = Link.now()
	n._process(1.0 / 60)
	h.ok(n.away.is_empty() and n.roll.sim.pt >= 0, "back again")
	silent.call(1, 2100.0)
	n._signal({"t": "leave", "id": 1})
	n._process(1.0 / 60)
	h.ok(not n._peers.has(1) and n.away == ["t1"] and n.roll.sim.pt < 0, "their room line closing does not end the wait")
	_peer(n, 3)
	_hi(n, 3, "t1", n.gen)
	n._process(1.0 / 60)
	h.ok(n.seats[2] == 3 and n.away.is_empty() and n.roll.sim.pt >= 0, "back on a new line, in the old seat")
	silent.call(3, n.GIVE_UP + 10.0)
	n._process(1.0 / 60)
	h.ok(n.roll._bots[2] and n.away.is_empty() and n.roll.sim.pt >= 0, "a bot plays on after 15 s")
	n.roll.sim.ph = MatchSim.Ph.RESET
	n._awake = Link.now() - 2100.0
	n.roll.sim.pt = 70
	n._process(1.0 / 60)
	h.ok(n.roll.sim.pt < 5, "the host's own freeze starts the point again")
	n._msg(2, {"t": "cut"})
	h.ok(n.roll.sim.pt >= 0, "a guest reporting the same break does not start it twice")
	n._waited = -1e9
	n._msg(2, {"t": "cut"})
	h.ok(n.roll.sim.pt < 0, "one we did not notice does")
	n._msg(2, {"t": "quit"})
	n._process(1.0 / 60)
	h.ok(n.roll._bots[3] and n.away.is_empty(), "whoever leaves on purpose is not waited for")
	n.free()

## The host leaves. The first guest carries the match on, the second one and later the old host find their seats again.
func test_another_guest_takes_over() -> void:
	var a := _net("client")
	_peer(a, 0)
	a.my_id = 1
	a.me.name = "Ann"
	a.gen = 3
	a._make_roll()
	var who := func(n: String) -> Dictionary: return {"name": n, "char": 1.0, "ping": 0.0, "kind": "relay", "token": a._tag(n)}
	a._msg(0, {"t": "room", "you": 1.0, "players": {"0": who.call("Hal"), "1": who.call("Ann"), "2": who.call("Bob"), "3": who.call("Cid")}, "seats": [0.0, -1.0, 1.0, 2.0], "queue": [3.0], "hands": [], "swaps": {},
		"cfg": {"duel": false, "narrow": false, "games": 3.0, "sets": 1.0}, "away": [], "next": "NEXT"})
	for k in 400:                    # until somebody has served
		a.roll.sim.step([Inp.none(), Inp.none(), Inp.none(), Inp.none()])
	a.roll.sim.pts[0] = 2
	a.roll.sim.pts[1] = 1
	a._host_gone("test")
	h.ok(a.moving and a.code == "NEXT" and a._claim and a.mode == "client", "the first in the row opens the next room")
	a._signal({"t": "hi", "id": 0})
	h.ok(a.mode == "host" and a.my_id == 0 and a.roll.is_host and a.seats[2] == 0 and a.roll.seat == 2, "and is the host, in the same seat: %s" % [a.seats])
	a._process(1.0 / 60)
	h.ok(a.away == ["Bob"] and a.roll.sim.pt < 0 and a.roll.sim.pts == [2, 1], "the match waits for the other guest, with the same score: %s %s" % [a.away, a.roll.sim.pts])
	h.ok(a._next != "NEXT" and a._next.length() == 4, "and knows where to go next time")
	_peer(a, 1)
	_hi(a, 1, "Bob", 3)
	a._process(1.0 / 60)
	h.ok(a.seats == [-1, -1, 0, 1] and a.away.is_empty() and a.roll.sim.pt >= 0 and a.roll._bots[0] and not a.roll._bots[3], "on it goes, a bot for the old host: %s" % [a.seats])
	_peer(a, 2)
	_hi(a, 2, "Cid", 3)
	h.ok(a.queue == [2], "whoever watched keeps watching: %s" % [a.queue])
	_peer(a, 3)
	_hi(a, 3, "Hal", 3)
	h.ok(a.seats[0] == 3 and not a.roll._bots[0], "the old host has their seat back")
	a._drop(1, true, true)
	_peer(a, 4)
	a._msg(4, {"t": "hello", "v": a.VERSION, "name": "Bob", "char": 1, "token": "new after a crash", "gen": -1})
	h.ok(a.seats[3] == 4 and a._peers[4].relay.said("start"), "a restarted game is known by its name")
	a.free()

func test_the_next_in_the_row_waits_their_turn() -> void:
	var c := _net("client")
	var p := _peer(c, 0)
	c.my_id = 2
	c.seats = [0, 1, 2, -1]
	c._next = "NEXT"
	c._make_roll()
	p.got = Link.now() - c.MOVE - 100.0
	c._poll_peers()
	h.ok(not c.moving, "silence alone may be our own network")
	c._pong_at = Link.now() - 3100.0
	c._poll_peers()
	h.ok(c.moving and not c._claim, "the server answers, so it is the host: %d" % c._rank)
	c._ws_closed(4004)
	h.ok(c._retry > 0.0 and not c._claim, "not our turn yet")
	c._move_at -= 4100.0
	c._ws_closed(4004)
	h.ok(c._claim, "the first one did not come")
	c._ws_closed(4009)
	h.ok(not c._claim and c.mode == "client", "somebody was faster: we are their guest")
	c._move_at -= 40000.0
	c._ws_closed(4004)
	h.ok(c.mode == "off", "it does not go on for ever")
	c.free()

func test_a_guest_without_a_host_stands_still() -> void:
	var c := _net("client")
	var p := _peer(c, 0)
	c.seats = [-1, -1, 0, -1]
	c._make_roll()
	p.got = Link.now() - 2100.0
	var t: int = c.roll.sim.tick
	for k in 5: c._process(1.0 / 60)
	h.ok(c.cut_off() and c.roll.sim.tick == t, "no guessing on")
	p.got = Link.now()
	for k in 5: c._process(1.0 / 60)
	h.ok(not c.cut_off() and c.roll.sim.tick > t, "on again with the first word from the host")
	c.free()
