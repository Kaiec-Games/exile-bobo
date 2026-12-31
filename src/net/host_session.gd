class_name HostSession
extends Session
## The match everybody plays runs here. Sends its state 30 times a second and every event exactly once.

const EVERY := 2
const LOAD_TIME := 25.0
const ALREADY_SEEN := ["fire", "weapon", "reload", "jump", "laying", "trigger"] # the device of that fighter works these out itself

var lan: Lan
var clock := 0                 # runs on after the end, so that the last events still arrive
var waiting := true            # somebody is still loading
var _events: Array[Dictionary] = []
var _batch := 0
var _ready := {}
var _open := 0.0
var _begun := false
var _after := After.new()

class After extends Node:
	var act: Callable
	func _physics_process(_dt: float) -> void:
		act.call()

func open_match(l: Lan, info: Dictionary) -> void:
	lan = l
	lan.session = self
	sim = MatchSim.new()
	add_child(sim)
	sim.setup(info.seed, info.titles.slice(0, info.people), info.level, info.titles.size())
	me = sim.actors[0]
	sim.rewind = Rewind.new()
	for i in range(info.people, info.titles.size()):
		sim.actors[i].title = info.titles[i]
	for i in range(1, info.people):
		sim.actors[i].inbox = Inbox.new()
	if info.people == 1: # nobody came: a practice opponent stays a computer
		waiting = false
	sim.event.connect(_note)
	_after.act = _after_tick
	_after.process_physics_priority = 10
	add_child(_after)

func start() -> void:
	_begun = true

func pause(_on: bool) -> void:
	pass # others are playing

func _note(e: Dictionary) -> void:
	_events.append(e)

func ready_now(id: int) -> void:
	_ready[id] = true

func steer(id: int, b: PackedByteArray) -> void:
	var a := sim.actors[id]
	if a.inbox:
		for c in Wire.read_commands(b):
			a.inbox.put(c)

func left(id: int) -> void:
	if id < 0:
		return
	if sim.tick == 0:
		sim.actors[id].inbox = null
		_ready[id] = true
		_gone.append(id)
	else:
		sim.forfeit(sim.actors[id])

var _gone: Array[int] = []

func _after_tick() -> void:
	if not _begun or lan == null:
		return
	if sim.tick == 0 and not sim.running:
		_open += get_physics_process_delta_time()
		for p in lan.people:
			if p.peer and p.actor > 0 and not _ready.has(p.actor) and _open < LOAD_TIME:
				return
		waiting = false
		sim.start()
		for id in _gone:
			sim.forfeit(sim.actors[id])
	clock += 1
	sim.rewind.keep(clock, sim.actors)
	var news := not _events.is_empty()
	if news:
		_batch += 1
	if not news and clock % EVERY != 0:
		return
	var world := Wire.world(sim)
	for p in lan.people:
		if p.peer == null or p.actor < 0:
			continue
		if news:
			var mine := _events.filter(func(e): return not (e.type in ALREADY_SEEN and e.actor == p.actor) and not (e.type == "impact" and e.by == p.actor))
			var s := _head()
			s.put_var(mine)
			lan._send(p.peer, Lan.Msg.EVENTS, s.data_array)
		var a := sim.actors[p.actor]
		var t := _head()
		t.put_u32(a.inbox.ack if a.inbox else 0)
		t.put_data(world)
		t.put_var([a.core(), [a.hp, a.armor, a.timber, a.safe]])
		lan._send(p.peer, Lan.Msg.STATE, t.data_array, Lan.LATEST)
	_events.clear()
	lan.flush()

func _head() -> StreamPeerBuffer:
	var s := StreamPeerBuffer.new()
	s.put_u8(lan.round_no)
	s.put_u32(clock)
	s.put_u32(_batch)
	return s
