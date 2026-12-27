class_name RtcLink extends Link
## Direct WebRTC data channels. The client makes the offer; signalling goes through `out`.

signal out(d: Dictionary)

static var used := false
const STATES: Array[String] = ["new", "connecting", "connected", "disconnected", "FAILED", "closed"]

var mine := {}              # ways in, own and theirs: "v4 udp router" -> how many. For the connection log
var theirs := {}
var _state := 0

var pc := WebRTCPeerConnection.new()
var fast: WebRTCDataChannel
var safe: WebRTCDataChannel

func _init(offer: bool) -> void:
	kind = "direct"
	used = true
	pc.initialize({"iceServers": [{"urls": ["stun:stun.cloudflare.com:3478"]}]})
	pc.session_description_created.connect(func(type: String, sdp: String) -> void:
		pc.set_local_description(type, sdp)
		out.emit({"t": "sdp", "type": type, "sdp": sdp}))
	pc.ice_candidate_created.connect(func(media: String, index: int, cand: String) -> void:
		_count(mine, cand)
		out.emit({"t": "ice", "m": media, "i": index, "c": cand}))
	fast = pc.create_data_channel("fast", {"negotiated": true, "id": 1, "ordered": false, "maxRetransmits": 0})
	safe = pc.create_data_channel("safe", {"negotiated": true, "id": 2})
	if offer:
		_offer.call_deferred()

func _offer() -> void:
	pc.create_offer()

static func _count(to: Dictionary, cand: String) -> void:
	var w := NetLog.way(cand)
	to[w] = to.get(w, 0) + 1

func summary() -> String:
	return "%s, open %s, ways in here %s, there %s" % [STATES[pc.get_connection_state()], "yes" if up else "no", mine, theirs]

func signal_in(d: Dictionary) -> void:
	if d.t == "sdp":
		pc.set_remote_description(str(d.type), str(d.sdp))
	elif d.t == "ice":
		_count(theirs, str(d.c))
		pc.add_ice_candidate(str(d.m), int(d.i), str(d.c))

func poll() -> void:
	if dead:
		return
	pc.poll()
	up = fast.get_ready_state() == WebRTCDataChannel.STATE_OPEN and safe.get_ready_state() == WebRTCDataChannel.STATE_OPEN
	if pc.get_connection_state() in [WebRTCPeerConnection.STATE_FAILED, WebRTCPeerConnection.STATE_CLOSED]:
		up = false
	if pc.get_connection_state() != _state:
		_state = pc.get_connection_state()
		NetLog.add("direct line: " + summary())
	while fast.get_available_packet_count() > 0:
		_got(fast.get_packet(), false)
	while safe.get_available_packet_count() > 0:
		_got(safe.get_packet(), true)

func send(b: PackedByteArray, reliable := false) -> void:
	if up:
		tx += b.size()
		(safe if reliable else fast).put_packet(b)

func close() -> void:
	super()
	up = false
	pc.close()
