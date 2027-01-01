extends SceneTree
## A meeting point on this computer, so that tests need no internet: just enough MQTT over web sockets. Runs until stopped.
##   godot --headless --path . -s tests/broker.gd -- 8492
class Broker extends Node:
	var _tcp := TCPServer.new()
	var _all: Array[Dictionary] = []   # {ws, box, in}
	var passed := 0
	var texts := PackedByteArray()      # everything a stranger could read
	func open(port: int) -> bool:
		return _tcp.listen(port, "127.0.0.1") == OK
	func cut() -> void:                 # as if it had been restarted
		for c in _all: c.ws.close()
	func _process(_dt: float) -> void:
		while _tcp.is_connection_available():
			var ws := WebSocketPeer.new()
			ws.supported_protocols = PackedStringArray(["mqtt"])
			ws.accept_stream(_tcp.take_connection())
			_all.append({"ws": ws, "box": "", "in": PackedByteArray()})
		for c in _all.duplicate():
			c.ws.poll()
			if c.ws.get_ready_state() == WebSocketPeer.STATE_CLOSED:
				_all.erase(c)
			while c.ws.get_available_packet_count() > 0:
				c["in"] += c.ws.get_packet()
				_read(c)
	func _read(c: Dictionary) -> void:
		while c["in"].size() >= 2:
			var b: PackedByteArray = c["in"]
			var size := 0
			var at := 1
			while at < 5:
				size |= (b[at] & 127) << (7 * (at - 1))
				at += 1
				if b[at - 1] < 128: break
			if b.size() < at + size: return
			var whole := b.slice(0, at + size)
			var body := b.slice(at, at + size)
			c["in"] = b.slice(at + size)
			match whole[0] >> 4:
				1: c.ws.send(PackedByteArray([0x20, 2, 0, 0]))
				8:
					c.box = body.slice(4, 4 + (body[2] << 8 | body[3])).get_string_from_utf8()
					c.ws.send(PackedByteArray([0x90, 3, body[0], body[1], 0]))
				12: c.ws.send(PackedByteArray([0xD0, 0]))
				3:
					var to := body.slice(2, 2 + (body[0] << 8 | body[1])).get_string_from_utf8()
					passed += 1
					texts += body
					for o in _all:
						if o.box == to: # in two pieces now and then, as the real ones do
							var cut_ := 7 if passed % 3 == 0 else 0
							if cut_: o.ws.send(whole.slice(0, cut_))
							o.ws.send(whole.slice(cut_))

func _initialize() -> void:
	var b := Broker.new()
	root.add_child(b)
	print("broker ", b.open(OS.get_cmdline_user_args()[0].to_int()))
