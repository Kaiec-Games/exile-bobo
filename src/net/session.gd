class_name Session
extends Node
## Connects one player to a match. This one runs the match itself; HostSession and GuestSession offer the same things:
## `sim` to look at, `me` to steer, `send()` to steer it.

var sim: MatchSim
var me: Actor

func open(map_seed: int, title: String, bot_level: int, practice := false) -> void:
	sim = Practice.new() if practice else MatchSim.new()
	add_child(sim)
	sim.setup(map_seed, PackedStringArray([title]) if title != "" else PackedStringArray(), bot_level)
	me = sim.actors[0]

func start() -> void:
	sim.start()

## Goes through the packet format even locally, so aiming feels the same as it will online.
func send(c: Command) -> void:
	c.tick = sim.tick
	me.cmd = Command.decode(c.encode())

func pause(on: bool) -> void:
	if not sim.over and sim.tick > 0:
		sim.running = not on
