extends RefCounted
## What the netcode costs and how it looks: host + 3 people who play like people (eight directions, a restless mouse),
## compared with what really happened. SEEDS=6 ./t.sh traffic  averages over six matches each.
var h

class Human:
	var mv := Vector2.ZERO
	var held := 0
	var n := 0
	var stick := false           # a gamepad that never stands still
	func play(m: MatchSim, s: int) -> int:
		var v := Bot.think(m, s)
		if stick:
			n += 1
			return Inp.pack(Inp.move(v) * (0.9 + 0.1 * sin(n * 0.7 + s)), Inp.aim(v), Inp.btn(v))
		n += 1
		held += 1
		var w := Inp.move(v)
		w = Vector2.ZERO if w.length() < 0.3 else Vector2(roundf(w.x / w.length()), roundf(w.y / w.length()))
		if w != mv and held > 7:
			mv = w
			held = 0
		var a := Inp.aim(v) + Vector2(sin(n * 0.21 + s), cos(n * 0.13 + s)) * 0.08
		return Inp.pack(mv, a, Inp.btn(v))

func _play(relay: bool, lag: float, jitter: float, loss: float, sd: int, secs := 100, stick := false) -> Dictionary:
	LoopLink.clock = 1000.0
	var clock := func() -> float: return LoopLink.clock
	var rolls: Array[Roll] = []
	var men: Array[Human] = []
	var links := [null]
	for i in 4:
		var r := Roll.new(MatchSim.new(false, 6, 2), i == 0, i)
		r.sim.replays = false
		r.time_fn = clock
		r.me = i
		rolls.append(r)
		men.append(Human.new())
		men[i].stick = stick
		if i > 0:
			links.append(LoopLink.pair(lag, jitter, loss, sd * 10 + i))
	var host := rolls[0]
	host.sim.traj = sd * 1000
	var echo := [0.0, 0.0, 0.0, 0.0]
	var got := [0.0, 0.0, 0.0, 0.0]
	var ask := [0, 0, 0, 0]
	var states := 0              # whole states sent
	var line := [{}, {}, {}, {}]
	var up := 0                  # messages from the guests
	var down := 0                # messages from the host
	var bytes := 0
	var truth := {}              # tick -> [ball, p0..p3], once nothing can change it any more
	var shown := [[], [], [], []]
	var hits := {}
	var calls := [[], [], [], []]      # points and the like, as each of them saw them announced
	var early := 0
	var busy := 0
	for f in secs * 60:
		LoopLink.clock += 1000.0 / 60.0
		for i in range(1, 4):
			for b in links[i][0].take(LoopLink.clock):
				var r := host.host_input(i, Wire.open(b))
				var t: float = r.time
				ask[i] = r.ask
				if t > echo[i]:
					echo[i] = t
					got[i] = LoopLink.clock
		host.advance(1.0 / 60.0, func() -> int: return men[0].play(host.sim, 0))
		var old := host.sim.tick - T.MAX_LATE - 2
		if host._hist.has(old):
			var a: PackedFloat64Array = host._hist[old]
			var row := [Vector3(a[35], a[36], a[37])]
			for i in 4:
				var o := MatchSim.SIZE - (4 - i) * Pl.SIZE
				row.append(Vector3(a[o + 1], a[o + 2], a[o + 3]))
			truth[old] = row
		if relay:
			var b := host.host_send(line[0], true, range(1, 4).map(func(i: int) -> Array: return [i, i, int(echo[i] + LoopLink.clock - got[i]), ask[i]]))
			if b:
				down += 1
				states += int(b[0] == Wire.SNAP)
				bytes += b.size()
				for i in range(1, 4):
					links[i][0].send(b)
		else:
			for i in range(1, 4):
				var b := host.host_send(line[i], false, [[i, i, int(echo[i] + LoopLink.clock - got[i]), ask[i]]])
				if b:
					down += 1
					states += int(b[0] == Wire.SNAP)
					bytes += b.size()
					links[i][0].send(b)
		var t0 := Time.get_ticks_usec()
		for i in range(1, 4):
			var c := rolls[i]
			for b in links[i][1].take(LoopLink.clock):
				if b[0] == Wire.NEWS:
					c.client_news(Wire.open(b))
				else:
					c.client_snap(Wire.open(b))
			if c._snap_tick < 0:
				if f % 10 == 0:
					links[i][1].send(c.client_packet())
				continue
			c.advance(1.0 / 60.0, func() -> int: return men[i].play(c.sim, i))
			if c.client_due(relay):
				var b := c.client_packet()
				links[i][1].send(b)
				up += 1
			var row := [c.sim.tick, c.alpha, c.ball_pos()]
			for k in 4:
				row.append(c.pl_pos(k))
			shown[i].append(row)
			for e in c.events:
				if e.type in Roll.SURE: calls[i].append([e.type, e.get("team", -1)])
				if e.type == "hit" and e.slot != i and i == 1 and e.err >= -2:
					hits[e.tick] = 1
					if e.tick >= host.sim.tick:
						early += 1
			c.events.clear()
		busy += Time.get_ticks_usec() - t0
		for e in host.events:
			if e.type in Roll.SURE and f < (secs - 1) * 60: calls[0].append([e.type, e.get("team", -1)])
		host.events.clear()
	for i in range(1, 4):            # never a call that a late save undoes, never one missed
		h.ok(calls[0].size() > 0 and calls[i].slice(0, calls[0].size()) == calls[0], "guest %d hears the calls of the host: %s, %s" % [i, calls[i], calls[0]])
	# how far the others and the ball are from where they really were at that tick, and how much they move that they really did not
	var off: Array[float] = []
	var ball: Array[float] = []
	var slide := 0.0
	var frames := 0
	for i in range(1, 4):
		var last := []
		for row in shown[i]:
			var t: int = row[0]
			if not truth.has(t) or not truth.has(t - 1):
				last = []
				continue
			var d := [row[2] - (truth[t - 1][0] as Vector3).lerp(truth[t][0], row[1])]
			for k in 4:
				if k != i:
					d.append(row[3 + k] - (truth[t - 1][1 + k] as Vector3).lerp(truth[t][1 + k], row[1]))
			ball.append(d[0].length())
			for k in range(1, 4):
				off.append(d[k].length())
				if last:
					slide += (d[k] - last[k]).length()
			last = d
			frames += 1
	off.sort()
	ball.sort()
	var pc := func(a: Array[float], q: float) -> float: return a[int(a.size() * q)] * 100.0
	var sum := func(a: Array[float]) -> float: return a.reduce(func(x: float, y: float) -> float: return x + y, 0.0) / a.size() * 100.0
	var r := {"up": up / 3.0 / secs, "down": down / float(secs), "msgs": (up + down) / float(secs), "kbit": bytes * 8.0 / secs / 1000.0, "off": sum.call(off), "off95": pc.call(off, 0.95), "off99": pc.call(off, 0.99),
		"ball": sum.call(ball), "ball99": pc.call(ball, 0.99), "slide": slide / (frames / 60.0) / 3.0 * 100.0, "sync": 100.0 * early / maxi(1, hits.size()), "rtt": rolls[1].rtt, "rewinds": host.rewinds, "states": states, "ms": busy / 3000.0 / (secs * 60), "hits": hits.size()}
	return r

