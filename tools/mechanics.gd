extends SceneTree
## Writes "build/Hidden mechanics.html": every rule the players do not see, for the owner. godot --headless -s tools/mechanics.gd
## Every number is read from the tuning or measured by striking a ball, never typed, so a build cannot leave the page behind.

var cards := []

func _init() -> void:
	_quality(); _speeds(); _blocks(); _kick(); _net(); _defence(); _chance(); _rest()
	var html := FileAccess.get_file_as_string("res://tools/mechanics.html")
	assert("/*DATA*/" in html)
	var data := {"version": FileAccess.get_file_as_string("res://src/net/net.gd").get_slice("const VERSION := ", 1).get_slice("\n", 0).to_int(), "date": Time.get_date_string_from_system(), "cards": cards}
	DirAccess.make_dir_recursive_absolute("res://build")
	var f := FileAccess.open("res://build/Hidden mechanics.html", FileAccess.WRITE)
	f.store_string(html.replace("/*DATA*/", JSON.stringify(data).replace("</", "<\\/")))
	f.close()
	print("hidden mechanics: %d cards" % cards.size())
	quit()

## see: what a player is told about it: "no", "partly" or "yes".
func card(sec: String, title: String, see: String, text: String, show: Array) -> void:
	cards.append({"sec": sec, "title": title, "see": see, "text": text, "show": show})

static func pc(x: float) -> String: return "%d%%" % roundi(x * 100.0)
static func s(ticks: float) -> String: return "%.2f s" % (ticks * T.DT)
static func m(x: float) -> String: return ("%.2f m" % x) if absf(x * 10.0 - roundf(x * 10.0)) > 0.01 else "%.1f m" % x
static func kmh(x: float) -> String: return "%d km/h" % roundi(x * 3.6)

static func facts(rows: Array) -> Dictionary: return {"as": "facts", "rows": rows}

## A ball struck by the player at the near end.
static func hit(p: Vector3, b: int, charge: float, aim: Vector2, bounced := 1, glass := false, grade := -1.0) -> MatchSim:
	var g := MatchSim.new()
	g.replays = false
	g.ph = MatchSim.Ph.RALLY; g.last_team = 1; g.last_slot = 2; g.last_kind = T.K.FLAT; g.rally = 4; g.crossed = true
	g.bounces = bounced; g.walled = glass; g.machine = grade
	while absf(Ball._h(g.tick * 11, g.rally + 3) - 0.5) > 0.02: g.tick += 1      # the average drift
	g.ball.p = p; g.ball.v = Vector3(0, -1, 6)
	var q := g.pl[0]
	q.p = Vector3(p.x - 0.7, 0, p.z + 0.4); q.charge = charge; q.last_q = 1.0; q.ax = aim.x; q.az = aim.y; q.b = b; q.over = p.y > T.OVER_MIN
	g._hit(0)
	return g

const LOADS := [0.0, 0.25, 0.5, 0.75, 1.0]
const HIGH := Vector3(0.3, 2.7, 3.0)

