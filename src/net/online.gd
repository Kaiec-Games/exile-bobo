class_name Online
extends Lan
## The same with a code: the host gets one, others enter it. The only way for browsers, which cannot search a network, and
## between them and installed versions. Devices find each other at a
## MeetingPoint and then talk directly (DirectLine), in the same Wi-Fi without a detour through the internet.
## Nothing is sent before the player has allowed it (setting "online") and opens or joins a game.

const HOST_BOX := "host"
const SILENCE := 20000       # ms without a word during a match; loading the island may keep a phone busy
const SILENCE_LOBBY := 90000 # somebody passes the code on in another app meanwhile
const SEARCH := 60000        # the host may be in another app, too

var code := ""
var meeting := MeetingPoint.new()
var _room: RoomCode
var _lines: Array[DirectLine] = []
var _ending: Array[DirectLine] = []
var _own := ""               # guest: its box
var _since := 0
var _said := 0
var _ping := 0
var _awake := 0

static func possible() -> bool:
	return Device.web or ClassDB.class_exists("WebRTCLibPeerConnection") # see webrtc.sh; there is none for old 32-bit phones

func _init() -> void:
	super()
	add_child(meeting)
	meeting.heard.connect(_heard)
	meeting.changed.connect(func(): changed.emit())

## The extension still tidies up on its own for a moment; the game must not be gone by then.
func _exit_tree() -> void:
	super()
	if _ending and not Device.web:
		OS.delay_msec(150) # the last words
		for l in _ending:
			l.drop()
		_ending.clear()
		OS.delay_msec(250)

func host() -> bool:
	leave()
	code = RoomCode.fresh()
	_room = RoomCode.new(code)
	role = HOST
	people = [{"name": own_name(), "look": Profiles.outfit(), "peer": null, "actor": 0}]
	meeting.open(_room.place, HOST_BOX)
	_tell_lobby()
	return true

func join(with: String, _port := 0) -> void:
	leave()
	code = RoomCode.clean(with)
	if code.length() != RoomCode.LENGTH:
		closed.emit("The code has 8 letters and digits")
		return
	_room = RoomCode.new(code)
	_own = Crypto.new().generate_random_bytes(8).hex_encode()
	_since = Time.get_ticks_msec()
	_said = 0
	role = JOINING
	meeting.open(_room.place, _own)
	changed.emit()

## What is going on, in English; "" if all is well.
func note() -> String:
	if role == JOINING and _lines:
		return "Connecting to the other device"
	if not meeting.reachable and role in [HOST, JOINING]:
		return "The meeting point does not answer. Trying again." if meeting.failed > 1 else "Connecting to the meeting point"
	return "Looking for the game with this code" if role == JOINING else ""

func latency() -> int:
	return _lines[0].delay if role == GUEST and _lines else 0

func flush() -> void:
	pass # everything is sent at once

func _announce(_what: Dictionary) -> void:
	pass

func _hang_up() -> void:
	meeting.shut()
	for l in _lines.duplicate():
		_end(l, Why.LEFT)
	_room = null
	code = ""

func _turn_away(peer: Object, why: int) -> void:
	_end(peer, why)

func _end(l: DirectLine, why := -1) -> void:
	if why >= 0:
		l.send(RELIABLE, PackedByteArray([Msg.BYE, why]))
	l.end()
	_lines.erase(l)
	_ending.append(l)

func _send(peer: Object, kind: Msg, b: PackedByteArray, channel := RELIABLE) -> void:
	if peer:
		(peer as DirectLine).send(channel, PackedByteArray([kind]) + b)

func to_host(kind: Msg, b: PackedByteArray, channel := RELIABLE) -> void:
	if _lines:
		_send(_lines[0], kind, b, channel)

## ---- finding each other ----
func _put(box: String, what: Dictionary) -> void:
	if _room:
		meeting.put(box, _room.close(what, box))

