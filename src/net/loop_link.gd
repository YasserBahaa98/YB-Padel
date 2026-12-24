class_name LoopLink extends Link
## In-process pair with its own clock, for deterministic network tests.

var other: LoopLink
static var clock := 0.0

static func pair(lag: float, jitter: float, loss_: float, sd: int) -> Array:
	var a := LoopLink.new()
	var b := LoopLink.new()
	a.other = b; b.other = a
	for l in [a, b]:
		l.lag_ms = lag; l.jitter_ms = jitter; l.loss = loss_; l.up = true
		l._rng.seed = sd + (1 if l == b else 0)
	return [a, b]

func send(b: PackedByteArray, reliable := false) -> void:
	tx += b.size()
	other._got(b, reliable, clock)
