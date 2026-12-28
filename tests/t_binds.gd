extends RefCounted
## Changed controls: what is as delivered, how a button changes places, and that it survives the settings file.
var h

func _eq(a: Variant, b: Variant, what: String) -> void:
	h.ok(a == b, "%s: %s, not %s" % [what, a, b])

func test_binds() -> void:
	Opt.path = "user://test_binds.cfg"
	Binds.reset()
	var as_was := {"up": "W", "down": "S", "left": "A", "right": "D", "flat": "Left click", "slice": "Right click",
		"top": "E or Mouse side", "lob": "Space", "touch": "Ctrl or Q", "dash": "Shift", "cam": "C"}
	for id: String in as_was:
		_eq(Binds.all(id, false), as_was[id], id + " as delivered")
	_eq([Binds.of("flat", true)[0], Binds.of("slice", true)[0], Binds.of("top", true)[0], Binds.of("lob", true)[0]], [JOY_BUTTON_X, JOY_BUTTON_B, JOY_BUTTON_A, JOY_BUTTON_Y], "pad as delivered")
	_eq(Binds.of("up", true), [], "the stick moves")
	Binds.put("lob", 0, false, KEY_E)                 # taken by the kick smash: they change places
	_eq([Binds.text("lob", false), Binds.text("top", false)], ["E", "Space"], "swapped")
	Binds.put("flat", 0, true, JOY_BUTTON_Y)
	_eq([Binds.text("flat", true), Binds.text("lob", true)], ["Y", "X"], "pad swapped")
	Opt.save_all()
	Binds.reset()
	Opt.load_all()
	_eq([Binds.text("lob", false), Binds.text("flat", true)], ["E", "Y"], "saved")
	Opt.bind_keys = {"lob": "nonsense", "top": [1], "dash": ["a", "b"]}
	_eq([Binds.text("lob", false), Binds.text("top", false), Binds.text("dash", false)], ["Space", "E", "Shift"], "a damaged file changes nothing")
	Binds.reset()
	DirAccess.remove_absolute(Opt.path)
