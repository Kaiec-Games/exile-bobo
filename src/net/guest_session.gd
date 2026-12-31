class_name GuestSession
extends Session
## Takes part in a match on another device.

const AGAIN := 8               # each packet repeats the last commands, in case one gets lost

var lan: Lan
var copy: Replica
var _tick := 0
var _recent: Array[Command] = []
var _quiet_since := Time.get_ticks_msec()

func open_match(l: Lan, info: Dictionary) -> void:
	lan = l
	lan.session = self
	copy = Replica.new()
	sim = copy
	add_child(sim)
	sim.setup(info.seed, info.titles, info.level, info.titles.size())
	me = sim.actors[info.you]
	copy.me = me

func start() -> void:
	_quiet_since = Time.get_ticks_msec()
	if lan:
		lan.to_host(Lan.Msg.READY, PackedByteArray([lan.round_no]))

func send(c: Command) -> void:
	_tick += 1
	c.tick = _tick
	var d := Command.decode(c.encode())
	d.seen = copy.shown_at()
	copy.push(d)
	_recent.append(d)
	if _recent.size() > AGAIN:
		_recent.pop_front()
	if lan:
		var b := PackedByteArray([lan.round_no])
		b.append_array(Wire.commands(_recent))
		lan.to_host(Lan.Msg.COMMANDS, b, Lan.STEER)
		lan.flush()

func pause(_on: bool) -> void:
	pass

## Seconds since the host was last heard.
func silence() -> float:
	return (Time.get_ticks_msec() - _quiet_since) / 1000.0

func receive(kind: int, b: PackedByteArray) -> void:
	_quiet_since = Time.get_ticks_msec()
	var s := StreamPeerBuffer.new()
	s.data_array = b
	var clock := s.get_u32()
	var batch := s.get_u32()
	if kind == Lan.Msg.EVENTS:
		copy.take_events(clock, batch, s.get_var())
		return
	var ack := s.get_u32()
	var state := Wire.read_world(s, sim.actors.size())
	state.clock = clock
	state.batch = batch
	state.ack = ack
	var own: Array = s.get_var()
	state.core = own[0]
	state.given = own[1]
	copy.take_state(state)
