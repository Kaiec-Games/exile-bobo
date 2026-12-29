class_name Texts
## German texts. The English text in the code is the key; other languages fall back to it.

const DE := {
	# menus
	"Be the last one left on a sinking island.": "Bleib als Letzter auf der sinkenden Insel.",
	"Play": "Spielen", "Play again": "Noch einmal", "How to play": "Anleitung", "Settings": "Einstellungen", "Quit": "Beenden",
	"Licenses": "Lizenzen", "Back": "Zurück", "Menu": "Menü", "Continue": "Weiter", "End match": "Runde beenden", "Paused": "Pause",
	"Matches won: %d of %d": "Gewonnene Runden: %d von %d",
	"You won": "Gewonnen",
	"Place": "Platz", "Knocked out": "Besiegt", "Time": "Zeit", "%s won": "%s hat gewonnen",
	# settings
	"Graphics": "Grafik", "Sound": "Ton", "Controls": "Steuerung", "Game": "Spiel",
	"Level": "Qualität", "Auto": "Auto", "Low": "Niedrig", "Medium": "Mittel", "High": "Hoch",
	"3D resolution": "3D-Auflösung", "Display": "Anzeige", "Window": "Fenster", "Full screen": "Vollbild",
	"Frame limit": "Bildratenlimit", "Display rate": "Wie Bildschirm", "Unlimited": "Unbegrenzt",
	"Show frame rate": "Bildrate anzeigen", "Off": "Aus", "On": "An",
	"Effects volume": "Geräusche", "Music volume": "Musik",
	"Loading": "Lädt …", "Look speed": "Umsehen: Tempo", "Turn the device sideways": "Bitte das Gerät quer halten",
	"Left thumb: move": "Linker Daumen: laufen", "Right thumb: look around": "Rechter Daumen: umsehen", "Tap a weapon to choose it": "Waffe antippen: wählen",
	"Mouse speed": "Mausempfindlichkeit", "Invert vertical look": "Blick vertikal umkehren",
	"Opponents": "Gegner", "Easy": "Leicht", "Normal": "Normal", "Hard": "Schwer",
	"Language": "Sprache", "Automatic": "Automatisch",
	"Opponent strength counts from the next match.": "Die Gegnerstärke gilt ab der nächsten Runde.",
	# how to play
	"Move": "Laufen", "Mouse": "Maus", "Look around": "Umsehen", "Space": "Leertaste", "Jump": "Springen",
	"Left click": "Linksklick", "Shoot or strike": "Schießen oder schlagen", "Right click": "Rechtsklick", "Aim": "Zielen",
	"Choose weapon": "Waffe wählen", "Reload": "Nachladen", "Pause": "Pause",
	"Sail (wall)": "Segel (Wand)", "Gangway (ramp)": "Steg (Rampe)", "Raft (floor)": "Floß (Boden)",
	"Goal": "Ziel", "You play against 7 computer opponents. The last one left wins.": "Du spielst gegen 7 Computergegner. Wer zuletzt übrig ist, gewinnt.",
	"Tide": "Flut", "The sea rises in stages. It costs health and takes every egg it reaches.": "Das Meer steigt in Stufen. Es kostet Leben und nimmt jedes Ei mit, das es erreicht.",
	"Egg": "Ei", "Egg: lay, pick up, put down": "Ei: legen, aufheben, absetzen",
	"You have one egg. Knocked out, you hatch from it as a chick. Without an egg you are extinct.": "Du hast ein Ei. Wirst du besiegt, schlüpfst du daraus als Küken. Ohne Ei bist du ausgestorben.",
	"Hiding": "Verstecken", "Everyone near hears you lay. Carry the egg elsewhere, but you cannot fight or build with it.": "Wer in der Nähe ist, hört dich legen. Du kannst das Ei wegtragen, aber dabei weder kämpfen noch bauen.",
	"Building": "Bauen", "Sail protects, gangway leads up, raft is a floor. Each costs 10 timber.": "Segel schützt, Steg führt nach oben, Floß ist ein Boden. Jedes kostet 10 Holz.",
	"Timber": "Holz", "Strike trees, boats and barrels with the hook.": "Schlage mit dem Haken auf Bäume, Boote und Fässer.",
	"Buoys": "Bojen", "Blue: armor. Green: health. Brown: timber. Others: weapons.": "Blau: Rüstung. Grün: Leben. Braun: Holz. Andere: Waffen.",
	# match: eggs
	"Lay your egg": "Ei legen", "Laying": "Ei wird gelegt", "Put the egg down": "Ei absetzen", "Pick up your egg": "Dein Ei aufheben",
	"Take the egg of %s": "Ei von %s nehmen", "Your egg is hatching": "Dein Ei schlüpft gleich", "Second life": "Zweites Leben",
	"%s has hatched": "%s ist geschlüpft", "%s has your egg": "%s hat dein Ei", "Your egg is gone": "Dein Ei ist verloren",
	"You destroyed the egg of %s": "Du hast das Ei von %s zerstört", "You are extinct": "Du bist ausgestorben", "%s is extinct": "%s ist ausgestorben",
	# match
	"Tide rising": "Flut steigt", "Tide rises in": "Flut in", "The tide is rising!": "Die Flut steigt!",
	"Get out of the water": "Raus aus dem Wasser", "Watching %s": "Du siehst %s zu",
	"You knocked out %s": "Du hast %s besiegt", "%s knocked you out": "%s hat dich besiegt", "%s knocked out %s": "%s hat %s besiegt",
	"The tide took %s": "Die Flut hat %s erwischt", "The tide took you": "Die Flut hat dich erwischt",
	"+%d timber": "+%d Holz", "+%d armor": "+%d Rüstung", "+%d health": "+%d Leben", "%s (%s)": "%s (%s)",
	"Not enough timber": "Zu wenig Holz",
	"Sail": "Segel", "Gangway": "Steg", "Raft": "Floß",
	"Hook": "Haken", "Rattler": "Rassler", "Blunderhorn": "Donnerhorn", "Longglass": "Fernrohr",
	"Tin": "Zinn", "Coral": "Koralle", "Pearl": "Perle",
}

static var _installed := false

static func install() -> void:
	if _installed:
		return
	_installed = true
	var t := Translation.new()
	t.locale = "de"
	for k in DE:
		t.add_message(k, DE[k])
	TranslationServer.add_translation(t)
