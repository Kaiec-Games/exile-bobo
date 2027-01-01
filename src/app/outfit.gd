class_name Outfit
## How a dodo looks: [colour, second colour, pattern, hat, above the head, shoes, glasses, cape], numbers into the lists below.
## They are saved and sent to other devices, so only ever add at the end of a list.

enum { COLOUR, SECOND, PATTERN, HAT, ABOVE, SHOES, GLASSES, CAPE }

const COLOURS := [
	["Orange", Color("ff7a45")], ["Yellow", Color("ffc93c")], ["Red", Color("e8443f")], ["Pink", Color("ff7cc4")], ["Purple", Color("9a55e6")],
	["Dark blue", Color("2f4aa8")], ["Blue", Color("33a8e8")], ["Turquoise", Color("2cc6b4")], ["Poison green", Color("b2f22a")], ["Green", Color("6cc84a")],
	["Dark green", Color("2b7a45")], ["Red brown", Color("9a4a30")], ["White", Color("f6f3ea")], ["Black", Color("30344a")]]
const PATTERNS := ["One colour", "Belly", "Halves", "Trousers", "Stripes", "Spots", "Flowers", "Glowing"] # also the numbers in fighter.gdshader
const GLOW := 7              # has to be earned, see Profiles.glows
const HATS := ["Without", "Steel helmet", "Captain's cap", "Headscarf", "Pilot's cap", "Cooking pot", "Viking helmet", "Feathers", "Straw hat", "Top hat", "Crown", "Witch hat", "Unicorn horn", "Devil horns"]
const ABOVES := ["Without", "Halo", "Stars"]
const SHOE_NAMES := ["Without", "Big shoes"]
const GLASSES_NAMES := ["Without", "Monocle", "Round glasses"]
const CAPES := ["Without", "Superhero"]
const LISTS := [COLOURS, COLOURS, PATTERNS, HATS, ABOVES, SHOE_NAMES, GLASSES_NAMES, CAPES]
const DEFAULT := [0, 12, 0, 1, 0, 0, 0, 0]
## Colour and hat of the computer opponents, all well apart.
const BOTS := [[0, 1], [6, 2], [9, 3], [4, 4], [1, 5], [5, 6], [3, 7], [7, 8], [2, 8], [10, 2], [11, 5], [12, 4], [13, 7]]

static var worn := []            # by actor id, for the match on screen

## Whatever comes from a file or another device becomes a valid outfit.
static func clean(v: Variant) -> Array:
	var out := DEFAULT.duplicate()
	if v is Array:
		for i in mini(v.size(), LISTS.size()):
			if v[i] is int and v[i] >= 0 and v[i] < LISTS[i].size():
				out[i] = v[i]
	return out

## Outfits for everybody: people as they chose, the others in colours nobody else has.
static func cast(people: Array, total: int) -> Array:
	var out := people.map(clean)
	var taken := out.map(func(o: Array) -> int: return o[COLOUR])
	for q in BOTS:
		if out.size() < total and q[0] not in taken:
			out.append(_bot(q))
	return out

static func _bot(q: Array) -> Array:
	return [q[0], 12, 0, q[1], 0, 0, 0, 0]

static func random(glow := false) -> Array:
	var o := LISTS.map(func(l: Array) -> int: return randi() % l.size())
	if not glow:
		o[PATTERN] = randi() % GLOW
	return o

static func of(id: int) -> Array:
	return worn[id] if id < worn.size() else _bot(BOTS[id % BOTS.size()])

static func colour(id: int) -> Color:
	return COLOURS[of(id)[COLOUR]][1]

## The same for small signs on dark ground.
static func sign_colour(id: int) -> Color:
	var c := colour(id)
	return c.lerp(Color.WHITE, clampf(0.55 - c.get_luminance(), 0.0, 0.35))
