extends "res://src/ui/hud/hud_part.gd"
## What to do next on the practice island: step, task, which key or button, and how often.

## step id -> [task, with keyboard and mouse, with fingers]
const TEXTS := {
	"walk": ["Walk to the ring", "W A S D to move, mouse to look around", "Left thumb: move, right thumb: look around"],
	"run": ["Run to the next ring", "Hold Shift while you walk forwards", "Tap the double arrow, then walk forwards"],
	"jump": ["Jump over the barrels", "Space", "Tap the arrows pointing up"],
	"duck": ["Duck under the beam", "Hold C and walk through", "Tap the arrow pointing down, then walk through"],
	"hook": ["Get timber from a tree", "Choose the hook with 1 and strike with the left mouse button", "Tap the hook, then the red button"],
	"rattler": ["Hit the dodos with the Rattler", "2, then hold the left mouse button. R reloads", "Tap the Rattler, then hold the red button"],
	"horn": ["Hit a dodo close by with the Blunderhorn", "3. Strong at close range, useless far away", "Strong at close range, useless far away"],
	"glass": ["Hit a dodo with the Longglass while aiming", "4, hold the right mouse button, stand still, shoot", "Tap the ring to aim, stand still, shoot"],
	"build": ["Build a wall, a ramp and a floor", "Q, E and F. Each costs 10 timber", "The three buttons at the bottom right"],
	"lay": ["Lay your egg", "G. It takes two seconds", "Tap the egg. It takes two seconds"],
	"kick": ["Kick the egg", "Just run into it", "Just run into it"],
	"carry": ["Hide your egg in the hut", "G picks it up, G puts it down in the ring", "Tap the egg to pick it up and to put it down in the ring"],
	"steal": ["Steal the egg of another dodo", "G picks it up. Put it down in the ring", "Pick it up with the egg button. Put it down in the ring"],
	"stomp": ["Land on the chick", "Jump and come down on top of it", "Jump and come down on top of it"],
	"hatch": ["Hatch from your egg", "Lay an egg if you have none. You will be knocked out in a moment", "Lay an egg if you have none. You will be knocked out in a moment"],
	"free": ["Practice as long as you like", "Ammunition and timber never run out. Esc ends the practice", "Ammunition and timber never run out"]}

var fingers := false
var _step := 0
var _of := 0
var _id := "walk"
var _count := 0
var _need := 1
var _shine := 0.0

func _init() -> void:
	super()
	place(Vector2(0.5, 0), Vector2(-310, 12), Vector2(620, 88))
	visible = false

func update(sim: Practice, dt: float) -> void:
	if sim.step != _step:
		_shine = 1.0
	_step = sim.step
	_of = Practice.STEPS.size() - 1
	_id = sim.id()
	_count = sim.count
	_need = sim.need
	_shine = move_toward(_shine, 0.0, dt * 1.6)
	refresh([_step, _count, fingers, int(_shine * 20), TranslationServer.get_locale()])

func _draw() -> void:
	var p := UiPaint.new()
	var free := _id == "free"
	p.panel(Rect2(4, 4, 612, 78), Color(UiTheme.PANEL_TOP.lerp(Look.LOOT.health, _shine * 0.7), 0.93), Color(UiTheme.PANEL_LOW.lerp(Look.LOOT.health, _shine * 0.5), 0.95), 16, 9, 4)
	p.flush(self)
	var line: String = tr(TEXTS[_id][2 if fingers else 1])
	var px := 18
	while px > 12 and UiTheme.width(line, px) > 560.0:
		px -= 1
	var small := []
	if not free:
		small.append([Vector2(52, 25), "%d / %d" % [_step + 1, _of], UiTheme.MUTED, false])
		small.append([Vector2(562, 25), "%d / %d" % [_count, _need] if _need > 1 else (tr("Tap: skip") if fingers else tr("N: skip")), UiTheme.MUTED, false])
	UiTheme.write_group(self, small, 16, 5)
	var title: String = tr(TEXTS[_id][0])
	var big := 25
	while big > 15 and UiTheme.width(title, big) > 410.0:
		big -= 1
	UiTheme.write_group(self, [[Vector2(310, 26), title, Color("ffd862"), false]], big, 6)
	UiTheme.write_group(self, [[Vector2(310, 57), line, UiTheme.PAPER, false]], px, 5)
