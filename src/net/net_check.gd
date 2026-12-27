class_name NetCheck extends Node
## Tries every step of getting online by itself and says which one fails. Only talks to what the game uses anyway, plus one bare knock on 1.1.1.1.

const WAIT := 9.0
const STUN := "stun.cloudflare.com"
const VPNS := ["vpn", "tap-", "tun", "wireguard", "nord", "proton", "hamachi", "radmin", "zerotier", "tailscale", "warp", "openvpn", "surfshark", "mullvad"]

var url := Net._url                   # tests point this somewhere else
var key := Net._key
var r := {}                           # step -> what came out, "ok ..." when it worked
var _left := 0

## All steps at once. Gives [what it means, the whole report].
func run() -> Array:
	var host := url.get_slice("://", 1).get_slice("/", 0).get_slice(":", 0)
	for c: Callable in [_dns.bind("server name", host), _tcp, _web, _room, _udp]:
		_go(c)
	while _left > 0:
		await get_tree().process_frame
	var v := verdict(r, vpn(), key != "" and url != "")
	NetLog.add("check: " + str(r))
	return [v, report(v)]

func _go(c: Callable) -> void:
	_left += 1
	await c.call()
	_left -= 1

func _name(host: String, type := IP.TYPE_ANY) -> String:
	if host.is_valid_ip_address():
		return host
	var q := IP.resolve_hostname_queue_item(host, type)
	if q == IP.RESOLVER_INVALID_ID:
		return ""
	var t := Link.now()
	while IP.get_resolve_item_status(q) == IP.RESOLVER_STATUS_WAITING and Link.now() - t < WAIT * 1000.0:
		await get_tree().process_frame
	var a := IP.get_resolve_item_address(q) if IP.get_resolve_item_status(q) == IP.RESOLVER_STATUS_DONE else ""
	IP.erase_resolve_item(q)
	return a

func _dns(what: String, host: String) -> void:
	var a: String = await _name(host)
	r[what] = "FAILED, not found" if a == "" else ("FAILED, points nowhere (filtered)" if a in ["0.0.0.0", "::", "::1"] or a.begins_with("127.") and not host.begins_with("127.") else "ok")

## Is there any internet at all, without needing names?
func _tcp() -> void:
	var s := StreamPeerTCP.new()
	var t := Link.now()
	s.connect_to_host("1.1.1.1", 443)
	while s.get_status() == StreamPeerTCP.STATUS_CONNECTING and Link.now() - t < WAIT * 1000.0:
		await get_tree().process_frame
		s.poll()
	r["internet"] = "ok, %d ms" % (Link.now() - t) if s.get_status() == StreamPeerTCP.STATUS_CONNECTED else "FAILED"
	s.disconnect_from_host()

## The server over plain https: first with no key, then whether it takes ours.
func _web() -> void:
	var h := HTTPRequest.new()
	h.timeout = WAIT
	add_child(h)
	var base := url.replace("wss://", "https://").replace("ws://", "http://")
	var got := [HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray()]
	if h.request(base + "/") == OK:
		got = await h.request_completed
	r["server"] = "ok" if got[0] == HTTPRequest.RESULT_SUCCESS and got[1] == 200 else "FAILED, " + ({HTTPRequest.RESULT_CANT_RESOLVE: "name not found", HTTPRequest.RESULT_CANT_CONNECT: "refused", HTTPRequest.RESULT_CONNECTION_ERROR: "cut off",
		HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR: "secure line refused", HTTPRequest.RESULT_NO_RESPONSE: "no answer", HTTPRequest.RESULT_TIMEOUT: "no answer in time"}.get(got[0], "error %d" % got[0]) if got[0] != HTTPRequest.RESULT_SUCCESS else "strange answer %d" % got[1])
	for x: String in got[2]:
		if x.to_lower().begins_with("date:"):
			r["clock"] = clock(x.get_slice(":", 1) + ":" + x.get_slice(":", 2) + ":" + x.get_slice(":", 3))
	if r["server"] == "ok" and h.request(base + "/room/OOOO", ["x-yb-key: " + key]) == OK:
		got = await h.request_completed
		r["group key"] = "ok" if got[1] == 426 else ("FAILED, not the right one" if got[1] == 401 else "FAILED, %d / %d" % [got[0], got[1]])
	h.queue_free()

