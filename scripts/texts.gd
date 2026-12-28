class_name Texts
## German texts. The English text in the code is the key; other languages fall back to it.

const DE := {
	# menus
	"The sea keeps rising. Build upwards and be the last one left.": "Das Meer steigt immer weiter. Baue nach oben und bleib als Letzter übrig.",
	"Play": "Spielen", "Play again": "Noch einmal", "How to play": "Anleitung", "Settings": "Einstellungen",
	"Licenses": "Lizenzen", "Back": "Zurück", "Menu": "Menü", "Continue": "Weiter", "End match": "Runde beenden", "Paused": "Pause",
	"Won %d of %d matches": "%d von %d Runden gewonnen",
	"You won": "Gewonnen", "You are out": "Ausgeschieden",
	"Place %d of 8": "Platz %d von 8", "%d beaten": "%d besiegt", "%s won": "%s hat gewonnen",
	# settings
	"Sound": "Ton", "On": "An", "Off": "Aus", "Look speed": "Umsehen", "Slow": "Langsam", "Normal": "Normal", "Fast": "Schnell",
	"Opponents": "Gegner", "Easy": "Leicht", "Hard": "Schwer",
	# how to play
	"Goal": "Ziel", "You play against 7 computer opponents. The last one left wins.": "Du spielst gegen 7 Computergegner. Wer zuletzt übrig ist, gewinnt.",
	"Tide": "Flut", "The sea rises in stages. Being in the water costs health.": "Das Meer steigt in Stufen. Im Wasser verlierst du Leben.",
	"Move": "Bewegen", "Left thumb walks, right thumb looks around.": "Der linke Daumen läuft, der rechte sieht sich um.",
	"WASD walks, the mouse looks. Q sail, E gangway, F raft, 1-4 weapons, R reload.": "WASD läuft, die Maus sieht sich um. Q Segel, E Steg, F Floß, 1-4 Waffen, R Nachladen.",
	"Build": "Bauen", "Sail protects, gangway leads up, raft is a floor. Each costs 10 timber.": "Segel schützt, Steg führt nach oben, Floß ist ein Boden. Jedes kostet 10 Holz.",
	"Timber": "Holz", "Use the hook on kelp and wrecks.": "Schlage mit dem Haken auf Tang und Wracks.",
	"Buoys": "Bojen", "Blue: armor. Green: health. Brown: timber. Others: weapons.": "Blau: Schutz. Grün: Leben. Braun: Holz. Andere: Waffen.",
	# match
	"You": "Du", "you": "dich",
	"Tide rising": "Flut steigt", "Tide rises in %d": "Flut in %d", "The tide is rising!": "Die Flut steigt!",
	"%d left": "%d übrig", "timber": "Holz", "timber %d": "Holz %d", "Get out of the water": "Raus aus dem Wasser",
	"%s beat %s": "%s hat %s besiegt", "You beat %s": "Du hast %s besiegt",
	"The tide took %s": "Die Flut hat %s erwischt",
	"+%d timber": "+%d Holz", "+%d armor": "+%d Schutz", "+%d health": "+%d Leben",
	"Not enough timber: use the hook on kelp and wrecks": "Zu wenig Holz: Schlage mit dem Haken auf Tang und Wracks",
	"Sail": "Segel", "Gangway": "Steg", "Raft": "Floß",
	"Hook": "Haken", "Rattler": "Rassler", "Blunderhorn": "Donnerhorn", "Longglass": "Fernglas", "Horn": "Horn", "Glass": "Glas",
	"Tin": "Zinn", "Coral": "Koralle", "Pearl": "Perle",
	# licenses
	"Font": "Schrift", "Game engine": "Spiel-Engine", "This app": "Diese App",
}

static func install() -> void:
	var t := Translation.new()
	t.locale = "de"
	for k in DE:
		t.add_message(k, DE[k])
	TranslationServer.add_translation(t)
