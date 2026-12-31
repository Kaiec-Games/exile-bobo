class_name Command
extends RefCounted
## What one actor wants to do in one tick. Keyboard, bots and network players all produce exactly this.

const JUMP := 1
const FIRE := 2
const AIM := 4               # with bombs in hand: the trigger
const RELOAD := 8
const EGG := 16             # lay, pick up or put down; acts once per press
const RUN := 32             # while held
const DUCK := 64            # while held
const SIZE := 12

var tick := 0
var seen := -1.0            # network: which moment of the match the player saw, in ticks of the host; travels separately
var move := Vector2.ZERO    # x right, y forward, length up to 1
var yaw := 0.0
var pitch := 0.0
var buttons := 0
var weapon := -1            # weapon to switch to, -1 keeps the current one
var build := Rules.Kind.NONE # piece being placed; keeps placing while held

func has(b: int) -> bool:
	return buttons & b != 0

func encode() -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(SIZE)
	b.encode_u32(0, tick)
	b.encode_s8(4, roundi(clampf(move.x, -1, 1) * 127))
	b.encode_s8(5, roundi(clampf(move.y, -1, 1) * 127))
	b.encode_u16(6, roundi(wrapf(yaw, 0, TAU) / TAU * 65535))
	b.encode_s16(8, roundi(clampf(pitch, -1.35, 1.35) / 1.35 * 32767))
	b.encode_u8(10, buttons)
	b.encode_u8(11, (weapon + 1) | (build << 4))
	return b

static func decode(b: PackedByteArray) -> Command:
	if b.size() != SIZE:
		return null
	var c := Command.new()
	c.tick = b.decode_u32(0)
	c.move = (Vector2(b.decode_s8(4), b.decode_s8(5)) / 127.0).limit_length(1.0)
	c.yaw = wrapf(b.decode_u16(6) / 65535.0 * TAU, -PI, PI)
	c.pitch = clampf(b.decode_s16(8) / 32767.0, -1, 1) * 1.35
	c.buttons = b.decode_u8(10) & 127
	c.weapon = clampi((b.decode_u8(11) & 15) - 1, -1, Rules.WEAPONS.size() - 1)
	c.build = clampi(b.decode_u8(11) >> 4, 0, 3) as Rules.Kind
	return c
