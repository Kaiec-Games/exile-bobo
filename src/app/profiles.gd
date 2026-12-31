class_name Profiles
## Several people on one device. Name, look, results and controls belong to a profile (Prefs.PERSONAL), the rest to the device.

const MOST := 8

static func list() -> Array:
	return Prefs.value("profiles", [1])

static func current() -> int:
	return Prefs.profile

static func title(id: int) -> String:
	var n: String = Prefs.value_of(id, "name", "")
	return n if n.strip_edges() != "" else TranslationServer.translate("Player %d") % id

static func outfit(id := current()) -> Array:
	return Outfit.clean(Prefs.value_of(id, "outfit", Outfit.DEFAULT))

static func choose(id: int) -> void:
	Prefs.use(id)
	Bindings.reload()

## A new one starts with a look of its own.
static func add() -> int:
	var all := list().duplicate()
	var id := 1
	while id in all:
		id += 1
	var taken := all.map(func(i: int) -> int: return outfit(i)[Outfit.COLOUR])
	all.append(id)
	Prefs.put("profiles", all)
	choose(id)
	var look := Outfit.random()
	while look[Outfit.COLOUR] in taken:
		look[Outfit.COLOUR] = randi() % Outfit.COLOURS.size()
	Prefs.put("outfit", look)
	return id

static func remove(id: int) -> void:
	var all := list().filter(func(i: int) -> bool: return i != id)
	if all.is_empty():
		return
	Prefs.put("profiles", all)
	Prefs.forget(id)
	if id == current():
		choose(all[0])
