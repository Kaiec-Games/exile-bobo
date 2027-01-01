class_name Hud
extends Control
## The display of one match. Reads the simulation, reacts to its events and redraws only what changed.
## The app gives every event to on_event(), may set `building` while a building key is held, and calls
## watch() with the fighter the camera follows once the own one is out.

const Vitals := preload("res://src/ui/hud/vitals.gd")
const WeaponBar := preload("res://src/ui/hud/weapon_bar.gd")
const Tide := preload("res://src/ui/hud/tide.gd")
const Minimap := preload("res://src/ui/hud/minimap.gd")
const Crosshair := preload("res://src/ui/hud/crosshair.gd")
const Damage := preload("res://src/ui/hud/damage.gd")
const Numbers := preload("res://src/ui/hud/numbers.gd")
const Counter := preload("res://src/ui/hud/counter.gd")
const EggMark := preload("res://src/ui/hud/egg_mark.gd")
const Coach := preload("res://src/ui/hud/coach.gd")
const Notes := preload("res://src/ui/hud/notes.gd")

var sim: MatchSim
var me: Actor
var building := 0             # Rules.Kind the player is placing; 0 = the one in me.cmd
var watched: Actor
var choosing := false         # the player may choose whom to watch
var _said := []               # what the line about watching was made of
var _down := {}               # knocked out, waiting to hatch

var _damage := Damage.new()
var _numbers := Numbers.new()
var _crosshair := Crosshair.new()
var _tide := Tide.new()
var _counter := Counter.new()
var _minimap := Minimap.new()
var _vitals := Vitals.new()
var _weapons := WeaponBar.new()
var _egg := EggMark.new()
var _notes := Notes.new()
var _coach := Coach.new()     # practice island only

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	for part in [_damage, _numbers, _crosshair, _tide, _counter, _minimap, _vitals, _weapons, _egg, _notes, _coach]:
		add_child(part)
	_egg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_numbers.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func setup(match_sim: MatchSim, own: Actor) -> void:
	Texts.install()
	sim = match_sim
	me = own
	watched = null
	_said = []
	_down.clear()
	building = 0
	_damage.reset()
	_numbers.reset()
	_notes.reset()
	_vitals.reset(own.hp, own.armor, own.timber)
	_minimap.build(sim.island)
	var practice := sim is Practice
	_coach.visible = practice
	_tide.visible = not practice
	_counter.visible = not practice
	_own_parts(own.alive)
	for part in [_crosshair, _tide, _counter, _vitals, _weapons]:
		part.queue_redraw()
	_process(0.0)

## Moves everything out of the way of two thumbs. `inset` is the room lost to a camera cutout, left and right.
func arrange(fingers: bool, inset := Vector2.ZERO) -> void:
	_weapons.fingers = fingers
	_egg.fingers = fingers
	_coach.fingers = fingers
	_notes.feed_at = Vector2(22 + inset.y, 190 if fingers else 250)
	_notes.layout()
	if fingers:
		_tide.move(Vector2.ZERO, Vector2(8 + inset.x, 6), 0.75)
		_vitals.move(Vector2.ZERO, Vector2((8 if sim is Practice else 208) + inset.x, 4), 0.75)
		_minimap.move(Vector2(1, 0), Vector2(-167 - inset.y, 16), 0.75)
		_weapons.move(Vector2(0.5, 1), Vector2(-252, -96), 0.8)
	else:
		for part in [_tide, _vitals, _minimap, _weapons]:
			part.move()

## Is this place on the button that skips a step?
func skips(at: Vector2) -> bool:
	return _coach.visible and _coach.get_global_rect().has_point(at)

func slot_at(at: Vector2) -> int:
	return _weapons.slot_at(at)

## Who the camera follows after the own fighter is out.
func watch(actor: Actor) -> void:
	watched = actor

func network(s: String) -> void:
	_notes.network(s)

func on_event(e: Dictionary) -> void:
	if me == null:
		return
	match e.type:
		"fire":
			if e.actor == me.id:
				_crosshair.fired(e.weapon)
		"hit":
			if e.by == me.id and e.actor != me.id:
				_crosshair.hit(e.head)
				_numbers.add(e.actor, e.damage, e.head, e.at)
			if e.actor == me.id:
				_damage.hurt(e.damage, e.by)
		"fell":
			if e.actor == me.id:
				_damage.hurt(e.damage, -1)
		"left":
			_down[e.actor] = true
			_notes.feed(tr("%s has left") % _name(e.actor), false)
		"out":
			_on_out(e)
		"down":
			_on_down(e)
		"hatch":
			_down.erase(e.actor)
			if e.actor == me.id:
				_notes.banner(tr("Second life"), "egg")
			else:
				_notes.feed(tr("%s has hatched") % _name(e.actor), false)
		"egg_taken":
			if e.egg == me.id and e.actor != me.id:
				_notes.feed(tr("%s has your egg") % _name(e.actor), true)
		"bomb_taken":
			if e.actor == me.id:
				_notes.pickup(tr("+1 bomb"), Look.LOOT.timber.lightened(0.25))
			elif e.by == me.id:
				_notes.feed(tr("%s took your bomb") % _name(e.actor), true)
		"egg_lost":
			if e.egg == me.id and me.alive:
				_notes.banner(tr("Your egg is gone"), "egg")
			elif e.by == me.id and e.egg != me.id:
				_notes.feed(tr("You destroyed the egg of %s") % _name(e.egg), true)
		"pickup":
			if e.actor == me.id:
				_on_pickup(e.loot)
		"harvest":
			if e.actor == me.id:
				_timber(e.amount)
		"no_timber":
			if e.actor == me.id:
				_weapons.short_of_timber()
				_notes.pickup(tr("Not enough timber"), Look.CORAL.lightened(0.3))
		"tide":
			_notes.banner(tr("The tide is rising!"), "wave")

