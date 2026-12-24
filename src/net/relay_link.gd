class_name RelayLink extends Link
## Game packets carried by the room's WebSocket when a direct connection is impossible.

var ws: WebSocketPeer

func _init(w: WebSocketPeer, to: int) -> void:
	kind = "relay"
	ws = w
	id = to

func send(b: PackedByteArray, _reliable := false) -> void:
	if ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	var m := PackedByteArray([id])
	m.append_array(b)
	tx += m.size()
	ws.send(m)