func _quality() -> void:
	var feet := [["Perfect spot", 1.0], ["A small step off", 0.8], ["Bad spot", T.FOOT_OK], ["Full stretch", 0.0]]
	card("Your shot", "Quality of a shot", "partly", "Preparation counts most, then your feet. Timing hardly matters on a normal ball. Every other card builds on this number.",
		[{"as": "heat", "unit": "%", "corner": "Feet", "over": "Preparation (the arc)", "cols": LOADS.map(pc), "rows": feet.map(func(f: Array) -> Dictionary: return {"name": f[0], "v": LOADS.map(func(c: float) -> int: return roundi(MatchSim.quality(c, f[1]) * 100.0))})}])
	card("Your shot", "Filling the arc", "partly", "The clock starts when the other side hits the ball. The arc fills a little faster at the start than at the end.", [facts([
		["Full arc, normal ball", s(T.CHARGE_T)], ["Full arc in a quick exchange at the net", "from " + s(T.QUICK_T)],
		["Dashing while you hold", "-" + pc(T.DASH_COST) + " of the arc"], ["Running speed while you hold", pc(T.CHARGE_SLOW)],
		["A shorter press than this is only a tap", s(T.TAP)]])])
	card("Your shot", "When to let go", "partly", "On a normal ball there is a wide window. Only smashes, viboras and the jump want an exact moment.", [facts([
		["No loss at all", "up to %s before the hit" % s(T.OPEN)], ["Very early", "down to %s of the quality" % pc(T.EDGE)], ["Earlier than this", "%s: a miss" % s(T.EARLY)]])])
	card("Your shot", "Extra presses", "no", "Every extra press less than %s after the last one spoils the next shot and makes a miss last longer." % s(T.MASH_T), [
		{"as": "bars", "unit": "%", "max": 100, "rows": [0, 1, 2, 3, 4].map(func(n: int) -> Array: return ["%s: quality left" % ["One press", "1 extra", "2 extra", "3 extra", "4 extra"][n], roundi(maxf(0.4, 1.0 - T.MASH * n) * 100.0)])},
		facts([["Time lost by a missed swing", s(T.MISS_REC)], ["More for every extra press", "+" + s(T.MASH_REC)], ["Against a smash", "each one also takes a frame off the moment"]])])
	card("Your shot", "Ready again", "no", "How long until you can start the next swing.", [
		{"as": "bars", "unit": " s", "max": 0.7, "rows": [["After a tap", snappedf(4 * T.DT, 0.01)], ["After a normal shot", snappedf(T.RECOVER * T.DT, 0.01)], ["After a high ball", snappedf(T.RECOVER_BIG * T.DT, 0.01)], ["After a miss", snappedf(T.MISS_REC * T.DT, 0.01)], ["After a jump", snappedf(T.JUMP_REC * T.DT, 0.01)]]}])
	card("Your shot", "Running", "no", "", [facts([
		["Top speed", kmh(T.SPEED)], ["Alone on the full court", kmh(T.SPEED_1V1)], ["Backing away from the net", pc(T.BACKPEDAL) + " of it"],
		["Standing still as they hit", "+%s for %s" % [pc(T.SPLIT_BOOST - 1.0), s(T.SPLIT_T)]], ["Chasing a ball that has left the court", "+" + pc(T.ADRENALINE - 1.0)],
		["Next dash", "after " + s(T.DASH_CD)]])])

