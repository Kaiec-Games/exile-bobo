class_name Maps
## The list of maps. A match is still one number: the map sits above the 31 bits of the seed, so 0 (the island) stays what
## it always was and older versions can play along there. Only ever add at the end: the numbers are saved and sent.

const RANDOM := -1
const SHIFT := 32
const LIST := [
	["island", "Island", "Wide and open, with villages, a lighthouse and a wreck. Different every time."],
	["labyrinth", "Labyrinth", "High walls around an arena. The ways are different every time."],
	["town", "Town", "Houses with up to five storeys, open roofs and footbridges."],
	["fortress", "Fortress", "A castle with towers, galleries and a keep."],
	["gorge", "Gorge", "Three ways between two ends. The middle one floods first."],
	["atoll", "Atoll", "Nine small islands joined by footbridges."],
	["yard", "Building yard", "Small and flat, and everybody starts with plenty of timber."]]
const PLANS := [null, preload("res://src/sim/maps/labyrinth.gd"), preload("res://src/sim/maps/town.gd"), preload("res://src/sim/maps/fortress.gd"),
	preload("res://src/sim/maps/gorge.gd"), preload("res://src/sim/maps/atoll.gd"), preload("res://src/sim/maps/yard.gd")]

static func title(map: int) -> String:
	return "Random" if map < 0 or map >= LIST.size() else LIST[map][1]

static func about(map: int) -> String:
	return "Another map each time." if map < 0 or map >= LIST.size() else LIST[map][2]

static func join(map: int, s: int) -> int:
	return s | map << SHIFT

static func of(s: int) -> int:
	return s >> SHIFT if s >= 0 and s >> SHIFT < LIST.size() else 0

static func plan(s: int) -> Plan:
	var map := of(s)
	return PLANS[map].new() if map > 0 else null

## What is really played: the choice, or one of those that everybody knows; not the last one again.
static func pick(choice: int, known := LIST.size(), last := -1) -> int:
	known = clampi(known, 1, LIST.size())
	if choice >= 0:
		return choice if choice < known else 0
	var all := range(known)
	if known > 1:
		all.erase(last)
	return all.pick_random()
