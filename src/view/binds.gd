class_name Binds
## Which keys, mouse buttons and gamepad buttons do what. Saved with the settings, only what was changed from below.
## Keyboard and mouse: a physical keycode, minus a mouse button, or SIDE. Gamepad: a button, or LT / RT. 0 is nothing.

const SIDE := -100                 # either side button of the mouse
const LT := 100
const RT := 101
## id: [name, key, other key, button, other button]
const ACTIONS := {
	"up": ["Move up", KEY_W, 0], "down": ["Move down", KEY_S, 0], "left": ["Move left", KEY_A, 0], "right": ["Move right", KEY_D, 0],
	"flat": ["Flat", -MOUSE_BUTTON_LEFT, 0, JOY_BUTTON_X, -1],
	"slice": ["Slice / bandeja / vibora", -MOUSE_BUTTON_RIGHT, 0, JOY_BUTTON_B, -1],
	"top": ["Kick smash", KEY_E, SIDE, JOY_BUTTON_A, -1],
	"lob": ["Lob", KEY_SPACE, 0, JOY_BUTTON_Y, -1],
	"touch": ["Touch (with flat or slice)", KEY_CTRL, KEY_Q, JOY_BUTTON_LEFT_SHOULDER, LT],
	"dash": ["Dash", KEY_SHIFT, 0, JOY_BUTTON_RIGHT_SHOULDER, RT],
	"cam": ["Camera", KEY_C, 0, JOY_BUTTON_RIGHT_STICK, -1],
}
## The menu, emotes, seats and the tutorial's own keys.
const TAKEN_KEYS := [KEY_ESCAPE, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_H, KEY_N, KEY_P, KEY_R]
const TAKEN_BUTTONS := [JOY_BUTTON_BACK, JOY_BUTTON_GUIDE, JOY_BUTTON_START, JOY_BUTTON_LEFT_STICK, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]
const MOUSE_NAMES := {-MOUSE_BUTTON_LEFT: "Left click", -MOUSE_BUTTON_RIGHT: "Right click", -MOUSE_BUTTON_MIDDLE: "Middle click", SIDE: "Mouse side"}
const PAD_NAMES := {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y", JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_RIGHT_STICK: "R3", LT: "LT", RT: "RT"}

static var rev := 0                # goes up with every change, so that whatever shows a key can redraw it

## The two codes of an action on the keyboard and mouse (pad false) or the gamepad. Empty for what has none there.
static func of(id: String, pad: bool) -> Array:
	var d: Array = ACTIONS[id].slice(3 if pad else 1, 5 if pad else 3)
	var v: Variant = (Opt.bind_pads if pad else Opt.bind_keys).get(id)
	if d.size() == 2 and v is Array and v.size() == 2 and v[0] is int and v[1] is int:
		return v.duplicate()
	return d

## Puts `code` in one of the two places of an action. Whoever had it gets what was there before.
static func put(id: String, slot: int, pad: bool, code: int) -> void:
	var store: Dictionary = Opt.bind_pads if pad else Opt.bind_keys
	var mine := of(id, pad)
	var was: int = mine[slot]
	for other: String in ACTIONS:
		var v := of(other, pad)
		var i := v.find(code)
		if i >= 0:
			v[i] = was
			store[other] = v
	mine = of(id, pad)
	mine[slot] = code
	store[id] = mine
	rev += 1

static func reset() -> void:
	Opt.bind_keys = {}
	Opt.bind_pads = {}
	rev += 1

static func name_of(code: int, pad: bool) -> String:
	if code == 0 and not pad or code < 0 and pad:
		return "-"
	if pad:
		return PAD_NAMES.get(code, "Button %d" % code)
	if code < 0:
		return MOUSE_NAMES.get(code, "Mouse %d" % -code)
	var k := code as Key
	if DisplayServer.get_name() != "headless":      # as printed on this keyboard
		k = DisplayServer.keyboard_get_keycode_from_physical(k)
	return OS.get_keycode_string(k)

## What to call the button for an action in a line of text.
static func text(id: String, pad: bool) -> String:
	var v := of(id, pad)
	return name_of(v[0] if v[0] != (-1 if pad else 0) else v[1], pad)

## "E or Mouse side"
static func all(id: String, pad: bool) -> String:
	var names := of(id, pad).filter(func(c: int) -> bool: return c != (-1 if pad else 0)).map(func(c: int) -> String: return name_of(c, pad))
	return " or ".join(PackedStringArray(names)) if not names.is_empty() else "-"

## "W A S D"
static func move_text() -> String:
	var n := PackedStringArray()
	for id: String in ["up", "left", "down", "right"]:
		n.append(text(id, false))
	return " ".join(n)

static func down(id: String, pad: bool, joy := 0) -> bool:
	for c: int in of(id, pad):
		if pad:
			if c == LT and Input.get_joy_axis(joy, JOY_AXIS_TRIGGER_LEFT) > 0.4 or c == RT and Input.get_joy_axis(joy, JOY_AXIS_TRIGGER_RIGHT) > 0.4:
				return true
			if c >= 0 and c < LT and Input.is_joy_button_pressed(joy, c as JoyButton):
				return true
		elif c == SIDE:
			if Input.is_mouse_button_pressed(MOUSE_BUTTON_XBUTTON1) or Input.is_mouse_button_pressed(MOUSE_BUTTON_XBUTTON2):
				return true
		elif c < 0:
			if Input.is_mouse_button_pressed(-c as MouseButton):
				return true
		elif c > 0 and Input.is_physical_key_pressed(c as Key):
			return true
	return false

## The code of a press, as it is stored; nothing (0 or -1) for what is not one.
static func code_of(e: InputEvent) -> int:
	if e is InputEventKey and e.pressed and not e.echo:
		return e.physical_keycode
	if e is InputEventMouseButton and e.pressed and e.button_index not in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
		return SIDE if e.button_index in [MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2] else -e.button_index
	return 0

static func button_of(e: InputEvent) -> int:
	if e is InputEventJoypadButton and e.pressed:
		return e.button_index
	if e is InputEventJoypadMotion and e.axis_value > 0.6 and e.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		return LT if e.axis == JOY_AXIS_TRIGGER_LEFT else RT
	return -1

## Is this event a press of that action?
static func pressed(e: InputEvent, id: String) -> bool:
	var k := code_of(e)
	var b := button_of(e)
	return k != 0 and k in of(id, false) or b >= 0 and b in of(id, true)
