extends RefCounted
var h
## Real players only, and only hits that were not undone.
func test_records_real_players() -> void:
	var old := TimingLog.path
	TimingLog.path = "user://test_timing.csv"
	DirAccess.remove_absolute(TimingLog.path)
	var who: Array[Dictionary] = [{"name": "A, b", "bot": false, "me": true}, {"name": "Bot", "bot": true, "me": false}, {"name": "C", "bot": false, "me": false}, {}]
	var m := MatchSim.new()
	m.tick = 100
	var l := TimingLog.new()
	for i in 3:
		m.pl[i].hit_at = 100 if i != 2 else 60          # the last one was undone
		m.pl[i].err = -3
		l.note({"type": "hit", "slot": i, "tick": 100, "kind": T.K.LOB, "in": 10.0, "load": 0.5, "foot": 1.0, "hard": false, "beaten": false, "mash": 0})
	l.flush(m, who)
	h.ok(not FileAccess.file_exists(TimingLog.path), "waits until it is settled")
	m.tick = 131
	l.flush(m, who)
	var f := FileAccess.open(TimingLog.path, FileAccess.READ)
	h.ok(f.get_csv_line() == TimingLog.HEAD, "a header")
	var r := f.get_csv_line()
	h.ok(r.size() == TimingLog.HEAD.size() and r[2] == "A, b" and r[6] == "-50" and r[7] == "GOOD", "one shot: %s" % r)
	h.ok(f.get_csv_line().size() <= 1, "and nobody else")
	f = null
	DirAccess.remove_absolute(TimingLog.path)
	TimingLog.path = old
