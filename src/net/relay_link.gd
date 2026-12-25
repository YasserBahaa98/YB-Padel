class_name RelayLink extends Link
## Game packets carried by the room's WebSocket when a direct connection is impossible.

static var count := 0       # messages this machine has put on the relay

var ws: WebSocketPeer

func _init(w: WebSocketPeer, to: int) -> void:
	kind = "relay"
	ws = w
	id = to

func send(b: PackedByteArray, _reliable := false) -> void:
	_send_to(id, b)

## One message that the room copies to all guests.
func send_all(b: PackedByteArray) -> void:
	_send_to(255, b)

func _send_to(to: int, b: PackedByteArray) -> void:
	if ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	var m := PackedByteArray([to])
	m.append_array(b)
	tx += m.size()
	count += 1
	ws.send(m)
