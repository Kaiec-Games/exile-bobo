extends SceneTree
## Codes, encryption and the meeting point. The direct connection itself only exists in browsers, see tests/online.mjs.
##   tests/run.sh --headless -s tests/meet.gd -- --meet=ws://127.0.0.1:8493
var fails := 0

func _initialize() -> void: go()

func check(what: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	fails += int(not ok)

func until(test: Callable, limit := 8.0) -> bool:
	var end := Time.get_ticks_msec() + limit * 1000
	while not test.call():
		if Time.get_ticks_msec() > end: return false
		await process_frame
	return true

func go() -> void:
	await process_frame
	check("key as others work it out", RoomCode.stretch("password".to_utf8_buffer(), "salt".to_utf8_buffer(), 4096).hex_encode() == "c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a")
	var c := RoomCode.fresh()
	check("code %s" % RoomCode.spaced(c), c.length() == 8 and RoomCode.clean(c) == c and c != RoomCode.fresh())
	check("typed carelessly", RoomCode.clean(" k7qm-4xrd ") == "K7QM4XRD")
	var t := Time.get_ticks_msec()
	var a := RoomCode.new(c)
	print("      ", Time.get_ticks_msec() - t, " ms for the key")
	var b := RoomCode.new(c)
	var other := RoomCode.new(RoomCode.fresh())
	check("same code, same place, other code elsewhere", a.place == b.place and a.place != other.place)
	var what := {"t": "offer", "sdp": "x".repeat(3000)}
	var m := a.close(what, "host")
	check("opens with the code", b.open(m, "host") == what)
	check("not with another one", other.open(m, "host").is_empty())
	check("not in another box", b.open(m, "guest").is_empty())
	check("never the same twice", a.close(what, "host") != m)
	var bad := 0
	for i in 300:
		var n := m.duplicate()
		n[randi() % n.size()] ^= 1 << (randi() % 8)
		bad += int(not b.open(n, "host").is_empty())
	check("nothing that was tampered with", bad == 0 and b.open(PackedByteArray(), "host").is_empty() and b.open(m.slice(0, 70), "host").is_empty())
	# the meeting point
	var broker = load("res://tests/broker.gd").Broker.new()
	root.add_child(broker)
	check("meeting point of our own", MeetingPoint.address().begins_with("ws://127.0.0.1:") and broker.open(MeetingPoint.address().get_slice(":", 2).to_int()))
	var h := MeetingPoint.new()
	var g := MeetingPoint.new()
	root.add_child(h)
	root.add_child(g)
	var got := []
	h.heard.connect(func(_box, p): got.append(["h", p]))
	g.heard.connect(func(_box, p): got.append(["g", p]))
	h.open("place", "host")
	g.open("place", "guest")
	check("both there", await until(func(): return h.reachable and g.reachable))
	for i in 9:
		g.put("host", PackedByteArray([i]) + m)
	h.put("guest", m)
	check("everything arrives, in order, only where it belongs", await until(func(): return got.size() == 10) and got.filter(func(x): return x[0] == "h").map(func(x): return x[1][0]) == range(9) and got.filter(func(x): return x[0] == "g").size() == 1)
	h.check()
	await create_timer(0.5).timeout
	check("sign of life answered", h.reachable and h._asked == 0)
	broker.cut()
	check("notices that it is gone", await until(func(): return not h.reachable))
	check("comes back by itself", await until(func(): return h.reachable))
	h.shut()
	await create_timer(0.3).timeout
	got.clear()
	g.put("host", m)
	await create_timer(0.3).timeout
	check("silent after shutting", got.is_empty() and not h.reachable)
	# a game with a code, as far as it goes without a browser
	var o := Online.new()
	root.add_child(o)
	var why := []
	o.closed.connect(func(w): why.append(w))
	o.join("K7QM")
	check("code too short", why == ["The code has 8 letters and digits"] and not o.on())
	o.join("k7qm 4xrd")
	check("looks for the game", await until(func(): return o.note() == "Looking for the game with this code"))
	await create_timer(0.3).timeout
	var before: int = broker.passed
	o._since -= Online.SEARCH
	check("gives up", await until(func(): return why.size() == 2) and why[1] == "No open game with this code" and not o.on())
	await create_timer(2.5).timeout
	check("says nothing afterwards", broker.passed == before)
	o.host()
	check("opens one", await until(func(): return o.note() == "") and o.people.size() == 1)
	for i in 30: # strangers without the code, and nonsense
		g._packet(0x30, MeetingPoint._text("exiledodo/%s/host" % o._room.place) + Crypto.new().generate_random_bytes(16 * (i + 1)))
	await create_timer(0.5).timeout
	check("strangers get no answer", o._lines.is_empty() and o.people.size() == 1)
	check("nobody can read along", not broker.texts.hex_encode().contains(o.code.to_utf8_buffer().hex_encode()) and not broker.texts.hex_encode().contains("hello".to_utf8_buffer().hex_encode()))
	o.leave()
	broker.queue_free()
	await create_timer(0.2).timeout
	o.join("K7QM4XRD")
	check("meeting point away", await until(func(): return why.size() == 3, 20.0) and why[2] == "The meeting point on the internet cannot be reached")
	print("FAILED" if fails else "ALL OK")
	quit(fails)
