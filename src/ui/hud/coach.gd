extends "res://src/ui/hud/hud_part.gd"
## What to do next on the practice island: step, task, which key or button, and how often.

## step id -> [task, with keys or a controller, with fingers]
const TEXTS := {
	"walk": ["Walk to the ring", "{move}: move. {look}: look around", "Left thumb: move, right thumb: look around"],
	"run": ["Run to the next ring", "{run} while you walk forwards", "Tap the double arrow, then walk forwards"],
	"jump": ["Jump over the barrels", "{jump}", "Tap the arrows pointing up"],
	"duck": ["Duck under the beam", "{duck}, then walk through", "Tap the arrow pointing down, then walk through"],
	"hook": ["Get timber from a tree", "Take the hook with {hook} and strike with {fire}", "Tap the hook, then the red button"],
	"rattler": ["Hit the dodos with the Rattler", "{choose}, then hold {fire}. {reload} reloads", "Tap the Rattler, then hold the red button"],
	"horn": ["Hit a dodo close by with the Blunderhorn", "{choose}. Strong at close range, useless far away", "Strong at close range, useless far away"],
	"glass": ["Hit a dodo with the Longglass while aiming", "{choose}. Hold {aim}, stand still, then {fire}", "Tap the ring to aim, stand still, shoot"],
	"bomb": ["Hit a dodo with a bomb", "{choose}. {fire}: put down. {aim}: set off. Touching one sets it off, too", "Red button: put down. Star: set off. Touching one sets it off, too"],
	"defuse": ["Take a bomb back", "Put one down, then press {egg} beside it. This works with bombs of others, too", "Put one down, then tap the bomb at the left. This works with bombs of others, too"],
	"build": ["Build a wall, a ramp and a floor", "{mode}{wall}, {ramp} and {deck}. Each costs 10 timber", "The three buttons at the bottom right"],
	"lay": ["Lay your egg", "{egg}. It takes two seconds", "Tap the egg. It takes two seconds"],
	"kick": ["Kick the egg", "Just run into it", "Just run into it"],
	"carry": ["Hide your egg in the hut", "{egg} picks it up and puts it down in the ring", "Tap the egg to pick it up and to put it down in the ring"],
	"steal": ["Steal the egg of another dodo", "{egg} picks it up. Put it down in the ring", "Pick it up with the egg button. Put it down in the ring"],
	"stomp": ["Land on the chick", "Jump and come down on top of it", "Jump and come down on top of it"],
	"hatch": ["Hatch from your egg", "Lay an egg if you have none. You will be knocked out in a moment", "Lay an egg if you have none. You will be knocked out in a moment"],
	"free": ["Practice as long as you like", "Ammunition and timber never run out. {pause} ends the practice", "Ammunition and timber never run out"]}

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
	refresh([_step, _count, fingers, int(_shine * 20), TranslationServer.get_locale(), Bindings.version])

func _draw() -> void:
	var p := UiPaint.new()
	var free := _id == "free"
	p.panel(Rect2(4, 4, 612, 78), Color(UiTheme.PANEL_TOP.lerp(Look.LOOT.health, _shine * 0.7), 0.93), Color(UiTheme.PANEL_LOW.lerp(Look.LOOT.health, _shine * 0.5), 0.95), 16, 9, 4)
	p.flush(self)
	var line: String = tr("Right thumb: move, left thumb: look around" if fingers and _id == "walk" and TouchPlaces.left() else TEXTS[_id][2 if fingers else 1])
	if not fingers:
		# without a button of its own a weapon is reached with next and previous
		var own := Bindings.code(Bindings.device, _id) != 0 if _id in Bindings.WEAPONS else false
		line = line.replace("{choose}", "{%s}" % _id if own else "{prev} / {next}")
		var mode := Bindings.needs_mode(Bindings.device, "wall")
		line = Bindings.fill(line.replace("{mode}", tr("{build} first, then ") if mode else ""))
	var px := 18
	while px > 12 and UiTheme.width(line, px) > 560.0:
		px -= 1
	var small := []
	if not free:
		small.append([Vector2(52, 25), "%d / %d" % [_step + 1, _of], UiTheme.MUTED, false])
		small.append([Vector2(562, 25), "%d / %d" % [_count, _need] if _need > 1 else (tr("Tap: skip") if fingers else Bindings.fill(tr("{skip}: skip"))), UiTheme.MUTED, false])
	UiTheme.write_group(self, small, 16, 5)
	var title: String = tr(TEXTS[_id][0])
	var big := 25
	while big > 15 and UiTheme.width(title, big) > 410.0:
		big -= 1
	UiTheme.write_group(self, [[Vector2(310, 26), title, Color("ffd862"), false]], big, 6)
	UiTheme.write_group(self, [[Vector2(310, 57), line, UiTheme.PAPER, false]], px, 5)