func _on_out(e: Dictionary) -> void:
	_on_down(e)
	_notes.feed(tr("You are extinct") if e.actor == me.id else tr("%s is extinct") % _name(e.actor), e.actor == me.id)
	if e.actor == me.id:
		_own_parts(false)

func _on_down(e: Dictionary) -> void:
	var who := _name(e.actor)
	if e.type == "out" and _down.has(e.actor):
		return # already reported; only the egg was left
	_down[e.actor] = true
	if e.by == me.id and e.actor != me.id:
		_crosshair.knocked_out()
		_notes.feed(tr("You knocked out %s") % who, true)
	elif e.by < 0 and e.get("fell", false):
		_notes.feed(tr("You fell too deep") if e.actor == me.id else tr("%s fell too deep") % who, e.actor == me.id)
	elif e.by < 0 and e.get("own", false):
		_notes.feed(tr("Your own bomb knocked you out") if e.actor == me.id else tr("%s was knocked out by an own bomb") % who, e.actor == me.id)
	elif e.by < 0:
		_notes.feed(tr("The tide took you") if e.actor == me.id else tr("The tide took %s") % who, e.actor == me.id)
	elif e.actor == me.id:
		_notes.feed(tr("%s knocked you out") % _name(e.by), true)
	else:
		_notes.feed(tr("%s knocked out %s") % [_name(e.by), who], false)

func _on_pickup(l: Dictionary) -> void:
	match l.type:
		"weapon":
			var w: String = tr(Rules.WEAPONS[l.id].name)
			_notes.pickup("+%d %s" % [Rules.WEAPONS[l.id].mag, w] if l.id == Rules.Weapon.BOMB else "+%d %s" % [l.more, w] if l.has("more") else tr("%s (%s)") % [w, tr(Rules.TIER_NAMES[l.tier])], Look.TIERS[l.tier - 1].lightened(0.25))
		"armor":
			_notes.pickup(tr("+%d armor") % l.amount, Look.LOOT.armor.lightened(0.25))
		"health":
			_notes.pickup(tr("+%d health") % l.amount, Look.LOOT.health.lightened(0.2))
		_:
			_timber(l.amount)

func _timber(n: int) -> void:
	_notes.pickup(tr("+%d timber") % n if n > 0 else tr("You cannot carry more timber"), Look.LOOT.timber.lightened(0.2))

func _name(id: int) -> String:
	return sim.actors[id].title

func _own_parts(on: bool) -> void:
	for part in [_crosshair, _vitals, _weapons]:
		part.visible = on

func _process(dt: float) -> void:
	if me == null or not is_instance_valid(me):
		return
	var alive := me.alive
	if alive != _vitals.visible:
		_own_parts(alive)
	var shown: Actor = watched if not alive and is_instance_valid(watched) else me
	if not alive and is_instance_valid(watched) and watched != me:
		var others := sim.actors.filter(func(a: Actor) -> bool: return a != me and a.in_match()).size()
		var hint := others > 1 and choosing and not Device.touch
		var now := [watched.id, hint, Bindings.device, Bindings.version]
		if now != _said:
			_said = now
			_notes.watching(watched.title, Bindings.fill(tr("Next: {fire}   Back: {aim}")) if hint else "")
	if alive:
		_crosshair.update(me, dt)
		_vitals.most = me.max_hp()
		_vitals.update(me.hp, me.armor, me.timber, dt)
		_weapons.update(me, building if building else me.cmd.build, dt)
	_tide.update(sim, shown.global_position.y)
	_counter.update(sim.alive_count(), me.kills)
	_egg.update(sim, me, dt)
	_minimap.update(sim, shown.global_position, shown.yaw, me.egg)
	if sim is Practice:
		_coach.update(sim, dt)
	_notes.water(alive and me.in_water)
	_notes.update(dt)
	_damage.update(sim, me, dt)
	_numbers.update(dt)
