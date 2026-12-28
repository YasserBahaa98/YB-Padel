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
var _stamps := [0, 0, 0, 0, 0]       # host, per seat: goes up whenever they do something the others cannot foresee. The last one: a point is over
var _level := 0                      # client: how good the bots are
var _ask := 0                        # client: goes up when we need the whole state
var _ask_at := 0.0                   # ... since when we wait for it, -1 while all is well
var _urgent := false
var _early := 2                      # client: ticks our inputs should reach the host ahead of time: one less where the line is direct and even
var _rough := 20.0                   # client: how many ms the trip differs from one packet to the next
var _again := 0                      # client: how often the newest change is still to be repeated, in case it got lost
var _top := 0                        # host: the newest tick played so far, as opposed to replayed
var _hand := Inp.none()              # the local player's last input
var _fresh := 0                      # client: ticks since our last packet
var _told := 0                       # client: the newest input the host has been sent
var _news_tick := -1
var _marks: Array = []               # the last points: [tick the serve began, the state then, tick it was over or 0]
var _own := -1                       # host who took over: the match keeps the bots it began with
var _era := 0                        # host: goes up when the match was changed by hand, then everybody needs the whole state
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
	_stamps[slot] += 1
	for t: int in _inp[slot].keys():
		if t > sim.tick:
			_inp[slot].erase(t)

## Take another seat, or the bench, in a running match. A client starts over from the next snapshot, with the lead its new role needs.
func sit(s: int) -> void:
	if s == seat:
		return
	seat = s
	restart()

## Guest: forget what we knew and begin again from the host's next whole state.
func restart() -> void:
	is_host = false
	for d in _inp:
		d.clear()
	_pend.clear()
	_wait.clear()
	_marks.clear()
	_dirty = 1 << 60
	_echo = 0
	_snap_tick = -1
	_news_tick = -1
	_ask_at = -1.0
	_need_state()

## The host is gone and we are the host from now on. What happened after tick `began` was only our guess.
func take_over(s: int, bots: Array, began: float) -> void:
	is_host = true
	seat = s
	_bots = bots
	_own = _level
	_rate = 1.0
	rtt = 0.0
	_top = sim.tick
	for i in 4:
		_inp[i].clear()
		_last[i] = Inp.none()
	_pend.clear()
	_wait.clear()
	_margin_acc.clear()
	_newest.clear()
	_dirty = 1 << 60
	hold(began)

func _skill() -> int:
	return _level if not is_host else _own if _own >= 0 else Opt.bots

func _input_for(slot: int, tick: int) -> int:
	if _bots[slot]:                  # everybody thinks for the bots, the same thoughts: nothing about them has to be sent
		return Bot.think(sim, slot, Bot.SKILL[_skill()])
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
		if is_host and i == seat:
			_stamps[i] += int(v != _inp[i].get(t if t <= _top else t - 1, -1))
		_inp[i][t] = v
	_top = maxi(_top, t)
	var was := sim.ph
	var rally := was == MatchSim.Ph.RALLY
	sim.step(used)
	_mark(t, was)
	if rally and sim.ph != MatchSim.Ph.RALLY:
		_stamps[4] += 1              # the others hold their call until they hear this
	for e in sim.events:
		_emit(e)
	sim.events.clear()
	_hist[t] = sim.save()

func _mark(t: int, was: MatchSim.Ph) -> void:
	while _marks and _marks[-1][0] >= t:      # played again after a late input
		_marks.pop_back()
	if _marks and _marks[-1][2] >= t:
		_marks[-1][2] = 0
	if was == MatchSim.Ph.RESET and sim.ph == MatchSim.Ph.SERVE:
		if _marks and _marks[-1][2] == 0:      # that serve is played again, or its end was skipped
			_marks.pop_back()
		_marks.append([t, sim.save(), 0])
		if _marks.size() > 4:
			_marks.pop_front()
	elif was in PLAY and sim.ph not in PLAY and _marks:
		_marks[-1][2] = t
const PLAY := [MatchSim.Ph.SERVE, MatchSim.Ph.TOSS, MatchSim.Ph.RALLY]

