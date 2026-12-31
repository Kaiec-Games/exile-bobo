class_name Finder
extends Node
## Finds games in the local network. Both sides speak: whoever searches asks everybody and is answered directly, and a
## host also announces itself. So it works even on phones that drop messages to everybody while saving power.
## Sends nothing unless a game is open or the page with the list is.

signal changed

const PORT := 47810
const MAGIC := "EXDO"
const ASK := 0
const OFFER := 1
const FORGET := 3.5          # seconds without a sign of life

var games := {}              # id -> {name, address, port, people, most, busy, proto, age}
var offer := {}              # what we host: {id, name, port, people, most, busy}; empty while not hosting
var searching := false
var _udp: PacketPeerUDP
var _wait := 0.0

func search(on: bool) -> void:
	if on == searching:
		return
	searching = on
	games.clear()
	_update()

func announce(what: Dictionary) -> void:
	offer = what
	_update()

func _update() -> void:
	_wait = 0.0
	if _udp:
		_udp.close()
		_udp = null
	if not searching and offer.is_empty():
		return
	_udp = PacketPeerUDP.new()
	_udp.set_broadcast_enabled(true)
	if _udp.bind(PORT, "0.0.0.0") != OK: # another copy on this device has it; answers still reach any port
		_udp.bind(0, "0.0.0.0")

func _process(dt: float) -> void:
	if _udp == null:
		return
	_wait -= dt
	if _wait <= 0:
		_wait = 1.0
		for to in _everybody():
			_send(_offer() if offer else _ask(), to, PORT)
	for i in 64:
		if _udp.get_available_packet_count() == 0:
			break
		var b := _udp.get_packet()
		_read(b, _udp.get_packet_ip(), _udp.get_packet_port())
	var lost := false
	for id in games.keys():
		games[id].age += dt
		if games[id].age > FORGET:
			games.erase(id)
			lost = true
	if lost:
		changed.emit()

func _send(b: PackedByteArray, to: String, port: int) -> void:
	if _udp.set_dest_address(to, port) == OK:
		_udp.put_packet(b) # no route is no reason to complain

## Some routers only pass on the message to all of the own network, some systems only the general one.
static func _everybody() -> PackedStringArray:
	var out := PackedStringArray(["255.255.255.255", "127.0.0.1"])
	for a in own_addresses():
		out.append(a.substr(0, a.rfind(".")) + ".255")
	return out

## Addresses in private networks, the most likely one first.
static func own_addresses() -> PackedStringArray:
	var out := PackedStringArray()
	for start in ["192.168.", "10.", "172."]:
		for a in IP.get_local_addresses():
			if a.begins_with(start) and not out.has(a) and (start != "172." or a.get_slice(".", 1).to_int() in range(16, 32)):
				out.append(a)
	return out

static func _ask() -> PackedByteArray:
	var b := MAGIC.to_ascii_buffer()
	b.append(ASK)
	return b

func _offer() -> PackedByteArray:
	var s := StreamPeerBuffer.new()
	s.put_data(MAGIC.to_ascii_buffer())
	s.put_u8(OFFER)
	s.put_u16(Lan.PROTO)
	s.put_u32(offer.id)
	s.put_u16(offer.port)
	s.put_u8(offer.people)
	s.put_u8(offer.most)
	s.put_u8(int(offer.busy))
	s.put_data(str(offer.name).to_utf8_buffer())
	return s.data_array

func _read(b: PackedByteArray, from: String, port: int) -> void:
	if b.size() < 5 or b.slice(0, 4).get_string_from_ascii() != MAGIC:
		return
	if b[4] == ASK:
		if offer:
			_send(_offer(), from, port)
		return
	if b[4] != OFFER or b.size() < 16 or b.size() > 120 or not searching:
		return
	var id := b.decode_u32(7)
	if id == offer.get("id", -1) or (games.size() > 40 and not games.has(id)):
		return
	var g := {"proto": b.decode_u16(5), "port": b.decode_u16(11), "people": b[13], "most": b[14], "busy": b[15] != 0, "name": Lan.clean(b.slice(16).get_string_from_utf8()), "address": from}
	var old: Dictionary = games.get(id, {})
	if old and old.address != from: # reachable in more than one way: the first one stays, but the own device needs no detour
		g.address = from if from == "127.0.0.1" else old.address
	var fresh := old.is_empty()
	for k in g:
		fresh = fresh or old.get(k) != g[k]
	g.age = 0.0
	games[id] = g
	if fresh:
		changed.emit()
