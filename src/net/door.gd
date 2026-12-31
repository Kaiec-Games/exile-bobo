class_name Door
extends RefCounted
## Stands between the network and the host's ENet connection, so that a guest whose address changes stays in the match:
## phones hop between two Wi-Fi networks of the same home and get a new address. ENet itself would ignore them from then on.
## ENet only listens on this device; each guest has its own line to it. Guests need nothing for this.

const NOBODY := 0xFFF          # ENet's mark of a device that has no place yet
const QUIET := 300             # ms the old address must have been silent before a new one takes over
const FORGET := 60000          # ms
const MOST := 24

var moves := 0                 # how often a guest came back with another address
var _out := PacketPeerUDP.new()
var _lines: Array[Line] = []
var _inside := 0

class Line:
	var address := ""
	var port := 0
	var mark := -1             # the place ENet gave to this guest; every packet begins with it
	var heard := 0
	var way := PacketPeerUDP.new()

func open(port: int, inside: int) -> bool:
	_inside = inside
	return _out.bind(port, "0.0.0.0") == OK

## The goodbye that ENet has just sent needs a moment to get here.
func finish() -> void:
	for i in 10 if _lines else 0:
		OS.delay_msec(2)
		pump()
	_out.close()
	for l in _lines:
		l.way.close()
	_lines.clear()

## Everything that waits is passed on, in both directions.
func pump() -> void:
	var now := Time.get_ticks_msec()
	while _out.get_available_packet_count() > 0:
		var b := _out.get_packet()
		if b.size() < 2:
			continue
		var l := _line(_out.get_packet_ip(), _out.get_packet_port(), (b[0] << 8 | b[1]) & 0x3FFF, now)
		if l:
			l.heard = now
			l.way.put_packet(b)
	for l in _lines.duplicate():
		while l.way.get_available_packet_count() > 0:
			var b: PackedByteArray = l.way.get_packet()
			if _out.set_dest_address(l.address, l.port) == OK:
				_out.put_packet(b)
		if now - l.heard > FORGET:
			l.way.close()
			_lines.erase(l)

func _line(address: String, port: int, mark: int, now: int) -> Line:
	var new_here := mark & NOBODY == NOBODY
	for l in _lines:
		if l.address == address and l.port == port:
			if not new_here:
				l.mark = mark
			return l
	if not new_here: # the same socket and the same place, only the address differs
		for l in _lines:
			if l.port == port and l.mark == mark and now - l.heard > QUIET:
				l.address = address
				moves += 1
				return l
		return null
	if _lines.size() >= MOST:
		return null
	var l := Line.new()
	l.address = address
	l.port = port
	if l.way.bind(0, "127.0.0.1") != OK or l.way.set_dest_address("127.0.0.1", _inside) != OK:
		return null
	_lines.append(l)
	return l
