class_name Inp
## One player's input for one tick, packed into 48 bits: move x/z, aim x (world) / depth, buttons.

const FLAT := 1
const TOP := 2
const SLICE := 4
const LOB := 8
const SHOT := 15
const TOUCH := 16
const DASH := 32
const EMOTE := 0x1C0       # 3 bits, 1..7

static func pack(move: Vector2, aim: Vector2, btn: int) -> int:
	var m := move.limit_length(1.0)
	return (roundi(m.x * 100.0) + 128) | (roundi(m.y * 100.0) + 128) << 8 \
		| (roundi(clampf(aim.x, -1, 1) * 100.0) + 128) << 16 | (roundi(clampf(aim.y, 0, 1) * 200.0)) << 24 | (btn & 0xFFFF) << 32

static func move(i: int) -> Vector2:
	return Vector2(((i & 255) - 128) * 0.01, ((i >> 8 & 255) - 128) * 0.01).limit_length(1.0)

static func aim(i: int) -> Vector2:
	return Vector2(clampf(((i >> 16 & 255) - 128) * 0.01, -1, 1), (i >> 24 & 255) * 0.005)

static func btn(i: int) -> int:
	return i >> 32 & 0xFFFF

static func none() -> int:
	return pack(Vector2.ZERO, Vector2(0, 0.7), 0)