func _speeds() -> void:
	var rows := []
	for x: Array in [["Flat smash", HIGH, Inp.FLAT, Vector2(0.1, 0.8), 0, false], ["Kick smash", HIGH, Inp.TOP, Vector2(0.1, 0.6), 0, false],
			["Bandeja, vibora from %s" % pc(T.VIBORA_FROM), HIGH, Inp.SLICE, Vector2(0.3, 0.8), 0, false], ["Bajada", Vector3(0.7, 2.1, 8.0), Inp.FLAT, Vector2(0.1, 0.8), 1, true],
			["Volley (a tap without)", Vector3(0.7, 1.25, 2.7), Inp.FLAT, Vector2(0.1, 0.8), 0, false], ["Drive", Vector3(0.7, 0.9, 8.5), Inp.FLAT, Vector2(0.1, 0.8), 1, false],
			["Slice", Vector3(0.7, 0.9, 8.5), Inp.SLICE, Vector2(0.1, 0.8), 1, false], ["Lob", Vector3(0.7, 0.9, 8.5), Inp.LOB, Vector2(0.1, 0.8), 1, false],
			["Chiquita", Vector3(0.7, 0.9, 8.5), Inp.FLAT | Inp.TOUCH, Vector2(0.1, 0.35), 1, false], ["Drop shot", Vector3(0.7, 0.9, 5.5), Inp.SLICE | Inp.TOUCH, Vector2(0.1, 0.2), 1, false]]:
		rows.append({"name": x[0], "v": LOADS.map(func(c: float) -> int: return roundi(hit(x[1], x[2], c, x[3], x[4], x[5]).ball.v.length() * 3.6))})
	card("Speeds", "Speed of every shot", "partly", "km/h as it leaves the racket, from a typical spot with perfect feet. Nothing ever flies faster than %s." % kmh(T.TOP),
		[{"as": "heat", "unit": "", "corner": "Shot", "over": "Preparation (the arc)", "cols": LOADS.map(pc), "rows": rows}])
	var tops := []
	for c: float in LOADS:
		var ys := []
		for z: float in [1.5, 2.5, 3.5, 5.0]:
			for az: float in [0.3, 0.45, 0.6, 0.75, 0.9]:
				var g := hit(Vector3(0.2, 2.7, z), Inp.FLAT, c, Vector2(0.1, az), 0)
				if g.last_kind != T.K.SMASH: continue
				Shots.back(g.ball.p, g.ball.v, g.ball.s, g.ball.kick)
				ys.append(Shots.top)
		ys.sort()
		tops.append([pc(c), snappedf(ys[ys.size() / 2], 0.1)])
	card("Speeds", "How high a flat smash bounces", "no", "The typical height after the bounce, by preparation. It can come back over the net, but never more than %s above it." % m(T.FLAT_OVER),
		[{"as": "bars", "unit": " m", "max": 4, "rows": tops}])
	card("Speeds", "What the glass takes", "no", "A fast ball loses speed at every glass. A kick smash into the side glass always stays in and climbs no higher than %s." % m(T.CORNER_TOP), [facts([
		["First glass", "up to -" + pc(T.GLASS_SOAK[2])], ["Second glass in the same flight", "up to another -" + pc(T.GLASS_TWICE[2])], ["Side fence", "-%d to %d%%" % [roundi((1.0 - T.FENCE_SOFT[1]) * 100.0), roundi((1.0 - T.FENCE_SOFT[0]) * 100.0)]]])])

func _blocks() -> void:
	var qs := [0.3, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0]
	var at := [["At the net", 3.0], ["Behind the service line", 7.6], ["Far back", 9.5]]
	for k: Array in [[T.K.SMASH, "Blocking a flat or kick smash", "How long you have to let go, by how good their smash was. No ring shows, the ball only lights up. A kick smash that has bounced can be met at any moment."],
			[T.K.VIBORA, "Blocking a vibora", "The same for a vibora, which is kinder. Here a ring shows the moment."]]:
		card("Blocking", k[1], "partly", k[2], [{"as": "heat", "unit": " ms", "dark": "low", "corner": "Where you stand", "over": "Quality of their shot", "cols": qs.map(pc), "rows": at.map(func(a: Array) -> Dictionary:
			return {"name": a[0], "v": qs.map(func(q: float) -> Variant:
				var ok := MatchSim.block_ok(k[0], q, Vector3(0, -2, 24), a[1], 1.0)
				return "any" if ok >= T.FREE else roundi((ok * 2 + 1) * T.DT * 1000.0))})}])
	card("Blocking", "What a block does", "no", "A hard smash you stop goes back slowly, at a height nobody can foresee. Too late it drops into the net, too early it flies into their fence.", [
		{"as": "ranges", "max": 9, "unit": " m", "rows": [["Height", T.HARD_UP[0], T.HARD_UP[1]], ["Depth behind the net", T.HARD_DEEP[0], T.HARD_DEEP[1]]]},
		facts([["Slower than this when it reaches you", kmh(T.TAME) + ": any moment will do"], ["Under %s quality" % pc(T.SITTER[0]), "slow and high, volley it back"], ["In the exact moment at the net", "your feet have to be right too"]])])

