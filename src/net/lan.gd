class_name Lan
extends Node
## A game in the local network: one device hosts, up to seven others join. No server, no internet.
## Before a match it keeps the list of people; during one it hands packets to the session.

signal changed                  # people, or whether we are connected
signal started(info: Dictionary) # {round, seed, titles, looks, people, level, you}
signal closed(why: String)      # joined and lost, or could not join; the text is English and goes through tr()

const PORT := 47811
const PROTO := 4                # other versions are listed but cannot be joined
const MOST := 8

enum { OFF, HOST, JOINING, GUEST }
enum Msg { HELLO, LOBBY, START, READY, EVENTS, STATE, COMMANDS, PING, BYE, MAPS } # PING, BYE: only Online. Versions before 0.12 ignore MAPS.
enum Why { LEFT, FULL, VERSION, SILENT }
const RELIABLE := 0             # channels
const LATEST := 1
const STEER := 2

var role := OFF
var people: Array[Dictionary] = [] # host: {name, peer, actor}; the first one is the host. Guests only have names.
var busy := false               # a match is running
var session: Node               # HostSession or GuestSession
var finder := Finder.new()
var round_no := 0
var map := 0                    # what the host has chosen, see Maps
var _net: ENetConnection
var _door: Door                 # host: where guests come in
var _host: ENetPacketPeer       # guest: the way to the host
var _patience := 0.0
var _port := PORT
var _id := 0

func _init() -> void:
	process_physics_priority = -11 # what arrived counts for this tick
	add_child(finder)

func _exit_tree() -> void:
	leave()

static func clean(s: String) -> String:
	var out := ""
	for c in s:
		if c.unicode_at(0) >= 32 and c.unicode_at(0) != 127:
			out += c
	return out.strip_edges().left(16)

## What this device is called for others. Never the name its owner gave to it.
static func own_name() -> String:
	var n := clean(Menus.setting("name"))
	return n if n != "" else ("Steam Deck" if Device.deck else ("Dodo" if Device.web else OS.get_name()))

## ---- host ----
func host() -> bool:
	leave()
	_net = ENetConnection.new()
	if _net.create_host_bound("127.0.0.1", 0, MOST + 4, 3) != OK:
		_net = null
		return false
	for i in 5: # another copy on this device may have the usual one
		_port = PORT + i
		_door = Door.new()
		if _door.open(_port, _net.get_local_port()):
			role = HOST
			_id = randi()
			people = [{"name": own_name(), "look": Profiles.outfit(), "peer": null, "actor": 0}]
			_tell_lobby()
			return true
	_door = null
	_net.destroy()
	_net = null
	return false

func _announce(what: Dictionary) -> void:
	finder.announce(what)

## Look for games in this network.
func search(on_: bool) -> void:
	finder.search(on_)

func set_busy(on: bool) -> void:
	if role == HOST and busy != on:
		busy = on
		_tell_lobby()

func _tell_lobby() -> void:
	var names := PackedStringArray()
	for p in people:
		names.append(p.name)
	for p in people:
		if p.peer:
			_send(p.peer, Msg.LOBBY, var_to_bytes([names, busy]))
	_tell_map()
	_announce({"id": _id, "name": people[0].name, "port": _port, "people": people.size(), "most": MOST, "busy": busy})
	changed.emit()

## Maps that everybody here can play. Guests say how many they know; older versions say nothing and only have the island.
func maps_known() -> int:
	var n := Maps.LIST.size()
	for p in people:
		n = mini(n, p.get("maps", 1) if p.get("peer") else n)
	return n

func choose_map(choice: int) -> void:
	map = choice
	if role == HOST:
		_tell_map()

func _tell_map() -> void:
	for p in people:
		if p.peer:
			_send(p.peer, Msg.MAPS, PackedByteArray([map + 1, 0]))

## Everybody who is here now plays; bots: fill up with computer opponents.
func begin(map_seed: int, bots: bool, level: int) -> void:
	if role != HOST:
		return
	round_no = (round_no + 1) & 255
	busy = true
	var titles := PackedStringArray()
	for i in people.size():
		people[i].actor = i
		titles.append(people[i].name)
	var names := MatchSim.BOT_NAMES.duplicate()
	names.shuffle()
	while titles.size() < (MOST if bots else 2):
		titles.append(names.pop_back())
	var info := {"round": round_no, "seed": map_seed, "titles": titles, "looks": Outfit.cast(people.map(func(p: Dictionary) -> Array: return p.look), titles.size()), "people": people.size(), "level": level}
	for p in people:
		if p.peer:
			info.you = p.actor
			_send(p.peer, Msg.START, var_to_bytes(info))
	flush()
	info.you = 0
	_tell_lobby()
	started.emit(info)

func _turn_away(peer: Object, why: int) -> void:
	(peer as ENetPacketPeer).peer_disconnect_later(why)

func _joined(peer: Object, b: PackedByteArray) -> void:
	if b.size() < 2 or b.decode_u16(0) != PROTO:
		_turn_away(peer, Why.VERSION)
		return
	if people.size() >= MOST:
		_turn_away(peer, Why.FULL)
		return
	if _person(peer):
		return
	var hello: Variant = bytes_to_var(b.slice(2, 300))
	if not hello is Array or hello.size() != 2 or not hello[0] is String:
		return
	var wish := clean(hello[0])
	if wish == "":
		wish = "?"
	var name_ := wish
	var n := 2
	while people.any(func(p): return p.name == name_):
		name_ = "%s %d" % [wish.left(14), n]
		n += 1
	people.append({"name": name_, "look": Outfit.clean(hello[1]), "peer": peer, "actor": -1})
	_tell_lobby()

