class_name MeetingPoint
extends Node
## Where devices find each other on the internet: a public message service (MQTT 3.1.1 over a web socket) that passes on
## what is put into a box to whoever listens to it. Only used until the devices talk directly.

signal heard(box: String, b: PackedByteArray)
signal changed               # reachable or not any more

const ADDRESS := "wss://test.mosquitto.org:8081/mqtt"
const ALIVE := 30            # seconds between signs of life
const MOST := 20000          # bytes in one message

var reachable := false
var failed := 0              # attempts in a row that led nowhere
var _ws: WebSocketPeer
var _place := ""
var _box := ""
var _in := PackedByteArray()
var _greeted := false
var _since := 0              # start of this attempt, ms
var _next := 0
var _asked := 0              # unanswered sign of life, ms

static func address() -> String:
	for a in OS.get_cmdline_user_args(): # tests bring their own
		if a.begins_with("--meet="):
			return a.trim_prefix("--meet=")
	return ADDRESS

func open(place: String, box: String) -> void:
	shut()
	_place = "exiledodo/%s/" % place
	_box = box
	_connect()

func shut() -> void:
	if _ws:
		if _greeted:
			_ws.send(PackedByteArray([0xE0, 0]))
		_ws.close()
	_ws = null
	_place = ""
	failed = 0
	reachable = false

func put(box: String, b: PackedByteArray) -> void:
	if reachable:
		_packet(0x30, _text(_place + box) + b)

## After this device slept: is the line still good?
func check() -> void:
	_next = 0

func _connect() -> void:
	_ws = WebSocketPeer.new()
	_ws.supported_protocols = PackedStringArray(["mqtt"])
	_ws.inbound_buffer_size = 1 << 18
	_in.clear()
	_greeted = false
	_asked = 0
	_since = Time.get_ticks_msec()
	if _ws.connect_to_url(address()) != OK:
		_again()

func _again() -> void:
	if _ws:
		_ws.close()
	_ws = null
	failed += 1
	_since = Time.get_ticks_msec()
	reachable = false
	changed.emit()

func _process(_dt: float) -> void:
	if _place == "":
		return
	var now := Time.get_ticks_msec()
	if _ws == null:
		if now - _since > mini(failed, 5) * 1000:
			_connect()
		return
	_ws.poll()
	match _ws.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not _greeted:
				_greeted = true
				_packet(0x10, _text("MQTT") + PackedByteArray([4, 2, 0, ALIVE * 2]) + _text("xd" + Crypto.new().generate_random_bytes(9).hex_encode()))
			while _ws and _ws.get_available_packet_count() > 0:
				_in.append_array(_ws.get_packet())
				_read()
		WebSocketPeer.STATE_CLOSED:
			_again()
			return
	if _ws == null:
		return
	if not reachable:
		if now - _since > 10000:
			_again()
	elif _asked and now - _asked > 8000:
		_again()
	elif not _asked and now > _next:
		_asked = now
		_next = now + ALIVE * 1000
		_packet(0xC0, PackedByteArray())

func _read() -> void:
	while _in.size() >= 2:
		var size := 0
		var at := 1
		while true:
			if at >= _in.size():
				return
			size |= (_in[at] & 127) << (7 * (at - 1))
			at += 1
			if _in[at - 1] < 128:
				break
			if at > 4:
				_again()
				return
		if size > MOST:
			_again()
			return
		if _in.size() < at + size:
			return
		var kind := _in[0] >> 4
		var b := _in.slice(at, at + size)
		_in = _in.slice(at + size)
		match kind:
			2: # welcome
				if b.size() < 2 or b[1] != 0:
					_again()
					return
				_packet(0x82, PackedByteArray([0, 1]) + _text(_place + _box) + PackedByteArray([0]))
			9: # listening
				reachable = true
				failed = 0
				_next = Time.get_ticks_msec() + ALIVE * 1000
				changed.emit()
			13:
				_asked = 0
			3:
				var n := (b[0] << 8 | b[1]) if b.size() > 2 else 0
				if b.size() > 2 + n and b.slice(2, 2 + n).get_string_from_utf8() == _place + _box:
					heard.emit(_box, b.slice(2 + n))
		if _ws == null: # shut by whoever heard it
			return

func _packet(head: int, b: PackedByteArray) -> void:
	var out := PackedByteArray([head])
	var n := b.size()
	while true:
		out.append((n & 127) | (128 if n > 127 else 0))
		n >>= 7
		if n == 0:
			break
	out.append_array(b)
	_ws.send(out)

static func _text(s: String) -> PackedByteArray:
	var b := s.to_utf8_buffer()
	return PackedByteArray([b.size() >> 8, b.size() & 255]) + b