func _kick() -> void:
	var tn: Dictionary = T.tune
	card("Kick smash", "What each quality does", "partly", "Quality is preparation and feet, minus what the landing spot costs: aiming counts as much as the other two. It decides how hard the ball jumps off the floor.", [{"as": "ladder", "rows": [
		[0, T.SITTER[0], "Slow gift", "sits up, easy to volley"], [T.SITTER[0], tn.kick_cross, "Stays over there", "a real smash that does not come back"],
		[tn.kick_cross, tn.kick_finish, "Comes home", "over the net, low enough to jump at"], [tn.kick_finish, tn.kick_high, "x3 at an angle", "near the net; from further back it takes more"],
		[tn.kick_high, 1.0, "Over everybody", "straight, higher than anyone can jump"]]}])
	var views := []
	for z: float in [2.8, 4.0, 5.5]:
		var lines := []
		var xs := []
		for g: float in [0.8, 0.9, 0.93]:
			var ys := []
			xs = []
			for i in range(-16, 17):
				var ax := i * 0.05
				var az := MatchSim.kick_best(z) / T.HALF_L
				var r := hit(Vector3(0, 2.7, z), Inp.TOP, 1.0, Vector2(ax, az), 0, false, g)
				xs.append(snappedf(rad_to_deg(atan2(ax * T.half_w * 0.93, z + az * T.HALF_L)), 0.1))
				var y := Shots.back(r.ball.p, r.ball.v, r.ball.s, r.ball.kick)
				ys.append(null if r.last_kind != T.K.KICK or y == 0.0 else ("x3" if y >= Shots.OUT else snappedf(y, 0.01)))
			lines.append({"name": pc(g), "y": ys})
		views.append({"name": "Hit from %s" % m(z), "x": xs, "lines": lines})
	card("Kick smash", "Straight or at an angle", "no", "How high it crosses the net on its way home. Nothing is scripted: an angled ball has further to go and is already falling. It drifts to the right, so the right side opens a little earlier. A gap in the line means it stays in.",
		[{"as": "lines", "views": views, "ref": T.JUMP_TOP, "refname": "Highest jump " + m(T.JUMP_TOP), "xname": "Angle in degrees, left to right", "unit": " m", "mark": "x3"}])
	var spots := [1.0, 3.0, 5.0, 7.0, 9.0]
	card("Kick smash", "Where to land it", "partly", "How deep it should land, by where you hit it. In these areas it costs nothing. The tutorial and the shot lab show it as colours on the court, a match does not.", [
		{"as": "ranges", "max": 10, "unit": " m", "rows": spots.map(func(z: float) -> Array: return ["Straight, hit from " + m(z), snappedf(MatchSim.kick_zone(z, false)[1], 0.1), snappedf(MatchSim.kick_zone(z, false)[2], 0.1)])},
		{"as": "ranges", "max": 10, "unit": " m", "rows": spots.map(func(z: float) -> Array: return ["Over the side, hit from " + m(z), snappedf(MatchSim.kick_zone(z, true)[1], 0.1), snappedf(MatchSim.kick_zone(z, true)[2], 0.1)])}])
	var deep := [4.0, 5.0, 6.0, 7.0, 8.0, 9.0]
	for wide: float in [0.0, 1.0]:
		card("Kick smash", "What a bad spot costs, " + ("over the side" if wide > 0.5 else "straight"), "no", "Taken off the quality of your hit. " + ("Too short and too deep cost the same." if wide > 0.5 else "Too short costs more and more, too deep never more than %s." % pc(T.ZONE_DEEP)), [
			{"as": "heat", "unit": "%", "corner": "Hit this far from the net", "over": "Lands this deep", "cols": deep.map(m), "rows": spots.map(func(z: float) -> Dictionary:
				return {"name": m(z), "v": deep.map(func(d: float) -> int: return roundi(MatchSim.zone_loss(z, d, wide) * 100.0))})}])
	card("Kick smash", "Over the side (x3)", "partly", "The quality it takes, after the landing spot has cost its part. Good enough, the flight still decides: too straight it comes home, too wide it meets the side glass. From far back only one side is left, because the ball drifts to the right.", [
		facts(spots.map(func(z: float) -> Array: return ["Hit from " + m(z), pc(MatchSim.x3_need(z))]))])
	card("Kick smash", "The x4", "partly", "Tapped straight down right at the net, with kick smash or flat. It leaves over the back wall and nobody can touch it inside the court.", [facts([
		["Quality needed", pc(T.X4_NEED)], ["Your feet from the net", "up to " + m(T.X4_FROM)], ["Lost for every metre the ball is beyond %s" % m(T.X4_NEAR[0]), "-" + pc(T.X4_NEAR[1])], ["Aim no deeper than", m(T.X4_DEEP)]])])

	card("Kick smash", "The pop-up", "partly", "A great kick smash (%s and more) met while it is still going up can only be popped up, slowly. How high and how deep is luck." % pc(tn.kick_cross), [facts([
		["Preparation needed", "%s of the arc, about %s of holding" % [pc(T.POP_PREP), s(T.TAP + MatchSim.filled(T.POP_PREP) * (T.CHARGE_T - T.TAP))]], ["With less", "into the net"]])])

