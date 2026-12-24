extends SceneTree
## Headless tests. godot --headless -s tests/run.gd -- [filter ...]   (no filter = everything)

var fails := 0
var checks := 0

func _initialize() -> void:
	var filters := OS.get_cmdline_user_args()
	var t0 := Time.get_ticks_msec()
	var ran := 0
	for f in DirAccess.get_files_at("res://tests"):
		if not f.begins_with("t_") or not f.ends_with(".gd"):
			continue
		var s: Object = load("res://tests/" + f).new()
		s.set("h", self)
		for m in s.get_method_list():
			var n: String = m.name
			if not n.begins_with("test_"):
				continue
			var full := f.trim_prefix("t_").trim_suffix(".gd") + "." + n.trim_prefix("test_")
			var want := filters.is_empty()
			for q in filters:
				want = want or full.contains(q)
			if not want:
				continue
			var a := fails
			var t := Time.get_ticks_msec()
			await s.call(n)
			ran += 1
			print("%s %s (%d ms)" % ["ok  " if fails == a else "FAIL", full, Time.get_ticks_msec() - t])
	print("%d tests, %d checks, %d failures, %.1f s" % [ran, checks, fails, (Time.get_ticks_msec() - t0) / 1000.0])
	quit(1 if fails or ran == 0 else 0)

func ok(c: bool, msg: String) -> void:
	checks += 1
	if not c:
		fails += 1
		print("    x ", msg)
