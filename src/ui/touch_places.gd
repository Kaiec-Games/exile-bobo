class_name TouchPlaces
## Where the touch controls are and on which side the thumb looks around. Belongs to the profile.
## A place is measured from the nearest edges, so it suits screens of every shape: x from the left, or from the right
## if it is negative, y from the top, or from the bottom if it is negative. Camera cutouts are left out.

const STICK := "stick"
const RADIUS := {"fire": 64.0, "jump": 48.0, "aim": 42.0, "reload": 34.0, "ramp": 48.0, "wall": 48.0, "deck": 48.0, "egg": 40.0, "duck": 36.0, "run": 36.0, "pause": 26.0, STICK: 90.0}
## For looking with the right thumb. The egg is far from everything that is pressed in a fight.
const USUAL := {"fire": Vector2(-129, -235), "jump": Vector2(-79, -90), "aim": Vector2(-265, -218), "reload": Vector2(-236, -322), "ramp": Vector2(-194, -78),
	"wall": Vector2(-304, -78), "deck": Vector2(-414, -78), "egg": Vector2(74, -372), "duck": Vector2(-362, -192), "run": Vector2(-448, -246), "pause": Vector2(-232, 44), STICK: Vector2(165, -165)}
const STAYS := ["pause"]       # beside the map, whichever side looks
const MOVE_SHARE := 0.4        # of the width belongs to the stick

static func left() -> bool:
	return Menus.setting("touch_side") == "left"

## The part of the screen for looking around, full height.
static func view(size: Vector2) -> Rect2:
	return Rect2(0.0 if left() else size.x * MOVE_SHARE, 0, size.x * (1.0 - MOVE_SHARE), size.y)

static func at(b: String, size: Vector2, inset := Vector2.ZERO) -> Vector2:
	var own: Variant = Menus.setting("touch_places").get(b)
	var v: Vector2 = USUAL[b]
	if own is Vector2 and own.is_finite():
		v = own
	elif left():
		v = _mirrored(b, v)
	return clamped(b, Vector2(v.x + inset.x if v.x >= 0 else size.x - inset.y + v.x, v.y if v.y >= 0 else size.y + v.y), size, inset)

## The nearest place that is allowed: on the screen, the stick on its own side.
static func clamped(b: String, p: Vector2, size: Vector2, inset := Vector2.ZERO) -> Vector2:
	var r: float = RADIUS[b]
	var from := inset.x + r
	var till := size.x - inset.y - r
	if b == STICK:
		var look := view(size)
		if left(): from = maxf(from, look.end.x + r)
		else: till = minf(till, look.position.x - r)
	return Vector2((from + till) * 0.5 if till < from else clampf(p.x, from, till), clampf(p.y, r, maxf(r, size.y - r)))

static func put(b: String, p: Vector2, size: Vector2, inset := Vector2.ZERO) -> void:
	p = clamped(b, p, size, inset)
	var all: Dictionary = Menus.setting("touch_places").duplicate()
	all[b] = Vector2(p.x - inset.x if p.x < size.x * 0.5 else p.x - size.x + inset.y, p.y if p.y < size.y * 0.5 else p.y - size.y)
	Prefs.put("touch_places", all)

## The other thumb looks around; everything changes sides with it.
static func swap() -> void:
	var all: Dictionary = Menus.setting("touch_places").duplicate()
	for b in all:
		if all[b] is Vector2:
			all[b] = _mirrored(b, all[b])
	Prefs.put("touch_places", all)
	Prefs.put("touch_side", "right" if left() else "left")

static func reset() -> void:
	Prefs.put("touch_places", {})
	Prefs.put("touch_side", "right")

static func _mirrored(b: String, v: Vector2) -> Vector2:
	return v if b in STAYS else Vector2(-v.x, v.y)