func _net() -> void:
	card("At the net", "Zones in front of the net", "no", "How far from the net you may stand for each of these.", [{"as": "court", "len": T.HALF_L, "service": T.SERVICE, "rows": [
		["Jump that wins the point", T.TAP_NEAR], ["x4", T.X4_FROM], ["Jump that saves the point", T.JUMP_BACK], ["A perfect lob catches you flat-footed", T.FLAT_NET], ["Your hard shots count as an attack", T.SERVICE]]}])
	card("At the net", "The jump", "partly", "Against a kick smash on its way home over the net. The ring shows the moment.", [
		{"as": "ranges", "max": 0.35, "unit": " s", "rows": [["Wins the point: early to late", 0.0, snappedf((T.JUMP_OK[0] + T.JUMP_OK[1]) * T.DT, 0.01)], ["Saves the point: early to late", 0.0, snappedf((T.JUMP_SOON + T.JUMP_LATE) * T.DT, 0.01)]]},
		facts([["Wins", "%s early to %s late" % [s(T.JUMP_OK[0]), s(T.JUMP_OK[1])]], ["Saves", "%s early to %s late" % [s(T.JUMP_SOON), s(T.JUMP_LATE)]], ["Beside the ball", "up to %s for the win, %s for the save" % [m(T.JUMP_NEAR), m(T.JUMP_REACH)]],
			["Ball up to %s high" % m(T.TAP_HIGH), "out over their back wall"], ["Ball from %s to %s" % [m(T.TAP_HIGH), m(T.JUMP_TOP)], "out over a side"], ["Higher", "nobody reaches it"]])])
	card("At the net", "Bounce of a volley", "no", "Backspin keeps it low off the floor, so it reaches the glass low and dies there soon.", [facts([["Backspin", "%.0f (a slice has %.0f)" % [-T.SHOT[T.K.VOLLEY][2], -T.SHOT[T.K.SLICE][2]]], ["Extra bounce, up to", pc(T.SHOT[T.K.VOLLEY][7])]])])
	card("At the net", "Volley off a poor smash", "no", "A sitter leaves no pace to use. What there is, you prepare.", [facts([["Without preparation", pc(T.SITTER_VOLLEY[0]) + " of a normal volley"], ["Fully prepared", pc(T.SITTER_VOLLEY[1])]])])