## Host: somebody is gone since tick `began`. The point that was on then does not count: back to its serve, and wait.
## A point that was over by then stands, and we wait after its replay. True once the match is on hold.
func hold(began: float) -> bool:
	if sim.pt < 0:
		return true
	var st := PackedFloat64Array()
	for m: Array in _marks:
		if m[2] == 0 or m[2] > began:
			st = m[1].duplicate()
			break
	if st.is_empty() and sim.ph != MatchSim.Ph.RESET and not (_marks.is_empty() and sim.ph in PLAY):
		return false
	if st:
		var at := sim.pl.map(func(q: Pl) -> Vector3: return q.p)
		st[0] = sim.tick
		st[30] = sim.traj + 1
		sim.load(st)
		for i in 4:
			sim.pl[i].p = at[i]          # they walk back
	sim.hold()
	_changed_by_hand()
	return true

func release() -> void:
	if sim.pt < 0:
		sim.pt = 0
		_changed_by_hand()

## Nothing may rewind to before this moment, or it would be undone.
func _changed_by_hand() -> void:
	_marks.clear()
	_hist.clear()
	_hist[sim.tick] = sim.save()
	_dirty = 1 << 60
	_era += 1
	err_ball = Vector3.ZERO

func _emit(e: Dictionary) -> void:
	if not is_host and e.type in SURE:
		_wait.append(e)
	else:
		_announce(e)

## Once only: a tick that is played again after a late input has the same things happen again.
func _announce(e: Dictionary) -> void:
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

## The game reads the aim only on the tick the shot button goes down or is let go. The rest of the time the mouse is nobody's business:
## without it a player's input stands still for long stretches, and what stands still needs no messages and is guessed right.
static func steady(was: int, v: int) -> int:
	if (Inp.btn(was) & Inp.SHOT == 0) != (Inp.btn(v) & Inp.SHOT == 0):
		return v
	return v & ~0xFFFF0000 | was & 0xFFFF0000

# ------------------------------------------------------------------ host side

func host_input(slot: int, p: StreamPeerBuffer) -> Dictionary:
	if p.get_available_bytes() < 12:
		return {"time": 0, "rtt": 0, "ask": 0}
	var newest := p.get_u32()
	var time := p.get_u32()
	var r := p.get_u16()
	var ask := p.get_u8()
	var list := Wire.get_inputs(p)
	var n := list.size()
	if slot >= 0 and n > 0:
		var m := float(newest - sim.tick)
		var was: float = _margin_acc.get(slot, m)
		var gap := clampi(newest - _newest.get(slot, 0), 1, 12)      # guests write less often when they have nothing to say
		_margin_acc[slot] = minf(was + maxf(0.04 * gap, (m - was - 3.0) * 0.1), m)      # remembers jitter, forgets a stall quickly
		var v := 0
		for i in n:
			v = list[i]
			_put(slot, newest - n + 1 + i, v)
		if newest >= _newest.get(slot, 0):
			_newest[slot] = newest
			for t in range(maxi(newest, sim.tick - T.MAX_LATE) + 1, sim.tick + 1):     # these ticks were guessed from older input
				_put(slot, t, v)
	return {"time": time, "rtt": r, "ask": ask}

func _put(slot: int, t: int, v: int) -> void:
	if t > sim.tick:
		if t < sim.tick + T.HISTORY and _inp[slot].get(t, -1) != v:
			_stamps[slot] += int(v != _inp[slot].get(t - 1, _last[slot]))
			_inp[slot][t] = v
	elif t > sim.tick - T.MAX_LATE and _inp[slot].get(t, 0) != v:
		_inp[slot][t] = v
		_dirty = mini(_dirty, t)
		_stamps[slot] += 1

## All changes of input after tick `from`, including those that arrived early and are still to come: [slot, ticks after `from`, input]
func _changes(from: int, but := -1) -> Array:
	var r := []
	for i in 4:
		if i == but or _bots[i]:
			continue
		var d: Dictionary = _inp[i]
		var was: int = d.get(from, -1)
		for t in range(from + 1, mini(maxi(sim.tick, _newest.get(i, 0)), from + 63) + 1):
			var v: int = d.get(t, was)
			if v != was:
				r.append([i, t - from, v])
				was = v
	return r

func _margins(who: Array) -> Array:
	return who.map(func(w: Array) -> Array: return [w[0], floori(_margin_acc.get(w[1], 0.0)), w[2]])

## Who is a bot, and how good they are.
func _play() -> int:
	var r := _skill() << 4
	for i in 4:
		r |= int(_bots[i]) << i
	return r

