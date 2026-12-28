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
const Notes := preload("res://src/ui/hud/notes.gd")

var sim: MatchSim
var me: Actor
var building := 0             # Rules.Kind the player is placing; 0 = the one in me.cmd
var watched: Actor

var _damage := Damage.new()
var _numbers := Numbers.new()
var _crosshair := Crosshair.new()
var _tide := Tide.new()
var _counter := Counter.new()
var _minimap := Minimap.new()
var _vitals := Vitals.new()
var _weapons := WeaponBar.new()
var _notes := Notes.new()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	for part in [_damage, _numbers, _crosshair, _tide, _counter, _minimap, _vitals, _weapons, _notes]:
		add_child(part)
	_numbers.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func setup(match_sim: MatchSim, own: Actor) -> void:
	Texts.install()
	sim = match_sim
	me = own
	watched = null
	building = 0
	_damage.reset()
	_numbers.reset()
	_notes.reset()
	_vitals.reset(own.hp, own.armor, own.timber)
	_minimap.build(sim.island)
	_own_parts(own.alive)
	for part in [_crosshair, _tide, _counter, _vitals, _weapons]:
		part.queue_redraw()
	_process(0.0)

## Who the camera follows after the own fighter is out.
func watch(actor: Actor) -> void:
	watched = actor
	if me and not me.alive and actor:
		_notes.watching(actor.title)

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
		"out":
			_on_out(e)
		"pickup":
			if e.actor == me.id:
				_on_pickup(e.loot)
		"harvest":
			if e.actor == me.id:
				_notes.pickup(tr("+%d timber") % e.amount, Look.LOOT.timber.lightened(0.2))
		"no_timber":
			if e.actor == me.id:
				_weapons.short_of_timber()
				_notes.pickup(tr("Not enough timber"), Look.CORAL.lightened(0.3))
		"tide":
			_notes.banner(tr("The tide is rising!"))

func _on_out(e: Dictionary) -> void:
	var who := _name(e.actor)
	if e.by == me.id and e.actor != me.id:
		_crosshair.knocked_out()
		_notes.feed(tr("You knocked out %s") % who, true)
	elif e.by < 0:
		_notes.feed(tr("The tide took you") if e.actor == me.id else tr("The tide took %s") % who, e.actor == me.id)
	elif e.actor == me.id:
		_notes.feed(tr("%s knocked you out") % _name(e.by), true)
	else:
		_notes.feed(tr("%s knocked out %s") % [_name(e.by), who], false)
	if e.actor == me.id:
		_own_parts(false)

func _on_pickup(l: Dictionary) -> void:
	match l.type:
		"weapon":
			var w: String = tr(Rules.WEAPONS[l.id].name)
			_notes.pickup(tr("%s (%s)") % [w, tr(Rules.TIER_NAMES[l.tier])], Look.TIERS[l.tier - 1].lightened(0.25))
		"armor":
			_notes.pickup(tr("+%d armor") % l.amount, Look.LOOT.armor.lightened(0.25))
		"health":
			_notes.pickup(tr("+%d health") % l.amount, Look.LOOT.health.lightened(0.2))
		_:
			_notes.pickup(tr("+%d timber") % l.amount, Look.LOOT.timber.lightened(0.2))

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
	if alive:
		_crosshair.update(me, dt)
		_vitals.update(me.hp, me.armor, me.timber, dt)
		_weapons.update(me, building if building else me.cmd.build, dt)
	_tide.update(sim, shown.global_position.y)
	_counter.update(sim.alive_count(), me.kills)
	_minimap.update(sim, shown.global_position, shown.yaw)
	_notes.water(alive and me.in_water)
	_notes.update(dt)
	_damage.update(sim, me, dt)
	_numbers.update(dt)
