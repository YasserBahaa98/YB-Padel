class_name Wire
## Compact binary messages. First byte is the type.

enum { INPUT = 1, SNAP = 2, JSON_MSG = 3, NEWS = 4 }

## Small whole numbers take one byte, everything else a marker plus float32.
static func put_floats(p: StreamPeerBuffer, a: PackedFloat64Array) -> void:
	for f in a:
		if f == int(f) and f >= -120.0 and f <= 120.0:
			p.put_8(int(f))
		else:
			p.put_8(127)
			p.put_float(f)

## Empty if the packet was cut short.
static func get_floats(p: StreamPeerBuffer, n: int) -> PackedFloat64Array:
	var a := PackedFloat64Array()
	a.resize(n)
	for i in n:
		if p.get_available_bytes() < 1:
			return PackedFloat64Array()
		var b := p.get_8()
		if b == 127 and p.get_available_bytes() < 4:
			return PackedFloat64Array()
		a[i] = p.get_float() if b == 127 else float(b)
	return a

static func put_inp(p: StreamPeerBuffer, v: int) -> void:
	p.put_u32(v & 0xFFFFFFFF)
	p.put_u16(v >> 32 & 0xFFFF)

static func get_inp(p: StreamPeerBuffer) -> int:
	var a := p.get_u32()
	return a | p.get_u16() << 32

static func inputs(tick: int, list: Array, time_ms: int, rtt: int) -> PackedByteArray:
	var p := StreamPeerBuffer.new()
	p.put_u8(INPUT)
	p.put_u32(tick)
	p.put_u32(time_ms)
	p.put_u16(clampi(rtt, 0, 9999))
	p.put_u8(list.size())
	for v in list:
		put_inp(p, v)
	return p.data_array

## The whole state, for everybody at once. `who`: [id, margin, echo] of each receiver. `used`: the inputs of this tick.
static func snap(st: PackedFloat64Array, used: Array, who: Array, news: Array, gen: int) -> PackedByteArray:
	var p := StreamPeerBuffer.new()
	p.put_u8(SNAP)
	p.put_u8(gen & 255)
	p.put_u8(who.size())
	for w in who:
		p.put_u8(w[0])
		p.put_8(clampi(w[1], -100, 100))
		p.put_u32(w[2])
	for i in 4:
		put_inp(p, used[i])
	put_changes(p, news)
	put_floats(p, st)
	return p.data_array

## Only who changed their input, and when: a few bytes that must not wait for the next snapshot.
static func news(tick: int, list: Array, gen: int) -> PackedByteArray:
	var p := StreamPeerBuffer.new()
	p.put_u8(NEWS)
	p.put_u8(gen & 255)
	p.put_u32(tick)
	put_changes(p, list)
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