## `who`: [id, slot, echo, ask] of everyone this goes to.
func host_snap(who: Array) -> PackedByteArray:
	var used := []
	for i in 4:
		used.append(_inp[i].get(sim.tick, _last[i]))
	return Wire.snap(sim.save(), used, _margins(who), _changes(sim.tick), gen, _play())

## Ticks between two signs of life when nobody does anything. Each brings the clocks together and lets the others check their match.
const BEAT := [10, 30]               # on a direct line, on the relay

## What to send down a line now, empty if nothing needs saying. Everybody plays the same match from the same inputs, so only
## changes are sent, at once; the whole state only goes to someone who asks because their match has gone another way.
## `line` remembers what was sent there, `who` is as above. The relay counts messages, so it has a budget:
## three at once if need be, but no more than 20 a second per guest (30 for one) when somebody's stick never stands still.
func host_send(line: Dictionary, relay: bool, who: Array) -> PackedByteArray:
	line.credit = minf(3.0, line.get("credit", 3.0) + (sim.tick - line.get("sent", sim.tick)) * maxf(0.5, who.size() / 3.0)) if relay else 3.0
	line.sent = sim.tick
	var own: int = who[0][1] if who.size() == 1 else -1      # nobody needs to hear what they did themselves
	var stamp := 0
	for i in 5:
		stamp += _stamps[i] if i != own else 0
	var state: bool = line.get("play", -1) != _play() or line.era != _era      # a match begins, someone stands up or sits down, a point is replayed
	var asks: Dictionary = line.get_or_add("asks", {})
	for w: Array in who:
		state = state or asks.get(w[0], -1) != w[3]
		asks[w[0]] = w[3]
	var quiet: int = sim.tick - line.get("said", -99)
	var fresh: bool = line.get("stamp", -1) != stamp
	if not state and quiet < BEAT[int(relay)] and not (fresh and line.credit >= 1.0) and not (line.again and quiet >= 4):
		return PackedByteArray()
	line.credit -= 1.0
	line.said = sim.tick
	line.stamp = stamp
	line.again = fresh and not relay                         # a direct line may lose it, so unless there is more to say soon, say it twice
	if state:
		line.play = _play()
		line.era = _era
		return host_snap(who)
	var old := sim.tick - T.MAX_LATE - 1                     # nothing can change that tick any more
	var now: bool = sim.tick - line.get("check", -99) >= BEAT[int(relay)] and _hist.has(old)
	if now:
		line.check = sim.tick
	return Wire.news(sim.tick, sim.ph, _margins(who), _changes(old + 1, own), gen, check(_hist[old]) if now else PackedByteArray())

## A few bytes to tell whether two matches are still the same: every whole number of the state has to be, places may differ by 2 cm.
static func check(st: PackedFloat64Array) -> PackedByteArray:
	var whole := PackedInt32Array()
	for i in range(1, 31):
		whole.append(int(st[i]))
	var p := StreamPeerBuffer.new()
	p.put_u16(0)
	for i in [35, 36, 37]:
		p.put_16(clampi(roundi(st[i] * 100.0), -32000, 32000))
	for k in 4:
		var o := MatchSim.SIZE - (4 - k) * Pl.SIZE
		for i in WHOLE:
			whole.append(int(st[o + i]))
		p.put_16(roundi(st[o + 1] * 100.0))
		p.put_16(roundi(st[o + 3] * 100.0))
	p.seek(0)
	p.put_u16(hash(whole) & 0xFFFF)
	return p.data_array
const WHOLE := [6, 7, 8, 9, 11, 12, 13, 14, 20, 21, 22, 23, 24, 25, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41]      # in Pl.save()
const CHECK := 24                    # bytes of it

# ------------------------------------------------------------------ client side

## Is it time to write to the host? At once when our input changed, otherwise just often enough to keep the clocks together.
func client_due(relay: bool) -> bool:
	_early = 2 if relay or _rough > 11.0 else 1
	if _urgent or seat < 0:
		return _urgent or _fresh >= 30
	var v: int = _pend[-1] if _pend else _told
	if v != _told and (_fresh >= 2 or Inp.btn(v) != Inp.btn(_told)):
		_again = 0 if relay else 2 + int(Inp.btn(v) != Inp.btn(_told))      # a direct line may lose it. With one copy less, people jump about on bad Wi-Fi
		return true
	return _fresh >= (20 if relay else 10) or _again > 0 and _fresh >= 3

