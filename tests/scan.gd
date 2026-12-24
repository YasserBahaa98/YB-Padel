extends SceneTree
## Tuning aid: which smash aims go x3 / x4?
func _initialize() -> void:
	var S = load("res://tests/t_shots.gd")
	for btn in [Inp.FLAT, Inp.TOP]:
		for at in [2.0, 2.6, 3.6, 5.0]:
			print("btn ", btn, " contact z ", at)
			for az in [0.26, 0.33, 0.4, 0.5, 0.7]:
				var l := ""
				for ax in [0.0, 0.3, 0.6, 0.85, 1.0]:
					var r = S.scenario(S.OVERH.merged({"btn": btn, "aim": Vector2(ax, az), "at": Vector3(0, 0, at), "to": Vector3(0.3, 0, at + 1.8)}, true))
					l += "  %s %s" % [r.x, MatchSim.WHY_TXT[r.point.why].left(10) if r.point else "-"]
					if ax == 0.0 and r.hit: l += "(%.1f m/s y%.1f)" % [r.hit.power, r.hit.p.y]
				print("  az ", az, l)
	quit()
