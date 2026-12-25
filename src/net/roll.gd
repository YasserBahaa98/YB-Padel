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
var me := 0                          # client: our id, to find our own numbers in a snapshot meant for everybody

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
var _stamp := 0                      # host: goes up whenever someone does something the others cannot foresee
var _top := 0                        # host: the newest tick played so far, as opposed to replayed
var _hand := Inp.none()              # the local player's last input
var _fresh := 0                      # client: ticks since our last packet
var _told := 0                       # client: the newest input the host has been sent
var _changed := 99                   # client: ticks since our input last changed
var _news_tick := -1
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
	_news_tick = -1

func _input_for(slot: int, tick: int) -> int:
	if _bots[slot] and is_host:
		return Bot.think(sim, slot, Bot.SKILL[Opt.bots])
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
		if is_host and (_bots[i] or i == seat) and v != _inp[i].get(t if t <= _top else t - 1, -1):
			_stamp += 1
		_inp[i][t] = v
	_top = maxi(_top, t)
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
	_dirty = 1 << 60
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
		if _dirty <= sim.tick:
			if _hist.has(_dirty - 1):
				rewinds += 1
				_resim(_dirty, _hist[_dirty - 1])
			_dirty = 1 << 60
		_remember()
		if seat >= 0:
			var v := steady(_hand, local.call())
			if not is_host:
				_changed = 0 if v != _hand else _changed + 1
			_hand = v
			_inp[seat][sim.tick + 1] = v
			if not is_host:
				_pend.append(v)
				if _pend.size() > MOST:
					_pend.pop_front()
		_step()
		_trim()
	_fresh += n
	alpha = clampf(_acc / T.DT, 0.0, 1.0)
	return n

## The game reads the aim only on the tick the shot button is let go. The rest of the time the mouse is nobody's business:
## without it a player's input stands still for long stretches, and what stands still needs no messages and is guessed right.
static func steady(was: int, v: int) -> int:
	if Inp.btn(was) & Inp.SHOT and not Inp.btn(v) & Inp.SHOT:
		return v
	return v & ~0xFFFF0000 | was & 0xFFFF0000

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
		var gap := clampi(newest - _newest.get(slot, 0), 1, 12)      # guests write less often when they have nothing to say
		_margin_acc[slot] = minf(was + maxf(0.04 * gap, (m - was - 3.0) * 0.1), m)      # remembers jitter, forgets a stall quickly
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
		if t < sim.tick + T.HISTORY and _inp[slot].get(t, -1) != v:
			if v != _inp[slot].get(t - 1, _last[slot]):
				_stamp += 1
			_inp[slot][t] = v
	elif t > sim.tick - T.MAX_LATE and _inp[slot].get(t, 0) != v:
		_inp[slot][t] = v
		_dirty = mini(_dirty, t)
		_stamp += 1

## All changes of input after tick `from`, including those that arrived early and are still to come: [slot, ticks after `from`, input]
func _changes(from: int) -> Array:
	var r := []
	for i in 4:
		var d: Dictionary = _inp[i]
		var was: int = d.get(from, -1)
		for t in range(from + 1, mini(maxi(sim.tick, _newest.get(i, 0)), from + 63) + 1):
			var v: int = d.get(t, was)
			if v != was:
				r.append([i, t - from, v])
				was = v
	return r

## `who`: [id, slot, echo] of everyone this goes to.
func host_snap(who: Array) -> PackedByteArray:
	var used := []
	for i in 4:
		used.append(_inp[i].get(sim.tick, _last[i]))
	return Wire.snap(sim.save(), used, who.map(func(w: Array) -> Array: return [w[0], floori(_margin_acc.get(w[1], 0.0)), w[2]]), _changes(sim.tick), gen)

