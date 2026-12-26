class_name TimingLog extends RefCounted
## How early or late every real player let go, one line per shot, bots left out. Stays on this computer.

static var path := "user://timing.csv"
const HEAD: PackedStringArray = ["date", "match", "player", "me", "seats", "shot", "ms_early", "result", "ball_kmh", "load", "feet", "hard_ball", "lost_block", "mashed", "display"]
const WAIT := 30                      # ticks: until then a late packet may still change the hit

var _match := Time.get_datetime_string_from_system()
var _wait: Array[Dictionary] = []

func note(e: Dictionary) -> void:
	if e.type == "hit":
		_wait.append(e)

## Writes what is settled. A shot that turned out never to have happened is dropped.
func flush(m: MatchSim, who: Array[Dictionary], all := false) -> void:
	var f: FileAccess = null
	while not _wait.is_empty() and (all or m.tick - int(_wait[0].tick) >= WAIT):
		var e: Dictionary = _wait.pop_front()
		var q := m.pl[e.slot]
		var w := who[e.slot]
		if w.is_empty() or w.bot or absi(q.hit_at - int(e.tick)) > 3:
			continue
		if f == null:
			var fresh := not FileAccess.file_exists(path)
			f = FileAccess.open(path, FileAccess.WRITE if fresh else FileAccess.READ_WRITE)
			if f == null:
				return
			if fresh:
				f.store_csv_line(HEAD)
			f.seek_end()
		f.store_csv_line([Time.get_datetime_string_from_system(), _match, w.name, int(w.me), who.filter(func(x: Dictionary) -> bool: return not x.is_empty() and not x.bot).size(), T.K_NAME[e.kind], roundi(q.err * 1000.0 * T.DT),
			"PERFECT" if absi(q.err) <= T.PERFECT else ("GOOD" if absi(q.err) <= T.GOOD else ("EARLY" if q.err > 0 else "LATE")), roundi(e["in"] * 3.6), "%.2f" % e.load, "%.2f" % e.foot, int(e.hard), int(e.beaten), e.mash,
			Opt.TIMINGS[Opt.timing] if w.me else ""])
