extends RefCounted
## The connection report: it names the right culprit and gives nothing away.
var h

func test_it_names_the_culprit() -> void:
	var good := {"internet": "ok", "server name": "ok", "server": "ok", "group key": "ok", "room line": "ok, 90 ms", "direct lines": "ok", "clock": "ok"}
	for x: Array in [[{}, "works on this PC"], [{"direct lines": "FAILED"}, "slower relay"], [{"room line": "FAILED"}, "antivirus or a company"], [{"room line": "FAILED", "group key": "FAILED, not the right one"}, "too old"],
			[{"room line": "FAILED", "server": "FAILED, name not found", "server name": "FAILED"}, "DNS"], [{"room line": "FAILED", "server": "FAILED, secure line refused"}, "secure line"], [{"room line": "FAILED", "server": "FAILED, refused"}, "cannot be reached"],
			[{"room line": "FAILED", "server": "FAILED", "server name": "FAILED", "internet": "FAILED", "direct lines": "FAILED"}, "no internet"], [{"room line": "FAILED", "clock": "FAILED, wrong by 60 minutes"}, "clock"]]:
		var v := NetCheck.verdict(good.merged(x[0], true), "", true)
		h.ok(v.contains(x[1]), "%s: %s" % [x[0], v])
	h.ok(NetCheck.verdict(good, "NordLynx", true).contains("NordLynx") and NetCheck.verdict(good, "", false).contains("zip"), "a VPN, and a copy without the key")

func test_no_addresses() -> void:
	h.ok(NetLog.way("candidate:1 1 UDP 2122 203.0.113.7 5000 typ srflx raddr 192.168.1.5 rport 5000") == "v4 udp router", "a way in, not where")
	h.ok(NetLog.way("candidate:2 1 UDP 2122 2001:db8::7 5000 typ host") == "v6 udp home" and NetLog.way("junk") == "?", "and the others")

func test_clock() -> void:
	var now := Time.get_datetime_dict_from_system(true)
	var date := func(hours: int) -> String: return "Sun, %02d %s %d %02d:%02d:%02d GMT" % [now.day, ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][now.month - 1], now.year, (now.hour + hours) % 24, now.minute, now.second]
	h.ok(NetCheck.clock(date.call(0)) == "ok" and NetCheck.clock(date.call(3)).begins_with("FAILED"), "%s / %s" % [NetCheck.clock(date.call(0)), NetCheck.clock(date.call(3))])