func _new_line(id: String) -> DirectLine:
	var l := DirectLine.new()
	l.id = id
	var hosting := role == HOST
	l.say.connect(func(what: Dictionary):
		if hosting:
			_put(id, what)
		else:
			_put(HOST_BOX, what.merged({"from": id})))
	if not l.open():
		return null
	_lines.append(l)
	return l

func _heard(box: String, b: PackedByteArray) -> void:
	var what := _room.open(b, box) if _room else {}
	if what.is_empty():
		return
	if role == JOINING:
		if what.get("t") == "offer" and _lines.is_empty():
			if _new_line(_own) == null:
				_give_up("This device cannot connect to others directly")
				return
			changed.emit()
		if _lines:
			_lines[0].told(what)
	elif role == HOST and what.get("from") is String:
		var id: String = what.from
		for l in _lines:
			if l.id == id:
				if what.get("t") == "hello":
					if l.offer and not l.greeted:
						_put(id, l.offer)
				else:
					l.told(what)
				return
		if what.get("t") == "hello" and id.length() == 16 and id.is_valid_hex_number() and _lines.size() < MOST + 4:
			var l := _new_line(id)
			if l:
				l.invite()

## ---- talking ----
func _process(_dt: float) -> void:
	pass

func _physics_process(_dt: float) -> void:
	var now := Time.get_ticks_msec()
	if now - _awake > 2000: # this page was in the background, where browsers stop everything
		for l in _lines:
			l.heard = now
		_since += now - _awake if _awake else 0
		meeting.check()
	_awake = now
	for l in _ending.duplicate():
		if now - l.ended > 1000:
			l.drop()
			_ending.erase(l)
	if role == JOINING and not _look(now):
		return
	var ping := now - _ping > 1000
	if ping:
		_ping = now
	for l in _lines.duplicate():
		for b in l.receive():
			_take(l, b)
			if not l in _lines:
				break
		if not l in _lines:
			continue
		if not l.greeted and l.is_open():
			l.greeted = true
			if role == JOINING:
				meeting.shut()
				_since = now
				to_host(Msg.HELLO, _hello())
		if l.is_gone():
			_broken(l, Why.LEFT if l.greeted else Why.SILENT)
		elif l.greeted and now - l.heard > (SILENCE if session else SILENCE_LOBBY):
			_broken(l, Why.SILENT)
		elif role == HOST and now - l.born > 25000 and _person(l).is_empty():
			_end(l)
		elif ping and l.greeted:
			_send(l, Msg.PING, _stamp(now, 0), LATEST)

## Guest: on the way in. False if it gave up.
func _look(now: int) -> bool:
	if meeting.failed > 3 and _lines.is_empty():
		_give_up("The meeting point on the internet cannot be reached")
	elif _lines and now - _lines[0].born > 20000:
		_give_up("The two devices cannot reach each other directly")
	elif now - _since > SEARCH:
		_give_up("No open game with this code")
	elif _lines.is_empty() and meeting.reachable and now - _said > 2000:
		_said = now
		_put(HOST_BOX, {"t": "hello", "from": _own})
	return role == JOINING

func _broken(l: DirectLine, code_: int) -> void:
	if role == JOINING:
		_give_up("The two devices cannot reach each other directly")
		return
	_end(l)
	_lost(l, code_)

static func _stamp(ms: int, answer: int) -> PackedByteArray:
	var b := PackedByteArray([answer, 0, 0, 0, 0])
	b.encode_u32(1, ms)
	return b

func _take(l: DirectLine, b: PackedByteArray) -> void:
	match b[0]:
		Msg.PING:
			if b.size() == 6 and b[1] == 0:
				_send(l, Msg.PING, _stamp(b.decode_u32(2), 1), LATEST)
			elif b.size() == 6:
				l.delay = clampi(Time.get_ticks_msec() - b.decode_u32(2), 0, 9999)
		Msg.BYE:
			_end(l)
			_lost(l, b[1] if b.size() > 1 else Why.LEFT)
		_:
			if b.size() > 1:
				_receive(l, b[0], b.slice(1))
