class_name Wire
## Compact binary messages. First byte is the type.

enum { INPUT = 1, SNAP = 2, JSON_MSG = 3, NEWS = 4 }

## Small whole numbers take one byte, everything else a marker plus float32, or 64 bits where that would lose something:
## from the state in a snapshot a guest has to play on exactly like the host.
static func put_floats(p: StreamPeerBuffer, a: PackedFloat64Array) -> void:
	for f in a:
		if f == int(f) and f >= -120.0 and f <= 120.0 and (f != 0.0 or atan2(f, -1.0) > 0.0):      # -0.0 has to go as a float, or it arrives as 0.0
			p.put_8(int(f))
		elif PackedFloat32Array([f])[0] == f:
			p.put_8(127)
			p.put_float(f)
		else:
			p.put_8(126)
			p.put_double(f)

## Empty if the packet was cut short.
static func get_floats(p: StreamPeerBuffer, n: int) -> PackedFloat64Array:
	var a := PackedFloat64Array()
	a.resize(n)
	for i in n:
		if p.get_available_bytes() < 1:
			return PackedFloat64Array()
		var b := p.get_8()
		if p.get_available_bytes() < (4 if b == 127 else 8 if b == 126 else 0):
			return PackedFloat64Array()
		a[i] = p.get_float() if b == 127 else p.get_double() if b == 126 else float(b)
	return a

static func put_inp(p: StreamPeerBuffer, v: int) -> void:
	p.put_u32(v & 0xFFFFFFFF)
	p.put_u16(v >> 32 & 0xFFFF)

static func get_inp(p: StreamPeerBuffer) -> int:
	var a := p.get_u32()
	return a | p.get_u16() << 32

## The last ticks of one player, newest last. Inputs mostly stay the same, so only those that differ from the one before are written.
## `ask` goes up when the guest needs the whole state.
static func inputs(tick: int, list: Array, time_ms: int, rtt: int, ask := 0) -> PackedByteArray:
	var p := StreamPeerBuffer.new()
	p.put_u8(INPUT)
	p.put_u32(tick)
	p.put_u32(time_ms)
	p.put_u16(clampi(rtt, 0, 9999))
	p.put_u8(ask)
	p.put_u8(list.size())
	var differs := 0
	for i in list.size():
		if i == 0 or list[i] != list[i - 1]:
			differs |= 1 << i
	p.put_u16(differs)
	for i in list.size():
		if differs >> i & 1:
			put_inp(p, list[i])
	return p.data_array

## Empty if the packet was cut short.
static func get_inputs(p: StreamPeerBuffer) -> Array:
	var r := []
	if p.get_available_bytes() < 3:
		return r
	var n := p.get_u8()
	var differs := p.get_u16()
	for i in mini(n, 16):
		if differs >> i & 1:
			if p.get_available_bytes() < 6:
				return []
			r.append(get_inp(p))
		elif i == 0:
			return []
		else:
			r.append(r[-1])
	return r

## Each receiver finds what concerns only them: [id, margin, echo].
static func put_who(p: StreamPeerBuffer, who: Array) -> void:
	p.put_u8(who.size())
	for w in who:
		p.put_u8(w[0])
		p.put_8(clampi(w[1], -100, 100))
		p.put_u32(w[2])

## The whole state, for everybody at once. `used`: the inputs of this tick. `play`: which seats are bots, and how good they are.
static func snap(st: PackedFloat64Array, used: Array, who: Array, news: Array, gen: int, play := 0) -> PackedByteArray:
	var p := StreamPeerBuffer.new()
	p.put_u8(SNAP)
	p.put_u8(gen & 255)
	put_who(p, who)
	p.put_u8(play)
	for i in 4:
		put_inp(p, used[i])
	put_changes(p, news)
	put_floats(p, st)
	return p.data_array

## Who changed their input, and when. Everybody plays the same match from that. `check`: Roll.check() of an older tick, now and then.
static func news(tick: int, ph: int, who: Array, list: Array, gen: int, check := PackedByteArray()) -> PackedByteArray:
	var p := StreamPeerBuffer.new()
	p.put_u8(NEWS)
	p.put_u8(gen & 255)
	put_who(p, who)
	p.put_u32(tick)
	p.put_u8(ph)
	put_changes(p, list)
	p.put_data(check)
	return p.data_array

## [slot, ticks after the base, input]
static func put_changes(p: StreamPeerBuffer, list: Array) -> void:
	p.put_u8(list.size())
	for e in list:
		p.put_u8(e[0] << 6 | e[1])
		put_inp(p, e[2])

## Null if the packet was cut short.
static func get_changes(p: StreamPeerBuffer) -> Variant:
	if p.get_available_bytes() < 1:
		return null
	var n := p.get_u8()
	if p.get_available_bytes() < n * 7:
		return null
	var r := []
	for i in n:
		var k := p.get_u8()
		r.append([k >> 6, k & 63, get_inp(p)])
	return r

static func json(d: Dictionary) -> PackedByteArray:
	var b := PackedByteArray([JSON_MSG])
	b.append_array(JSON.stringify(d).to_utf8_buffer())
	return b

static func open(b: PackedByteArray) -> StreamPeerBuffer:
	var p := StreamPeerBuffer.new()
	p.data_array = b
	p.seek(1)
	return p
