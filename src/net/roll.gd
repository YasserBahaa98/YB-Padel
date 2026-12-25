class_name Roll extends RefCounted
## Drives a MatchSim over the network with prediction and rollback.
## Host: authoritative; late inputs rewind the match to the tick they belong to (lag compensation).
## Client: runs slightly ahead of the host so its inputs arrive on time, and corrects itself from snapshots.
## A swing takes LEAD ticks from release to contact, so everyone sees every contact at the same match tick;
## the host therefore gets no head start on reading shots.

const MOST := 12                     # ticks per frame at most; the client resends as many inputs, so none are lost in between

var sim: MatchSim
var is_host := true
var seat := -1                       # local player's slot, -1 when spectating
var gen := 0                         # match number, so stale packets are ignored
var events: Array[Dictionary] = []   # de-duplicated, for sound and effects
var alpha := 0.0                     # render interpolation between the last two ticks
var prev_ball := Vector3.ZERO
var prev_pl := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
var err_ball := Vector3.ZERO         # visual offset that hides corrections
var err_pl := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
var rtt := 0.0
var corrections := 0
var rewinds := 0
var margin := 0
var paused := false

var _acc := 0.0
var _rate := 1.0
var _hist := {}                      # tick -> state after that tick
var _inp: Array[Dictionary] = [{}, {}, {}, {}]   # slot -> tick -> packed input
var _last := [Inp.none(), Inp.none(), Inp.none(), Inp.none()]
var _dirty := 1 << 60
var _seen := {}
const SURE := ["point", "fault", "let", "game", "set", "match", "tiebreak"]
var _wait: Array[Dictionary] = []    # client: calls like these are held until the host's match has reached them, a late save may still undo them
var _bots := [false, false, false, false]
var _pend: Array[int] = []
var _snap_tick := -1
var _margin_acc := {}                # slot -> smoothed margin (host)
var _newest := {}                    # slot -> latest tick we have real input for (host)
var _echo := 0
var _jumped := false
var time_fn: Callable = func() -> float: return Time.get_ticks_usec() / 1000.0

func _init(s: MatchSim, host: bool, seat_: int, bots := [false, false, false, false]) -> void:
	sim = s
	is_host = host
	seat = seat_
	_bots = bots
	_hist[sim.tick] = sim.save()

func set_bot(slot: int, on: bool) -> void:
	_bots[slot] = on
	_last[slot] = Inp.none()         # whoever sits down next does not inherit held buttons
	_margin_acc.erase(slot)
	_newest.erase(slot)
	for t: int in _inp[slot].keys():
		if t > sim.tick:
			_inp[slot].erase(t)

## Take another seat, or the bench, in a running match. A client starts over from the next snapshot, with the lead its new role needs.
func sit(s: int) -> void:
	if s == seat:
		return
	seat = s
	_pend.clear()
	_snap_tick = -1

func _input_for(slot: int, tick: int) -> int:
	if _bots[slot] and is_host:
		return Bot.think(sim, slot)
	var d: Dictionary = _inp[slot]
	if d.has(tick):
		_last[slot] = d[tick]
		return d[tick]
	return _last[slot]

func _step() -> void:
	var t := sim.tick + 1
	var used := []
	for i in 4:
		var v := _input_for(i, t)
		used.append(v)
		if is_host:
			_inp[i][t] = v
	sim.step(used)
	for e in sim.events:
		_emit(e)
	sim.events.clear()
	_hist[t] = sim.save()

func _emit(e: Dictionary) -> void:
	if not is_host and e.type in SURE:
		_wait.append(e)
		return
	var key := "%s|%s|%s|%s" % [e.type, e.get("slot", ""), e.get("hit", ""), e.get("kind", "")]
	var last: int = _seen.get(key, -99)
	if e.tick > last + (4 if e.type == "ball" else 12):
		events.append(e)
		_seen[key] = e.tick
	elif e.tick > last:
		_seen[key] = last if e.type != "ball" else e.tick

func _remember() -> void:
	prev_ball = sim.ball.p
	for i in 4:
		prev_pl[i] = sim.pl[i].p

func _trim() -> void:
	var old := sim.tick - T.HISTORY
	_hist.erase(old)
	for i in 4:
		_inp[i].erase(old)

## Rewind to just before tick `from`, then replay up to `goal`, normally where we were.
func _resim(from: int, base: PackedFloat64Array, goal := sim.tick) -> void:
	var b0 := sim.ball.p
	var p0 := [sim.pl[0].p, sim.pl[1].p, sim.pl[2].p, sim.pl[3].p]
	var tr := sim.traj
	sim.load(base)
	_hist[from - 1] = base
	_wait = _wait.filter(func(e: Dictionary) -> bool: return e.tick < from)
	for i in 4:
		_last[i] = _inp[i].get(from - 1, _last[i])
	while sim.tick < goal:
		_step()
	var d := b0 - sim.ball.p
	err_ball = (err_ball + d).limit_length(6.0)
	prev_ball -= d
	if (err_ball.length() > 5.9) or sim.ph != MatchSim.Ph.RALLY:
		err_ball = Vector3.ZERO
	for i in 4:
		var e: Vector3 = p0[i] - sim.pl[i].p
		err_pl[i] = (err_pl[i] + e) if e.length() < 3.0 else Vector3.ZERO
		prev_pl[i] -= e

