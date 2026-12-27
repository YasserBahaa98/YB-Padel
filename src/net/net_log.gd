class_name NetLog extends RefCounted
## What happened while connecting, in plain words, so a friend can send it when it does not work.
## Never written down: the group key, the server's address, anybody's internet address or name.

static var path := "user://connection.log"
const MOST := 100_000                 # bytes: above this the older half goes
const TAIL := 120                     # lines that go into a report

static func add(s: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if f == null:
		return
	if f.get_length() > MOST:
		var old := FileAccess.get_file_as_string(path)
		f = FileAccess.open(path, FileAccess.WRITE)
		f.store_string(old.right(MOST / 2).get_slice("\n\n", 1))
	f.seek_end()
	f.store_line(Time.get_time_string_from_system() + "  " + s)

## A new try starts here.
static func begin(s: String) -> void:
	add("")
	add("== %s, %s, game version %d" % [s, Time.get_date_string_from_system(), Net.VERSION])

static func tail() -> String:
	var l := FileAccess.get_file_as_string(path).strip_edges().split("\n")
	return "\n".join(l.slice(maxi(0, l.size() - TAIL)))

## An ICE candidate as "v4 udp router": which kind of way in it is, without the address.
static func way(cand: String) -> String:
	var w := cand.trim_prefix("candidate:").split(" ", false)
	if w.size() < 8:
		return "?"
	return "%s %s %s" % ["v6" if w[4].contains(":") else ("hidden" if w[4].ends_with(".local") else "v4"), w[2].to_lower(), {"host": "home", "srflx": "router", "prflx": "router", "relay": "relay"}.get(w[7], "?")]