## Averages over SEEDS matches (environment, 1 if not set).
func _line(relay: bool, lag: float, jitter: float, loss: float, sd: int) -> Dictionary:
	var n := maxi(1, int(OS.get_environment("SEEDS")))
	var r := {}
	for k in n:
		var x := _play(relay, lag, jitter, loss, sd + k * 10)
		for key in x:
			r[key] = r.get(key, 0.0) + x[key] / float(n)
	print("    %s %d+%d ms, %.0f%% lost: guest sends %.1f/s, host sends %.1f/s, all %.1f/s, host %.0f kbit/s | players off by %.1f cm (95%%: %.0f, 99%%: %.0f), false movement %.0f cm/s | ball off %.1f cm (99%%: %.0f) | contacts on time %.1f%% of %d | ping shown %.0f | rewinds %d, whole states %.1f | %.2f ms per frame" % ["relay " if relay else "direct",
		lag, jitter, loss * 100, r.up, r.down, r.msgs, r.kbit, r.off, r.off95, r.off99, r.slide, r.ball, r.ball99, r.sync, r.hits, r.rtt, r.rewinds, r.states, r.ms])
	return r

func test_direct_near() -> void:
	var r := _line(false, 15, 3, 0.0, 1)
	h.ok(r.off < 4.0 and r.sync > 98.0, "next door nobody notices the network")

func test_direct_germany() -> void:
	var r := _line(false, 40, 6, 0.01, 2)
	h.ok(r.off < 10.0 and r.ball < 5.0 and r.sync > 90.0, "players and ball are where they seem to be")

func test_direct_wifi() -> void:
	var r := _line(false, 50, 30, 0.03, 3)
	h.ok(r.off < 22.0 and r.sync > 85.0, "bad wifi stays playable")

func test_relay_near() -> void:
	var r := _line(true, 65, 8, 0.0, 4)
	h.ok(r.msgs < 60.0 and r.off < 25.0 and r.sync > 80.0, "few messages, and still good")

func test_relay_far() -> void:
	var r := _line(true, 95, 20, 0.0, 5)
	h.ok(r.msgs < 60.0 and r.off < 40.0 and r.sync > 40.0, "few messages, and still good")

func test_relay_sticks() -> void:
	var r := _play(true, 65, 8, 0.0, 4, 60, true)
	h.ok(r.down <= 61.0 and r.up <= 31.0, "sticks that never rest cost no more than they used to: host %.1f/s, guest %.1f/s, players off by %.1f cm" % [r.down, r.up, r.off])
	print("    sticks: host %.1f/s, guest %.1f/s, players off by %.1f cm" % [r.down, r.up, r.off])