func _defence() -> void:
	card("From the back", "After a hard attack", "no", "Drives and volleys from behind your service line are weaker, to make you lob. Lobs, slices, chiquitas and drop shots lose nothing.", [facts([
		["Their shot counts as hard", "from %s, hit inside their service line" % kmh(T.PRESS[0])], ["Your drive", "up to -" + pc(T.PRESSED)], ["No loss again", "off the glass and higher than " + m(T.PRESS_UP[1])]])])
	card("From the back", "Height of the ball", "no", "", [facts([
		["Between chest and head, slow ball", "up to +" + pc(T.HIGH[2])], ["Near the floor (under %s)" % m(T.LOW[0]), "up to -" + pc(T.LOW[2])], ["Almost on it (under %s)" % m(T.SCOOP[0]), "another -" + pc(T.SCOOP[2])],
		["Flying across your body", "up to -" + pc(T.ACROSS)], ["Coming off your own glass", "+" + pc(T.WITH)], ["Bajada", "from %s off the glass" % m(T.BAJADA_Y)], ["Smash after a bounce", "from " + m(T.BOUNCE_SMASH)]])])
	card("From the back", "Lobs", "partly", "The depth is earned by quality, not aimed.", [facts([
		["Depth, bad to perfect", "%s to %s" % [m(T.tune.lob_d0), m(T.tune.lob_d1)]], ["Time in the air, bad to perfect", "%.2f to %.2f s" % [MatchSim.lob_air(0.0), MatchSim.lob_air(1.0)]],
		["A perfect one stops the net players", "%s, down to %s speed" % [s(T.FLAT_T), pc(T.FLAT_SLOW)]], ["Letting a lob bounce", "your answer is up to %s slower, a bajada is not" % pc(T.LOB_SOFT)]])])
	card("From the back", "Chiquitas and drop shots", "no", "A good one (70% and more) taken in the air near the floor has to be lifted.", [facts([
		["Has to be lifted", "met below " + m(T.DIG[0])], ["The answer that stays low", "slice"], ["A drop shot leaves by the side door", "from %d%%" % T.DROP_DOOR]])])

func _chance() -> void:
	card("Luck", "Everything that is random", "no", "The same for both teams and on every computer. All the rest is skill.", [{"as": "ranges", "max": 10, "unit": " m", "rows": [
		["Sideways tap: leaves this far from the net", T.TAP_SIDE[0], T.TAP_SIDE[1]], ["Sideways tap: climbs above the fence", 0.0, T.TAP_OVER],
		["Pop-up: height", T.POP_UP[0], T.POP_UP[1]], ["Pop-up: depth", T.POP_DEEP[0], T.POP_DEEP[1]], ["Blocked smash: height", T.HARD_UP[0], T.HARD_UP[1]], ["Blocked smash: depth", T.HARD_DEEP[0], T.HARD_DEEP[1]], ["Aimed into a back corner: further in and shorter", 0.0, T.CORNER_LOOSE]]},
		facts([["Kick smash drift to the right", "%s more or less than normal" % pc(T.KICK_DRIFT)], ["Ball dies in the side fence", "about 1 in %d" % roundi(1.0 / T.FENCE_DEAD)], ["Fast ball into the side fence", "comes off at a random angle"], ["Aiming into a back corner", "full within %s of the side wall and %s of the back glass, gone from %s and %s. Never out by it. Not for kick smashes, lobs, serves and touch shots" % [m(T.CORNER_SIDE[1]), m(T.CORNER_BACK[1]), m(T.CORNER_SIDE[0]), m(T.CORNER_BACK[0])]], ["Bounce off the glass", "never random"]])])

func _rest() -> void:
	card("Serve and bots", "The serve", "partly", "Let go in the green.", [facts([
		["Perfect", "%s before or after the middle" % s(T.SERVE_OK)], ["Still decent", s(T.SERVE_GOOD)], ["Too late", "%s longer for every 0.02 s" % m(T.SERVE_LATE)], ["Slice serve", "always lands %s deep and barely hops" % m(T.SLICE_AT)]])])
	card("Serve and bots", "How good the bots are", "no", "They follow every rule on this page.", [{"as": "bars", "unit": "%", "max": 100, "rows": range(3).map(func(i: int) -> Array: return [Bot.LEVELS[i], roundi(Bot.SKILL[i] * 100.0)])}])