## Local clock against the server's: a wrong one makes every secure line fail.
static func clock(date: String) -> String:
	var w := date.strip_edges().split(" ", false)
	if w.size() < 5:
		return "?"
	var hms := w[4].split(":")
	var at := Time.get_unix_time_from_datetime_dict({"day": int(w[1]), "month": 1 + ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"].find(w[2]), "year": int(w[3]), "hour": int(hms[0]), "minute": int(hms[1]), "second": int(hms[2])})
	var off := int(Time.get_unix_time_from_system()) - at
	return "ok" if absi(off) < 120 else "FAILED, wrong by %d minutes" % (off / 60)

## The same door the game goes through, to a room that never exists: being told so is a success.
func _room() -> void:
	var s := WebSocketPeer.new()
	s.handshake_headers = PackedStringArray(["x-yb-key: " + key])
	var t := Link.now()
	if s.connect_to_url(url + "/room/OOOO") != OK:
		r["room line"] = "FAILED to start"
		return
	while s.get_ready_state() != WebSocketPeer.STATE_CLOSED and Link.now() - t < WAIT * 1000.0:
		await get_tree().process_frame
		s.poll()
	r["room line"] = "ok, %d ms" % (Link.now() - t) if s.get_close_code() == 4004 else "FAILED, " + ("no answer in time" if s.get_ready_state() != WebSocketPeer.STATE_CLOSED else "closed with %d" % s.get_close_code())
	s.close()

## A STUN question over UDP, as a direct line needs it.
func _udp() -> void:
	var a: String = await _name(STUN, IP.TYPE_IPV4)
	if a == "":
		r["direct lines"] = "FAILED, helper not found"
		return
	var u := PacketPeerUDP.new()
	u.connect_to_host(a, 3478)
	var ask := PackedByteArray([0, 1, 0, 0, 0x21, 0x12, 0xA4, 0x42])
	ask.append_array(Crypto.new().generate_random_bytes(12))
	r["direct lines"] = "FAILED, UDP gets no answer"
	for i in 6:
		var t := Link.now()
		u.put_packet(ask)
		while Link.now() - t < 700.0:
			await get_tree().process_frame
			if u.get_available_packet_count() > 0:
				var b := u.get_packet()
				if b.size() >= 20 and b[0] == 1 and b[1] == 1 and b.slice(8, 20) == ask.slice(8, 20):
					r["direct lines"] = "ok, %d ms" % (Link.now() - t)
					u.close()
					return
	u.close()

static func adapters() -> PackedStringArray:
	var out := PackedStringArray()
	for i: Dictionary in IP.get_local_interfaces():
		if Array(i.addresses).any(func(a: String) -> bool: return not a.begins_with("127.") and not a.begins_with("fe80") and not a.begins_with("169.254") and a not in ["::1", "0:0:0:0:0:0:0:1"] and not a.begins_with("fe8")):
			out.append(str(i.friendly))
	return out

static func vpn() -> String:
	for n in adapters():
		if VPNS.any(func(v: String) -> bool: return n.to_lower().contains(v)):
			return n
	return ""

## What the player should do about it, in one or two sentences.
static func verdict(d: Dictionary, vpn_: String, has_key: bool) -> String:
	var ok := func(k: String) -> bool: return str(d.get(k, "")).begins_with("ok")
	var also := " A VPN seems to be on (%s): turn it off first." % vpn_ if vpn_ != "" else ""
	if not has_key:
		return "This copy of the game cannot go online. Get the zip again and unzip all of it."
	if ok.call("room line"):
		return "Everything needed to join works on this PC. Still stuck? Send this report, and one from the host." + ("" if ok.call("direct lines") else " Direct lines are blocked here, so the slower relay is used.") + also
	if str(d.get("group key", "")).contains("not the right one"):
		return "This copy of the game is too old. Get the newest zip."
	if not ok.call("internet") and not ok.call("direct lines") and not ok.call("server name"):
		return "The game gets no internet at all. Check the connection, then allow the game in Windows Firewall and the antivirus." + also
	if str(d.get("clock", "")).begins_with("FAILED"):
		return "The clock of this PC is wrong. Set date and time to automatic in Windows and try again."
	if not ok.call("server name"):
		return "Your internet provider or a filter hides our server. Try a phone hotspot. If that works, change the DNS to 1.1.1.1." + also
	if str(d.get("server", "")).contains("secure line"):
		return "Something breaks the secure line to our server. Set the Windows clock to automatic, and let the antivirus skip this game." + also
	if ok.call("server"):
		return "Our server answers, but the line to the rooms is cut, mostly by an antivirus or a company network. Switch off its web protection for this game, or try a phone hotspot." + also
	return "Our server cannot be reached from here. Try a phone hotspot. If that works, it is this network, otherwise the firewall or antivirus on this PC." + also

func report(v: String) -> String:
	var s := "YB PADEL CONNECTION REPORT\n%s here, %s UTC, game version %d, %s %s\n" % [Time.get_datetime_string_from_system(false, true), Time.get_datetime_string_from_system(true, true), Net.VERSION, OS.get_name(), OS.get_version()]
	s += "Direct line library: %s. Network adapters: %s\nResult: %s\n\n" % ["there" if ClassDB.class_exists("WebRTCLibPeerConnection") else "MISSING", ", ".join(adapters()), v]
	for k in ["internet", "server name", "server", "group key", "room line", "direct lines", "clock"]:
		s += "%s: %s\n" % [k, r.get(k, "not tried")]
	return s + "\nWHAT HAPPENED\n" + NetLog.tail() + "\nEND OF REPORT\n"