## Advance real time. `local` returns this tick's packed input for the local seat.
func advance(delta: float, local: Callable) -> int:
	var k := exp(-delta * 14.0)
	err_ball *= k
	for i in 4:
		err_pl[i] *= k
	if paused:
		return 0
	_acc = T.DT if _jumped else _acc + minf(delta, 0.25) * _rate      # a jump has already made up for a long frame
	_jumped = false
	var n := 0
	while _acc >= T.DT and n < MOST:
		_acc -= T.DT
		n += 1
		if is_host and _dirty <= sim.tick:
			if _hist.has(_dirty - 1):
				rewinds += 1
				_resim(_dirty, _hist[_dirty - 1])
			_dirty = 1 << 60
		_remember()
		if seat >= 0:
			var v: int = local.call()
			_inp[seat][sim.tick + 1] = v
			if not is_host:
				_pend.append(v)
				if _pend.size() > MOST:
					_pend.pop_front()
		_step()
		_trim()
	alpha = clampf(_acc / T.DT, 0.0, 1.0)
	return n

# ------------------------------------------------------------------ host side

func host_input(slot: int, p: StreamPeerBuffer) -> Dictionary:
	if p.get_available_bytes() < 11:
		return {"time": 0, "rtt": 0}
	var newest := p.get_u32()
	var time := p.get_u32()
	var r := p.get_u16()
	var n := p.get_u8()
	if slot >= 0 and n > 0 and n <= 16 and p.get_available_bytes() == n * 6:
		var m := float(newest - sim.tick)
		var was: float = _margin_acc.get(slot, m)
		_margin_acc[slot] = minf(was + maxf(0.04, (m - was - 3.0) * 0.1), m)      # remembers jitter, forgets a stall quickly
		var v := 0
		for i in n:
			v = Wire.get_inp(p)
			_put(slot, newest - n + 1 + i, v)
		if newest >= _newest.get(slot, 0):
			_newest[slot] = newest
			for t in range(maxi(newest, sim.tick - T.MAX_LATE) + 1, sim.tick + 1):     # these ticks were guessed from older input
				_put(slot, t, v)
	return {"time": time, "rtt": r}

func _put(slot: int, t: int, v: int) -> void:
	if t > sim.tick:
		if t < sim.tick + T.HISTORY:
			_inp[slot][t] = v
	elif t > sim.tick - T.MAX_LATE and _inp[slot].get(t, 0) != v:
		_inp[slot][t] = v
		_dirty = mini(_dirty, t)

func host_snap(slot: int, echo: int) -> PackedByteArray:
	var used := []
	for i in 4:
		used.append(_inp[i].get(sim.tick, _last[i]))
	return Wire.snap(sim.save(), used, floori(_margin_acc.get(slot, 0.0)), echo, gen)

# ------------------------------------------------------------------ client side

func client_packet() -> PackedByteArray:
	var known := seat >= 0 and _snap_tick >= 0      # before the first snapshot our tick means nothing
	return Wire.inputs(sim.tick, _pend if known else [], int(time_fn.call()), int(rtt))

func client_snap(p: StreamPeerBuffer) -> void:
	if p.get_available_bytes() < 30 or p.get_u8() != gen & 255:
		return
	margin = p.get_8()
	var echo := p.get_u32()
	if echo > _echo:                 # a spectator's echo is repeated in many snapshots; only the first one measures the trip
		_echo = echo
		var r: float = time_fn.call() - echo
		# packets that waited out a freeze look very slow, so rise slowly; one that is much faster is the truth
		rtt = r if rtt <= 0.0 or r < rtt * 0.6 else lerpf(rtt, minf(r, rtt + 50.0), 0.1)
	var used := []
	for i in 4:
		used.append(Wire.get_inp(p))
	var st := Wire.get_floats(p, MatchSim.SIZE)
	if st.is_empty():
		return
	var tk := int(st[0])
	if tk <= _snap_tick:
		return
	var first := _snap_tick < 0
	_snap_tick = tk
	for i in 4:
		if i != seat:
			_inp[i][tk] = used[i]
			_last[i] = used[i]
	while not _wait.is_empty() and _wait[0].tick <= tk:
		var e: Dictionary = _wait.pop_front()
		if int(st[1]) != MatchSim.Ph.RALLY:
			events.append(e)
	var lead := 3 if seat < 0 else clampi(ceili(rtt / 16.67) + 2, 3, T.HISTORY)
	if first or absi(sim.tick - tk - lead) > T.MAX_LATE:       # just joined, or one side stalled: go straight to where we belong
		_pend.clear()                # those presses belong to ticks we are skipping
		_jumped = true
		_resim(tk + 1, st, tk + lead)
		return
	# clock: keep inputs arriving about two ticks early
	if seat >= 0:
		_rate = 1.0 + clampf((2.0 - margin) * 0.02, -0.06, 0.10)
	else:
		_rate = 1.0 + clampf((tk + 3 - sim.tick) * 0.02, -0.06, 0.10)
	if tk > sim.tick:
		_pend.clear()
		_resim(tk + 1, st, tk)
		return
	if _hist.has(tk) and _same(_hist[tk], st):
		_hist[tk] = st
		return
	corrections += 1
	_resim(tk + 1, st)

static func _same(a: PackedFloat64Array, b: PackedFloat64Array) -> bool:
	for i in a.size():
		if absf(a[i] - b[i]) > 0.012:
			return false
	return true

# ------------------------------------------------------------------ rendering helpers

func ball_pos() -> Vector3:
	return prev_ball.lerp(sim.ball.p, alpha) + err_ball

func pl_pos(i: int) -> Vector3:
	return prev_pl[i].lerp(sim.pl[i].p, alpha) + err_pl[i]