func client_packet() -> PackedByteArray:
	_fresh = 0
	_urgent = false
	_again = maxi(_again - 1, 0)
	if _ask_at >= 0.0 and time_fn.call() - _ask_at > maxf(rtt, 150.0) + 100.0:      # the answer got lost
		_ask_at = -1.0
		_need_state()
	if _pend:
		_told = _pend[-1]
	var known := seat >= 0 and _snap_tick >= 0      # before the first snapshot our tick means nothing
	return Wire.inputs(sim.tick, _pend if known else [], int(time_fn.call()), int(rtt), _ask)

## Our match is not the host's: have the whole state sent.
func _need_state() -> void:
	if _ask_at < 0.0:
		_ask = _ask + 1 & 255
		_ask_at = time_fn.call()
		_urgent = true

## How early our inputs reach the host, and how long the trip takes. False if the packet was cut short.
func _about_me(p: StreamPeerBuffer) -> bool:
	var n := p.get_u8() if p.get_available_bytes() > 0 else 0
	if p.get_available_bytes() < n * 6:
		return false
	for k in n:
		var id := p.get_u8()
		var m := p.get_8()
		var echo := p.get_u32()
		if id != me:
			continue
		margin = m
		if echo > _echo:             # it is repeated until we write again; only the first one measures the trip
			_echo = echo
			var r: float = time_fn.call() - echo
			_rough = lerpf(_rough, minf(absf(r - rtt), 100.0), 0.05)
			# packets that waited out a freeze look very slow, so rise slowly; one that is much faster is the truth
			rtt = r if rtt <= 0.0 or r < rtt * 0.6 else lerpf(rtt, minf(r, rtt + 50.0), 0.1)
	return true

func _lead() -> int:
	return 3 if seat < 0 else clampi(ceili(rtt / 16.67) + _early, 3, T.HISTORY)

## Others changed their input: note it, and replay from there before the next tick. Now and then: are we still in the same match?
func client_news(p: StreamPeerBuffer) -> void:
	if p.get_available_bytes() < 8 or p.get_u8() != gen & 255 or not _about_me(p) or p.get_available_bytes() < 6 or _snap_tick < 0:
		return
	var tk := p.get_u32()
	var ph := p.get_u8()
	var list: Variant = Wire.get_changes(p)
	if list == null or tk < _news_tick:
		return
	_news_tick = tk
	var old := tk - T.MAX_LATE - 1
	if p.get_available_bytes() >= CHECK and old > _snap_tick and old < _dirty and _hist.has(old):
		var a := StreamPeerBuffer.new()
		a.data_array = check(_hist[old])
		var same := a.get_u16() == p.get_u16()
		for i in CHECK / 2 - 1:
			same = same and absi(a.get_16() - p.get_16()) <= 2
		if not same:
			_need_state()
	_learn(old + 1, list)
	_hear_calls(tk, ph)
	_pace(tk)
	if absi(sim.tick - tk - _lead()) > T.MAX_LATE:      # one side stalled
		_need_state()

## The host's match has come this far: calls we held back are true if the point is over there too.
func _hear_calls(tk: int, ph: int) -> void:
	while not _wait.is_empty() and _wait[0].tick <= tk:
		var e: Dictionary = _wait.pop_front()
		if ph != MatchSim.Ph.RALLY:
			_announce(e)

## Clock: keep our inputs arriving a little early, or as a spectator stay a little ahead of the host.
func _pace(tk: int) -> void:
	_rate = 1.0 + clampf((_early - margin if seat >= 0 else tk + 3 - sim.tick) * 0.02, -0.06, 0.10)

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
	if p.get_available_bytes() < 31 or p.get_u8() != gen & 255 or not _about_me(p) or p.get_available_bytes() < 25:
		return
	var play := p.get_u8()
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
	_ask_at = -1.0
	_level = mini(play >> 4, Bot.SKILL.size() - 1)
	for i in 4:
		_bots[i] = play >> i & 1 == 1 and i != seat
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
	if st[2] < 0.0:                  # on hold: that point does not count
		_wait.clear()
		_marks.clear()
	_hear_calls(tk, int(st[1]))
	var lead := _lead()
	if first or absi(sim.tick - tk - lead) > T.MAX_LATE:       # just joined, or one side stalled: go straight to where we belong
		_pend.clear()                # those presses belong to ticks we are skipping
		_jumped = true
		_marks.clear()               # we may have skipped the end of a point
		_resim(tk + 1, st, tk + lead)
		return
	_pace(tk)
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
