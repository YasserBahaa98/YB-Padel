class_name Wire
## Compact binary messages. First byte is the type.

enum { INPUT = 1, SNAP = 2, JSON_MSG = 3 }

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

static func snap(st: PackedFloat64Array, used: Array, margin: int, echo: int, gen: int) -> PackedByteArray:
	var p := StreamPeerBuffer.new()
	p.put_u8(SNAP)
	p.put_u8(gen & 255)
	p.put_8(clampi(margin, -100, 100))
	p.put_u32(echo)
	for i in 4:
		put_inp(p, used[i])
	put_floats(p, st)
	return p.data_array

static func json(d: Dictionary) -> PackedByteArray:
	var b := PackedByteArray([JSON_MSG])
	b.append_array(JSON.stringify(d).to_utf8_buffer())
	return b

static func open(b: PackedByteArray) -> StreamPeerBuffer:
	var p := StreamPeerBuffer.new()
	p.data_array = b
	p.seek(1)
	return p
