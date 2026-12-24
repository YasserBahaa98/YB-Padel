extends RefCounted
var h

func _drop(b: Ball, n: int) -> Array:
	var evs := []
	for i in n:
		var e := b.step(1.0 / 120.0)
		if e:
			evs.append([e, b.p, b.v])
	return evs

func test_bounce_height() -> void:
	var b := Ball.new()
	b.p = Vector3(1, 2.54, 3)       # ITF drop test: 2.54 m must rebound 1.35-1.47 m
	_drop(b, 87)
	var top := 0.0
	for i in 80:
		b.step(1.0 / 120.0)
		top = maxf(top, b.p.y)
	h.ok(top > 1.2 and top < 1.55, "rebound %.2f" % top)

func test_solver_hits_target() -> void:
	for tz in [-2.0, -5.0, -9.4]:
		for tx in [-4.0, 0.0, 4.5]:
			for spin in [-10.0, 0.0, 12.0]:
				var b := Ball.new()
				b.p = Vector3(-1, 0.8, 7)
				var r := Shots.solve(b.p, Vector3(tx, T.R, tz), spin, 0.0, 16.0, 0.2)
				b.v = r[0]; b.s = r[1]
				var e := _drop(b, 400)
				h.ok(e.size() > 0 and e[0][0] == Ball.FLOOR and (e[0][1] - Vector3(tx, T.R, tz)).length() < 0.35, "target %s,%s spin %s got %s" % [tx, tz, spin, e.slice(0, 1)])

func test_spin_changes_bounce_and_glass() -> void:
	var up := []
	for spin in [-10.0, 0.0, 10.0]:
		var b := Ball.new()
		b.p = Vector3(0, 1, 5)
		var r := Shots.solve(b.p, Vector3(0, T.R, -7), spin, 0.0, 15.0, 0.2)
		b.v = r[0]; b.s = r[1]
		var e := _drop(b, 300)
		var g := []
		for x in e:
			if x[0] == Ball.GLASS and g.is_empty():
				g = x
		up.append([e[0][2].y, g[1].y if g else -1.0, g[2].y if g else -9.0])
	h.ok(up[2][0] > up[0][0] + 0.3, "topspin should kick higher than slice: %s" % [up])
	h.ok(up[2][2] > up[0][2], "topspin climbs off the glass, slice drops: %s" % [up])

func test_walls_contain_and_doors_open() -> void:
	var b := Ball.new()
	b.p = Vector3(0, 1, 5); b.v = Vector3(20, 1, 0)
	var e := _drop(b, 60)
	h.ok(e[0][0] == Ball.MESH and absf(b.p.x) < 5.0, "side mesh stops the ball")
	b.p = Vector3(0, 1, 1); b.v = Vector3(20, 1, 0)
	e = _drop(b, 40)
	h.ok(e[0][0] == Ball.EXIT, "ball leaves through the door")
	b.p = Vector3(0, 3.6, 7); b.v = Vector3(0, 3, 15)
	e = _drop(b, 40)
	h.ok(e[0][0] in [Ball.MESH, Ball.EXIT], "upper back wall is mesh")
	b.p = Vector3(0, 0.4, 2); b.v = Vector3(0, 1, -12)
	e = _drop(b, 60)
	h.ok(e[0][0] == Ball.NET, "net stops a low ball")
