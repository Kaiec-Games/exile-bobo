class_name Inbox
extends RefCounted
## Commands of a player on another device, one per tick of that device. They arrive unevenly, so a few are kept in reserve.

const LEAST := 2
const MOST := 8
const PATIENCE := 15         # ticks without a command after which the fighter just stands there

var ack := 0                 # last command that was carried out
var _queue: Array[Command] = []
var _last := 0
var _want := LEAST           # reserve before going on after a gap
var _waiting := true
var _dry := 0
var _calm := 0
var _idle := Command.new()

func put(c: Command) -> void:
	if c.tick <= _last:
		return
	_last = c.tick
	_queue.append(c)
	if _queue.size() > 60:
		_queue.pop_front()

func take() -> Array[Command]:
	var out: Array[Command] = []
	if _queue.is_empty() or (_waiting and _queue.size() < _want and _dry < PATIENCE):
		if not _waiting:
			_waiting = true
			_want = mini(_want + 1, MOST)
		_calm = 0
		_dry += 1
		if _dry > PATIENCE:
			out.append(_idle)
		return out
	_waiting = false
	_dry = 0
	_calm += 1
	if _calm > 300:
		_calm = 0
		_want = maxi(_want - 1, LEAST)
	var spare := _queue.size() - _want
	for i in mini(1 if spare <= 2 else (2 if spare <= 10 else 4), _queue.size()):
		var c: Command = _queue.pop_front()
		out.append(c)
		ack = c.tick
	_idle.yaw = out[-1].yaw
	_idle.pitch = out[-1].pitch
	return out
