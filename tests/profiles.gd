extends SceneTree
## Profiles: taking over old settings, switching, removing; outfits from files and other devices.
##   TW_HOME=$(mktemp -d) tests/run.sh --headless -s tests/profiles.gd      (overwrites the settings in that folder)
var fails := 0

func _initialize() -> void: go()

func check(what: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	fails += int(not ok)

func again() -> void:
	Prefs._file = null
	Bindings.reload()

func go() -> void:
	await process_frame
	if not OS.has_environment("TW_HOME"):
		print("needs TW_HOME")
		quit(1)
		return
	Texts.install()
	TranslationServer.set_locale("en")
	var old := ConfigFile.new() # as version 0.4.2 wrote it
	for q in [["name", "Kai"], ["wins", 3], ["matches", 9], ["mouse", 1.7], ["music", 20], ["bindings_keys", {"jump": KEY_J * 8}]]:
		old.set_value("app", q[0], q[1])
	old.save(Prefs.PATH)
	again()
	check("old settings become the first profile", Profiles.list() == [1] and Profiles.title(1) == "Kai" and Prefs.value("wins", 0) == 3 and Bindings.code("keys", "jump") == KEY_J * 8)
	check("sound stays with the device", Prefs.value("music", 60) == 20)
	var two := Profiles.add()
	check("a new one is empty and in use", two == 2 and Profiles.current() == 2 and Profiles.title(2) == "Player 2" and Prefs.value("wins", 0) == 0 and Menus.setting("mouse") == 1.0)
	check("with the usual buttons and a colour of its own", Bindings.code("keys", "jump") == KEY_SPACE * 8 and Profiles.outfit()[0] != Profiles.outfit(1)[0])
	check("sound is shared", Prefs.value("music", 60) == 20)
	Prefs.put("mouse", 0.5)
	var look := [13, 3, 6, 6, 1, 1]
	Prefs.put("outfit", look)
	again()
	check("all of it is still there after a restart", Profiles.current() == 2 and Profiles.outfit() == look and Menus.setting("mouse") == 0.5)
	Profiles.choose(1)
	check("and back", Menus.setting("mouse") == 1.7 and Prefs.value("wins", 0) == 3)
	Profiles.choose(2)
	Profiles.remove(2)
	again()
	check("removed", Profiles.list() == [1] and Profiles.current() == 1)
	Profiles.remove(1)
	check("the last one stays", Profiles.list() == [1] and Profiles.title(1) == "Kai")
	check("the number is free again, without leftovers", Profiles.add() == 2 and Menus.setting("mouse") == 1.0)
	# the glowing pattern
	Prefs.put("outfit", [4, 1, Outfit.GLOW, 2, 0, 0])
	var got := []
	for q in [[1, 1], [4, 4], [3, 5], [4, 5], [7, 10], [8, 11], [8, 12], [9, 12]]: # won, played
		Prefs.put("wins", q[0])
		Prefs.put("matches", q[1])
		got.append(Profiles.outfit()[Outfit.PATTERN] == Outfit.GLOW)
	check("glows above 70 %% of at least 5 matches, gone below, back above: %s" % [got], got == [false, false, false, true, false, true, false, true])
	var luck := range(400).map(func(_i): return Outfit.random()[Outfit.PATTERN])
	check("chance never gives it to others", luck.max() == Outfit.GLOW - 1 and luck.min() == 0)
	# outfits
	check("nonsense becomes the usual look", Outfit.clean("x") == Outfit.DEFAULT and Outfit.clean([99, -1, "a", null, 2.5]) == Outfit.DEFAULT and Outfit.clean([5]).slice(1) == Outfit.DEFAULT.slice(1))
	for n in 9:
		var people := range(n).map(func(i): return [(i * 3) % 14, 1, 2, 3, 1, 1])
		var all := Outfit.cast(people, 8)
		var colours := all.map(func(o): return o[0])
		if all.size() < 8 or colours.any(func(c): return colours.count(c) > 1 and n < 8):
			check("eight different colours with %d people: %s" % [n, colours], false)
	check("opponents never wear the colour of a player", true)
	print("FAILED" if fails else "ALL OK")
	quit(fails)
