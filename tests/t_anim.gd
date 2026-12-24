extends RefCounted
## Animation checks without a renderer: the racket meets the ball at contact, and nothing teleports between frames.
var h

func _swing(f: Fruit, contact: Vector3, over: bool, charge: float, btn: int, side: int, reach := 0.0) -> Dictionary:
	var d := Fruit.still(Vector3.ZERO, 0.0)
	d.live = true
	d.look = Vector3(0, 1, 5)
	var worst := 0.0
	var worst_foot := 0.0
	var gap := 9.0
	var early := 0.0
	var prev := Vector3.ZERO
	var pf := [Vector3.ZERO, Vector3.ZERO]
	d.side = side; d.over = over; d.contact = contact; d.btn = btn; d.reach = reach
	var start := Vector3.ZERO
	for k in 90:
		if k < 20: d.st = Pl.IDLE; d.t = k; d.hit_in = 99.0
		elif k < 45: d.st = Pl.CHARGE; d.t = k - 20; d.charge = charge * minf(1.0, (k - 20) / 22.0)
		elif k < 54: d.st = Pl.SWING; d.t = k - 45; d.hit_in = 54.0 - k; d.charge = charge
		elif k < 71: d.st = Pl.RECOVER; d.t = k - 54; d.hit_in = 54.0 - k
		else: d.st = Pl.IDLE; d.t = k - 71; d.hit_in = 99.0
		f.drive(d, 1.0 / 60)
		if k == 45: start = f.racket_pos
		if k == 49: early = f.racket_pos.distance_to(start)
		if k > 1:
			worst = maxf(worst, Vector3(f._g["handR"].origin).distance_to(prev))
			for i in 2:
				worst_foot = maxf(worst_foot, Vector3(f._g["footL" if i == 0 else "footR"].origin).distance_to(pf[i]))
		prev = f._g["handR"].origin
		pf = [f._g["footL"].origin, f._g["footR"].origin]
		if k == 54: gap = f.racket_pos.distance_to(contact)
	return {"gap": gap, "worst": worst, "foot": worst_foot, "early": early}

func test_racket_meets_ball() -> void:
	for ch in [0, 1, 4]:
		var f := Fruit.make(ch)
		h.root.add_child(f)
		for e: Array in [["forehand", Vector3(-0.72, 0.9, 0.42), false, 1.0, Inp.TOP, 1, 0.0], ["backhand", Vector3(0.72, 0.9, 0.42), false, 1.0, Inp.SLICE, -1, 0.0], ["block", Vector3(-0.6, 1.2, 0.5), false, 0.0, Inp.FLAT, 1, 0.0],
				["low", Vector3(-0.7, 0.4, 0.5), false, 0.6, Inp.LOB, 1, 0.0], ["stretch", Vector3(-1.35, 0.7, 0.5), false, 0.5, Inp.FLAT, 1, 0.8], ["smash", Vector3(-0.28, 2.7, 0.3), true, 1.0, Inp.FLAT, 1, 0.0], ["bandeja", Vector3(-0.28, 2.2, 0.3), true, 0.3, Inp.SLICE, 1, 0.0]]:
			var r := _swing(f, e[1], e[2], e[3], e[4], e[5], e[6])
			h.ok(r.gap < 0.13, "%s: racket %.2f m from the ball at contact" % [e[0], r.gap])
			h.ok(r.worst < 0.45, "%s: hand jumps %.2f m in one frame" % [e[0], r.worst])
			h.ok(r.foot < 0.22, "%s: foot jumps %.2f m in one frame" % [e[0], r.foot])
			h.ok(r.early > 0.05, "%s: racket must react within four frames of letting go, moved %.2f m" % [e[0], r.early])
		f.free()

## While shuffling slowly, the planted foot must not skate.
func test_feet_hold_the_ground() -> void:
	var f := Fruit.make(0)
	h.root.add_child(f)
	var d := Fruit.still(Vector3.ZERO, 0.0)
	var prev := [Vector3.ZERO, Vector3.ZERO]
	var slid := 0.0
	var steps := [0]
	f.step_cb = func(_p: Vector3, _s: float) -> void: steps[0] += 1
	for k in 180:
		d.vel = Vector3(1.0, 0, 0)
		d.pos += d.vel / 60.0
		f.drive(d, 1.0 / 60)
		var still := 9.0
		for i in 2:
			var w: Vector3 = f.transform * (Vector3(f._g["footL" if i == 0 else "footR"].origin) * Fruit.SCALE)
			w.y = 0.0
			still = minf(still, w.distance_to(prev[i]))
			prev[i] = w
		if k > 20:
			slid = maxf(slid, still)
	h.ok(slid < 0.015, "one foot is always planted (slid %.3f m)" % slid)
	h.ok(steps[0] >= 6, "took %d steps over three metres" % steps[0])
	f.free()
