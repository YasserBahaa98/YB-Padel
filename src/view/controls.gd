class_name Controls extends Node
## Keyboard + mouse and gamepad, whichever was touched last. Produces the packed input for the local player.

var side := 1.0                 # +1 camera on +z, -1 on -z
var cam: Camera3D
var pad := false
var enabled := true
var to_net := false             # outside with a clear way to the net: the stick reaches down to it
var aim := Vector2(0, 0.7)      # world x (-1..1), depth (0..1)
var _emote := 0
var _emote_hold := 0

func _input(e: InputEvent) -> void:
	if e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf(e.axis_value) > 0.4):
		pad = true
	elif e is InputEventKey or e is InputEventMouseButton or (e is InputEventMouseMotion and e.relative.length() > 2.0):
		pad = false
	if e is InputEventKey and e.pressed and not e.echo and e.keycode >= KEY_1 and e.keycode <= KEY_7:
		emote(e.keycode - KEY_0)
	if e is InputEventJoypadButton and e.pressed:
		var i := [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT].find(e.button_index)
		if i >= 0:
			emote([1, 2, 4, 5][i])

func emote(id: int) -> void:
	_emote = id
	_emote_hold = 6

func _k(k: Key) -> bool:
	return Input.is_physical_key_pressed(k)

## Mouse to court. Also called for every drawn frame, so the target follows the hand and not the match clock.
func point() -> void:
	if pad or cam == null or not enabled:
		return
	var m := cam.get_viewport().get_mouse_position()
	var o := cam.project_ray_origin(m)
	var d := cam.project_ray_normal(m)
	var hit := o + d * 60.0
	if d.y < -0.001:
		hit = o + d * (-o.y / d.y)
	aim = Vector2(clampf(hit.x / (T.half_w * 0.93), -1, 1), clampf(-hit.z * side / T.HALF_L, 0.0, 1.0))

func sample() -> int:
	if not enabled:
		return Inp.pack(Vector2.ZERO, aim, 0)
	var mv := Vector2.ZERO
	var b := 0
	if pad:
		var j := 0
		var pads := Input.get_connected_joypads()
		if pads.size() > 0:
			j = pads[0]
		mv = Vector2(Input.get_joy_axis(j, JOY_AXIS_LEFT_X), Input.get_joy_axis(j, JOY_AXIS_LEFT_Y))
		mv = mv * smoothstep(0.15, 0.35, mv.length()) if mv.length() > 0.15 else Vector2.ZERO
		var rs := Vector2(Input.get_joy_axis(j, JOY_AXIS_RIGHT_X), Input.get_joy_axis(j, JOY_AXIS_RIGHT_Y))
		var src := rs * 1.05 if rs.length() > 0.25 else mv * 0.85
		aim = aim.lerp(Vector2(clampf(src.x, -1, 1) * side, clampf(0.68 - src.y * (0.7 if to_net and src.y > 0.0 else 0.34), 0.0 if to_net else 0.15, 0.96)), 0.35)
		if Input.is_joy_button_pressed(j, JOY_BUTTON_X): b |= Inp.FLAT
		if Input.is_joy_button_pressed(j, JOY_BUTTON_A): b |= Inp.TOP
		if Input.is_joy_button_pressed(j, JOY_BUTTON_B): b |= Inp.SLICE
		if Input.is_joy_button_pressed(j, JOY_BUTTON_Y): b |= Inp.LOB
		if Input.is_joy_button_pressed(j, JOY_BUTTON_LEFT_SHOULDER) or Input.get_joy_axis(j, JOY_AXIS_TRIGGER_LEFT) > 0.4: b |= Inp.TOUCH
		if Input.is_joy_button_pressed(j, JOY_BUTTON_RIGHT_SHOULDER) or Input.get_joy_axis(j, JOY_AXIS_TRIGGER_RIGHT) > 0.4: b |= Inp.DASH
	else:
		mv = Vector2(float(_k(KEY_D)) - float(_k(KEY_A)), float(_k(KEY_S)) - float(_k(KEY_W)))
		point()
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): b |= Inp.FLAT
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT): b |= Inp.SLICE
		if _k(KEY_E) or Input.is_mouse_button_pressed(MOUSE_BUTTON_XBUTTON1) or Input.is_mouse_button_pressed(MOUSE_BUTTON_XBUTTON2): b |= Inp.TOP
		if _k(KEY_SPACE): b |= Inp.LOB
		if _k(KEY_Q) or _k(KEY_CTRL): b |= Inp.TOUCH
		if _k(KEY_SHIFT): b |= Inp.DASH
	if _emote_hold > 0:
		_emote_hold -= 1
		b |= _emote << 6
	return Inp.pack(Vector2(mv.x, mv.y) * side, aim, b)
