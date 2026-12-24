class_name Link extends RefCounted
## One connection to one peer. Subclasses move bytes; this adds test lag and loss on the receiving side.

var id := 0
var kind := "loop"          # loop | direct | relay
var up := false
var dead := false
var lag_ms := 0.0           # added one-way delay
var jitter_ms := 0.0
var loss := 0.0
var _q: Array = []          # [due_ms, bytes, reliable]
var _in: Array = []
var _rng := RandomNumberGenerator.new()
var rx := 0
var tx := 0

static func now() -> float:
	return Time.get_ticks_usec() / 1000.0

func send(_b: PackedByteArray, _reliable := false) -> void:
	pass

func poll() -> void:
	pass

func _got(b: PackedByteArray, reliable: bool, t := now()) -> void:
	rx += b.size()
	if lag_ms <= 0.0 and loss <= 0.0:
		_in.append(b)
		return
	if not reliable and _rng.randf() < loss:
		return
	_q.append([t + lag_ms + _rng.randf() * jitter_ms, b])

## Everything that has arrived by now.
func take(t := now()) -> Array:
	if not _q.is_empty():
		var keep := []
		for e in _q:
			if e[0] <= t:
				_in.append(e[1])
			else:
				keep.append(e)
		_q = keep
	var r := _in
	_in = []
	return r

func close() -> void:
	dead = true