func _person(peer: Object) -> Dictionary:
	for p in people:
		if p.get("peer") == peer:
			return p
	return {}

## ---- guest ----
func join(address: String, port := PORT) -> void:
	leave()
	_net = ENetConnection.new()
	if not address.is_valid_ip_address() or _net.create_host(1, 3) != OK:
		_net = null
		closed.emit("This address does not work")
		return
	_host = _net.connect_to_host(address, port, 3)
	if _host == null:
		_net = null
		closed.emit("This address does not work")
		return
	role = JOINING
	_patience = 6.0
	changed.emit()

func _greet() -> void:
	map = 0
	to_host(Msg.HELLO, _hello())
	to_host(Msg.MAPS, PackedByteArray([Maps.LIST.size(), 0]))

## The first thing a guest says.
func _hello() -> PackedByteArray:
	return PackedByteArray([PROTO & 255, PROTO >> 8]) + var_to_bytes([own_name(), Profiles.outfit()])

## ---- both ----
func leave() -> void:
	if session:
		session.lan = null
		session = null
	_hang_up()
	people = []
	busy = false
	if role == HOST:
		_announce({})
	role = OFF

func _hang_up() -> void:
	if _net:
		for p in _net.get_peers():
			p.peer_disconnect_now(Why.LEFT)
		flush()
		_net.destroy()
	if _door:
		_door.finish()
	_door = null
	_net = null
	_host = null

func on() -> bool:
	return role != OFF

func latency() -> int:
	return int(_host.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)) if role == GUEST else 0

func _give_up(why: String) -> void:
	leave()
	closed.emit(why)

func _send(to: Object, kind: Msg, b: PackedByteArray, channel := RELIABLE) -> void:
	var peer := to as ENetPacketPeer
	if peer == null or peer.get_state() != ENetPacketPeer.STATE_CONNECTED:
		return
	var out := PackedByteArray([kind])
	out.append_array(b)
	peer.send(channel, out, ENetPacketPeer.FLAG_RELIABLE if channel == RELIABLE else 0)

func to_host(kind: Msg, b: PackedByteArray, channel := RELIABLE) -> void:
	_send(_host, kind, b, channel)

func flush() -> void:
	if _net:
		_net.flush()
	if _door:
		_door.pump()

func _process(_dt: float) -> void:
	if _door:
		_door.pump() # waits for no tick

func _physics_process(dt: float) -> void:
	if _net == null:
		return
	if role == JOINING:
		_patience -= dt
		if _patience <= 0:
			_give_up("No answer")
			return
	if _door:
		_door.pump()
	while _net:
		var e := _net.service(0)
		match e[0]:
			ENetConnection.EVENT_CONNECT:
				# loading the island may keep a phone busy for some seconds
				(e[1] as ENetPacketPeer).set_timeout(32, 10000, 20000)
				if role == JOINING:
					_greet()
			ENetConnection.EVENT_DISCONNECT:
				_lost(e[1], e[2])
			ENetConnection.EVENT_RECEIVE:
				var b: PackedByteArray = (e[1] as ENetPacketPeer).get_packet()
				if b.size() > 1 or (b.size() == 1 and b[0] == Msg.HELLO):
					_receive(e[1], b[0], b.slice(1))
			_:
				if _door:
					_door.pump() # what ENet itself had to say
				return

func _lost(peer: Object, code: int) -> void:
	if role == HOST:
		var p := _person(peer)
		if p:
			people.erase(p)
			if session:
				session.left(p.actor)
			_tell_lobby()
		return
	var why := "The connection was lost"
	if role == JOINING:
		why = "No answer"
	if code == Why.FULL:
		why = "This game is full"
	elif code == Why.VERSION:
		why = "The other device has a different version"
	elif role == GUEST and code != Why.SILENT and not _host_silent():
		why = "The host has closed the game"
	_give_up(why)

func _host_silent() -> bool:
	return session != null and session.silence() > 3.0

func _receive(peer: Object, kind: int, b: PackedByteArray) -> void:
	if role == HOST:
		if kind == Msg.HELLO:
			_joined(peer, b)
			return
		var p := _person(peer)
		if p and kind == Msg.MAPS:
			p.maps = maxi(b[0], 1)
			changed.emit()
			return
		if p and session and p.actor >= 0 and b[0] == round_no:
			match kind:
				Msg.READY: session.ready_now(p.actor)
				Msg.COMMANDS: session.steer(p.actor, b.slice(1))
		return
	match kind:
		Msg.LOBBY:
			var v: Variant = bytes_to_var(b)
			if v is Array and v.size() == 2 and v[0] is PackedStringArray:
				people = []
				for n in v[0]:
					people.append({"name": clean(n)})
				busy = v[1]
				role = GUEST
				changed.emit()
		Msg.MAPS:
			map = b[0] - 1
			if role == GUEST:
				changed.emit()
		Msg.START:
			var v: Variant = bytes_to_var(b)
			if v is Dictionary and v.get("titles") is PackedStringArray and v.titles.size() in range(2, MOST + 1) and v.get("you") is int and v.you in range(v.titles.size()) and v.get("seed") is int:
				v.looks = Outfit.cast(v.looks if v.get("looks") is Array else [], v.titles.size())
				round_no = v.round
				started.emit(v)
		Msg.EVENTS, Msg.STATE:
			if session and b[0] == round_no:
				session.receive(kind, b.slice(1))
