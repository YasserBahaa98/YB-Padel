extends SceneTree
func _initialize() -> void:
	var S = load("res://tests/t_shots.gd")
	for tx in [1.0, 1.8, 2.6, 3.4]:
		for tz in [3.0, 4.0, 5.0]:
			for fx in [-3.0, -1.0]:
				for pc in [18.0, 24.0]:
					var r = S.scenario(S.BASE.merged({"wait": "exit", "btn": Inp.TOP, "from": Vector3(fx, 2.8, -2.6), "fk": T.K.KICK, "to": Vector3(tx, 0, tz), "pace": pc, "clr": 0.1, "top": 10.0, "kick": 0.4,
					"at": Vector3(3.2, 0, 5.5), "run": [Vector3(4.4, 0, 1.4), Vector3(5.6, 0, 1.4), Vector3(7.6, 0, 5.0)]}, true))
					if r.x == 1:
						var ex = {}; var land = {}
						for e in r.events:
							if e.type == "exit": ex = e
							if e.type == "ball" and ex and land.is_empty(): land = e
						print([tx,tz,fx,pc], " exit t", ex.tick, " ", ex.p, " land t", land.get("tick"), " ", land.get("p"), " me ", r.m.pl[0].p, " hit ", r.hit.get("kind"), " ", r.point.get("why"), " tm ", r.point.get("team"))
	quit()