## What to send down a line now, empty if nothing needs saying. News goes out at once; the whole state follows at a slower beat,
## to repair what got lost. `line` remembers what was sent there, `who` is as above. The relay counts messages, so it has a budget:
## three at once if need be, but no more than 20 a second per guest (30 for one) when somebody's stick never stands still.
func host_send(line: Dictionary, relay: bool, who: Array) -> PackedByteArray:
	line.credit = minf(3.0, line.get("credit", 3.0) + (sim.tick - line.get("sent", sim.tick)) * maxf(0.5, who.size() / 3.0)) if relay else 3.0
	if sim.tick - line.get("snap", -99) >= (6 if relay else 3):
		line.snap = sim.tick
	elif line.stamp == _stamp or line.credit < 1.0:
		line.sent = sim.tick
		return PackedByteArray()
	line.credit -= 1.0
	line.stamp = _stamp
	line.sent = sim.tick
	return host_snap(who) if line.snap == sim.tick else Wire.news(sim.tick, _changes(sim.tick - T.MAX_LATE), gen)

# ------------------------------------------------------------------ client side

## Is it time to write to the host? At once when our input changed, otherwise just often enough to keep the clocks together.
func client_due(relay: bool) -> bool:
	if relay:
		var v: int = _pend[-1] if _pend else _told
		return _fresh >= 10 or v != _told and (_fresh >= 2 or Inp.btn(v) != Inp.btn(_told))
	return _fresh >= (1 if _changed < 4 else 3)      # nothing is sent twice on this line, so a change is repeated

func client_packet() -> PackedByteArray:
	_fresh = 0
	if _pend:
		_told = _pend[-1]
	var known := seat >= 0 and _snap_tick >= 0      # before the first snapshot our tick means nothing
	return Wire.inputs(sim.tick, _pend if known else [], int(time_fn.call()), int(rtt))

## Others changed their input: note it, and replay from there before the next tick.
func client_news(p: StreamPeerBuffer) -> void:
	if p.get_available_bytes() < 6 or p.get_u8() != gen & 255 or _snap_tick < 0:
		return
	var tk := p.get_u32()
	var list: Variant = Wire.get_changes(p)
	if list != null and tk >= _news_tick:
		_news_tick = tk
		_learn(tk - T.MAX_LATE, list)

## Write down what the others pressed. Each entry holds until the next one of that player, or until we hear more.
func _learn(from: int, list: Array) -> void:
	for k in list.size():
		var i: int = list[k][0]
		if i == seat:
			continue
		var t: int = from + list[k][1]
		var v: int = list[k][2]
		var last: bool = k + 1 == list.size() or list[k + 1][0] != i
		if k == 0 or list[k - 1][0] != i:
			for old: int in _inp[i].keys():
				if old > sim.tick and old >= t:
					_inp[i].erase(old)
		if t > sim.tick:
			_inp[i][t] = v
		for u in range(maxi(t, _snap_tick + 1), (sim.tick if last else mini(sim.tick, from + list[k + 1][1] - 1)) + 1):
			if _inp[i].get(u, -1) != v:
				_inp[i][u] = v
				_dirty = mini(_dirty, u)
		if last and t <= sim.tick:
			_last[i] = v

func client_snap(p: StreamPeerBuffer) -> void:
	if p.get_available_bytes() < 30 or p.get_u8() != gen & 255:
		return
	var echo := 0
	for k in p.get_u8():
		var id := p.get_u8()
		var m := p.get_8()
		var e := p.get_u32()
		if id == me:
			margin = m
			echo = e
	if echo > _echo:                 # a spectator's echo is repeated in many snapshots; only the first one measures the trip
		_echo = echo
		var r: float = time_fn.call() - echo
		# packets that waited out a freeze look very slow, so rise slowly; one that is much faster is the truth
		rtt = r if rtt <= 0.0 or r < rtt * 0.6 else lerpf(rtt, minf(r, rtt + 50.0), 0.1)
	var used := []
	for i in 4:
		used.append(Wire.get_inp(p))
	var news: Variant = Wire.get_changes(p)
	if news == null:
		return
	var st := Wire.get_floats(p, MatchSim.SIZE)
	if st.is_empty():
		return
	var tk := int(st[0])
	if tk <= _snap_tick:
		return
	var first := _snap_tick < 0
	_snap_tick = tk
	if tk >= _news_tick:             # an older one knows less than we already do
		_news_tick = tk
		var all := []
		for i in 4:
			all.append([i, 0, used[i]])
			all.append_array(news.filter(func(e: Array) -> bool: return e[0] == i))
		for i in 4:
			if i != seat:
				_inp[i][tk] = used[i]
				_last[i] = used[i]
		_learn(tk, all)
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
