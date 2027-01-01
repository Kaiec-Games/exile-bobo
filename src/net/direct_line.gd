class_name DirectLine
extends RefCounted
## The direct connection between two devices (WebRTC). What has to be said to set it up goes through `say`.

signal say(what: Dictionary)

const STUN := "stun:stun.cloudflare.com:3478" # tells a device its address on the internet
const CROWDED := 1 << 15     # bytes still waiting; what is only worth something now is then left out

var id := ""                 # of the guest
var greeted := false         # both sides can talk
var heard := Time.get_ticks_msec()
var born := Time.get_ticks_msec()
var delay := 0               # there and back, ms
var ended := 0               # when it was ended here, ms
var offer := {}              # host: to say again
var _pc := WebRTCPeerConnection.new()
var _ways: Array[WebRTCDataChannel] = [] # by Lan.RELIABLE, LATEST, STEER
var _count := 0
var _last := -1
var _known := false          # the other side has described itself
var _early: Array[Dictionary] = []

static func stun() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--stun="):
			return a.trim_prefix("--stun=")
	return STUN

func open() -> bool:
	_pc.session_description_created.connect(_described)
	_pc.ice_candidate_created.connect(func(media: String, line: int, where: String): say.emit({"t": "way", "media": media, "line": line, "where": where}))
	if _pc.initialize({"iceServers": [{"urls": [stun()]}]} if stun() != "" else {}) != OK:
		return false
	for i in 3:
		var how := {"negotiated": true, "id": i + 1}
		if i != Lan.RELIABLE:
			how.merge({"ordered": false, "maxRetransmits": 0})
		var w := _pc.create_data_channel(["sure", "latest", "steer"][i], how)
		if w == null:
			return false
		w.write_mode = WebRTCDataChannel.WRITE_MODE_BINARY
		_ways.append(w)
	return true

func invite() -> void:
	_pc.create_offer()

func _described(type: String, sdp: String) -> void:
	_pc.set_local_description(type, sdp)
	var what := {"t": type, "sdp": sdp}
	if type == "offer":
		offer = what
	say.emit(what)

## What the other side said.
func told(what: Dictionary) -> void:
	match what.get("t"):
		"offer", "answer":
			if not _known and what.get("sdp") is String and (what.t == "offer") == offer.is_empty():
				_known = true
				_pc.set_remote_description(what.t, what.sdp)
				for w in _early:
					told(w)
				_early.clear()
		"way":
			if not _known:
				if _early.size() < 40:
					_early.append(what)
			elif what.get("media") is String and what.get("line") is int and what.get("where") is String:
				_pc.add_ice_candidate(what.media, what.line, what.where)

func is_open() -> bool:
	return not ended and _ways.all(func(w): return w.get_ready_state() == WebRTCDataChannel.STATE_OPEN)

func is_gone() -> bool:
	return _pc.get_connection_state() in [WebRTCPeerConnection.STATE_FAILED, WebRTCPeerConnection.STATE_CLOSED] \
		or _ways.any(func(w): return w.get_ready_state() == WebRTCDataChannel.STATE_CLOSED)

func send(channel: int, b: PackedByteArray) -> void:
	if not is_open():
		return
	if channel == Lan.LATEST:
		if _ways[channel].get_buffered_amount() > CROWDED:
			return
		_count = (_count + 1) & 0xffff
		var n := PackedByteArray([_count & 255, _count >> 8])
		b = n + b
	_ways[channel].put_packet(b)

## Everything that arrived, oldest first. Of what is only worth something now, older things are left out.
func receive() -> Array[PackedByteArray]:
	var out: Array[PackedByteArray] = []
	_pc.poll()
	for i in _ways.size():
		_ways[i].poll()
		while _ways[i].get_available_packet_count() > 0:
			var b := _ways[i].get_packet()
			heard = Time.get_ticks_msec()
			if i == Lan.LATEST:
				if b.size() < 3:
					continue
				var n := b.decode_u16(0)
				if _last >= 0 and ((n - _last) & 0xffff) > 0x8000 or n == _last:
					continue
				_last = n
				b = b.slice(2)
			if b.size() > 0:
				out.append(b)
	return out

func end() -> void:
	if not ended:
		ended = Time.get_ticks_msec()
		for w in _ways:
			w.close() # what was said before still gets through

func drop() -> void:
	_pc.close()
	for s: Signal in [_pc.session_description_created, _pc.ice_candidate_created, say]: # or they hold each other
		for c in s.get_connections():
			s.disconnect(c.callable)
	_ways.clear()
