class_name Wire
## The state of a match as bytes, about 40 for each fighter and 15 for each egg or bomb.

const ALIVE := 1
const CHICK := 2
const AIMING := 4
const RUNNING := 8
const WET := 16
const GROUNDED := 32
const LAYING := 64
const RELOADING := 128

static func world(sim: MatchSim) -> PackedByteArray:
	var s := StreamPeerBuffer.new()
	s.put_u8(int(sim.running) | int(sim.over) << 1 | int(sim.rising) << 2 | int(sim.dry) << 3)
	s.put_u8(sim.stage)
	for f in [sim.time, sim.tide, sim.phase_left, sim.phase_length]:
		s.put_float(f)
	for a in sim.actors:
		_vector(s, a.global_position)
		for v in [a.velocity.x, a.velocity.y, a.velocity.z]:
			s.put_16(clampi(roundi(v * 256.0), -32768, 32767))
		s.put_u16(roundi(wrapf(a.yaw, 0, TAU) / TAU * 65535))
		s.put_16(roundi(clampf(a.pitch, -1.35, 1.35) / 1.35 * 32767))
		s.put_u8(roundi(a.low * 255))
		s.put_u8(int(a.alive) * ALIVE | int(a.chick) * CHICK | int(a.aiming) * AIMING | int(a.running) * RUNNING | int(a.in_water) * WET
			| int(a.grounded) * GROUNDED | int(a.laying > 0) * LAYING | int(a.reloading > 0) * RELOADING)
		s.put_u8(int(a.weapon) | a.tiers[a.weapon] << 4)
		s.put_u8(ceili(clampf(a.hp, 0, 200)))
		s.put_u8(ceili(clampf(a.armor, 0, 200)))
		s.put_u8(ceili(clampf(a.hatching, 0, 5) * 50))
		s.put_u8(a.kills)
		s.put_u8(a.place)
	for g in sim.eggs:
		s.put_u8(g.state | (g.carrier + 1) << 4)
		s.put_8(g.last_touch)
		s.put_u8(ceili(clampf(g.hp, 0, 200)))
		_vector(s, g.global_position)
	var bombs := sim.bombs.slice(0, 255)
	s.put_u8(bombs.size())
	for b in bombs:
		s.put_u16(b.id & 0xffff)
		s.put_u8(b.by)
		_vector(s, b.global_position)
	return s.data_array

static func read_world(s: StreamPeerBuffer, count: int) -> Dictionary:
	var flags := s.get_u8()
	var w := {"running": flags & 1 != 0, "over": flags & 2 != 0, "rising": flags & 4 != 0, "dry": flags & 8 != 0, "stage": s.get_u8(),
		"time": s.get_float(), "tide": s.get_float(), "phase_left": s.get_float(), "phase_length": s.get_float(), "actors": [], "eggs": [], "bombs": {}}
	for i in count:
		var a := {"pos": _get_vector(s), "vel": Vector3(s.get_16(), s.get_16(), s.get_16()) / 256.0, "yaw": wrapf(s.get_u16() / 65535.0 * TAU, -PI, PI),
			"pitch": s.get_16() / 32767.0 * 1.35, "low": s.get_u8() / 255.0, "flags": s.get_u8()}
		var w_ := s.get_u8()
		a.weapon = clampi(w_ & 15, 0, Rules.WEAPONS.size() - 1)
		a.tier = w_ >> 4
		a.hp = float(s.get_u8())
		a.armor = float(s.get_u8())
		a.hatching = s.get_u8() / 50.0
		a.kills = s.get_u8()
		a.place = s.get_u8()
		w.actors.append(a)
	for i in count:
		var b := s.get_u8()
		w.eggs.append({"state": b & 15, "carrier": clampi((b >> 4) - 1, -1, count - 1), "touch": s.get_8(), "hp": float(s.get_u8()), "pos": _get_vector(s)})
	for i in s.get_u8():
		var id := s.get_u16()
		var by := clampi(s.get_u8(), 0, count - 1)
		w.bombs[id] = [by, _get_vector(s)]
	return w

static func _vector(s: StreamPeerBuffer, v: Vector3) -> void:
	s.put_float(v.x)
	s.put_float(v.y)
	s.put_float(v.z)

static func _get_vector(s: StreamPeerBuffer) -> Vector3:
	return Vector3(s.get_float(), s.get_float(), s.get_float())

## The last commands together, so that a lost packet does not matter.
static func commands(list: Array[Command]) -> PackedByteArray:
	var b := PackedByteArray()
	for c in list:
		b.append_array(c.encode())
		var at := b.size()
		b.resize(at + 4)
		b.encode_float(at, c.seen)
	return b

static func read_commands(b: PackedByteArray) -> Array[Command]:
	var out: Array[Command] = []
	for i in mini(b.size() / (Command.SIZE + 4), 32):
		var at := i * (Command.SIZE + 4)
		var c := Command.decode(b.slice(at, at + Command.SIZE))
		c.seen = b.decode_float(at + Command.SIZE)
		if not is_finite(c.seen):
			c.seen = -1.0
		out.append(c)
	return out
