class_name Practice
extends MatchSim
## The practice island: no opponents, no tide, no end. Seven dodos stand still as targets and get up again.
## A list of steps shows one thing after the other; after the last one everything stays open for free practice.
##   practice {step, done}   a new step begins; done is false when the last one was skipped

const TARGETS := {1: Vector2(4, -8), 2: Vector2(-5, -19), 3: Vector2(0, -21), 4: Vector2(5, -19), 5: Vector2(0, -56), 6: Vector2(25, -20), 7: Vector2(13, 3)}
const KEEPER := 6            # owns the foreign egg
const CHICK := 7
const KEEPER_EGG := Vector2(22, -17)
const BARRELS_Z := 11.0
const GATE_Z := 2.0
const GET_UP := 1.5
const GROW_UP := 12.0
const NEAR := 2.6

## id, how often, mark on the ground
const STEPS := [
	["walk", 1, Vector2(0, 34)], ["run", 1, Vector2(0, 18)], ["jump", 1, Vector2(0, 7)], ["duck", 1, Vector2(0, -2)],
	["hook", 3, Vector2(-10, -4)], ["rattler", 8, null], ["horn", 2, null], ["glass", 2, null], ["bomb", 1, null], ["defuse", 1, null], ["build", 3, null],
	["lay", 1, null], ["kick", 3, null], ["carry", 1, Vector2(24, 4)], ["steal", 1, Vector2(12, -9)], ["stomp", 1, Vector2(13, 3)],
	["hatch", 1, null], ["free", 0, null]]

var step := 0
var count := 0
var need := 1
var mark := Vector3.INF      # where to go, or INF
var me: Actor
var _did := false            # the move this step is about
var _kinds := {}
var _wait := 0.0
var _last_hit := -1
var _back := {}              # actor id -> seconds until it stands again
var _grow := GROW_UP         # seconds until the own chick is a dodo again
var _again := {}             # egg id -> seconds until it may be laid again

func id() -> String:
	return STEPS[step][0]

func setup(_seed_no: int, people: PackedStringArray, level := 1, _total := Rules.ACTORS) -> void:
	super(Island.PRACTICE, people, level)
	me = actors[0]
	for a in actors:
		a.bot = null
		if a != me:
			_stand(a)
	_supply()
	event.connect(_on_event)
	_begin(0)

func start() -> void:
	_lay_foreign()
	running = true

func _physics_process(dt: float) -> void:
	super(dt)
	if not running:
		return
	_supply()
	for i in _back.keys():
		_back[i] -= dt
		if _back[i] <= 0:
			_back.erase(i)
			_stand(actors[i])
	for i in _again.keys():
		_again[i] -= dt
		if _again[i] <= 0:
			_again.erase(i)
			if i == KEEPER:
				_lay_foreign()
			else:
				eggs[i].state = Egg.State.UNLAID
				eggs[i].hp = Rules.EGG_HP
	if me.alive and me.chick:
		_grow -= dt
		if _grow <= 0:
			me.restore(me.global_position + Vector3(0, 0.05, 0))
			_supply()
	_watch(dt)

func _move_tide(_dt: float) -> void:
	last_tide = tide

func add_crate(_p: Vector3) -> void:
	pass

func at(p: Vector2) -> Vector3:
	return _on_ground(Vector3(p.x, 0, p.y))

## Everything in hand, and it never runs out.
func _supply() -> void:
	if me.chick:
		return
	for i in Rules.WEAPONS.size():
		if me.tiers[i] == 0:
			me.tiers[i] = 1
			me.ammo[i] = Rules.WEAPONS[i].mag
	me.spare = Rules.GLASS_SHOTS
	me.ammo[Rules.Weapon.BOMB] = Rules.WEAPONS[Rules.Weapon.BOMB].mag
	me.timber = maxi(me.timber, 100)

func _stand(a: Actor) -> void:
	if a == me:
		a.restore(at(STEPS[step][2] if STEPS[step][2] != null else Vector2(0, -2)) + Vector3(0, 0.3, 0))
		return
	var p := at(TARGETS[a.id]) + Vector3(0, 0.1, 0)
	if a.id == CHICK:
		a.hatch_from(p)
		a.velocity = Vector3.ZERO
		a.safe = 0.0
	else:
		a.restore(p)
		a.weapon = [0, 1, 2, 3][a.id % 4]
	a.cmd = Command.new()
	a.cmd.yaw = PI
	a.yaw = PI
	a.last_yaw = PI

func _lay_foreign() -> void:
	eggs[KEEPER].hp = Rules.EGG_HP
	eggs[KEEPER].lay(at(KEEPER_EGG) + Vector3(0, 0.5, 0))

## ---- nobody is ever out ----
func _out(a: Actor, by: Actor) -> void:
	if a == me:
		super(a, by)
		return
	a.hp = 0
	a.alive = false
	a.collision_layer = 0
	a.collision_mask = 0
	if by:
		by.kills += 1
	event.emit({"type": "down", "actor": a.id, "by": by.id if by else -1})
	_back[a.id] = GET_UP

func _extinct(a: Actor, _by: Actor) -> void:
	a.hatching = 0.0
	_back[a.id] = GET_UP

func egg_lost(g: Egg) -> void:
	super(g)
	_again[g.id] = GET_UP

func _harvest(prop: int, by: Actor, where: Vector3) -> void:
	if _props.has(prop):
		_props[prop].left += 1 # trees last forever here
	super(prop, by, where)

## ---- the steps ----
func skip() -> void:
	if running and id() != "free":
		_next(false)

func _begin(i: int) -> void:
	step = i
	count = 0
	need = STEPS[i][1]
	mark = at(STEPS[i][2]) if STEPS[i][2] != null else Vector3.INF
	_did = false
	_kinds.clear()
	_wait = 3.0

func _next(done: bool) -> void:
	_begin(step + 1)
	event.emit({"type": "practice", "step": step, "done": done})

func _add() -> void:
	count += 1
	if count >= need:
		_next(true)

func _there(p: Vector3) -> bool:
	return Vector2(p.x - mark.x, p.z - mark.z).length() < NEAR and absf(p.y - mark.y) < 3.0

func _watch(dt: float) -> void:
	if not me.alive:
		return
	var p := me.global_position
	match id():
		"walk":
			if _there(p): _add()
		"run":
			if _there(p) and me.running: _add()
		"jump":
			if _did and _there(p): _add()
		"duck":
			_did = _did or (me.low > 0.9 and absf(p.z - GATE_Z) < 0.8 and absf(p.x) < 6.0)
			if _did and _there(p): _add()
		"lay":
			if me.egg.intact(): _add()
		"hatch":
			if me.chick:
				_add()
			elif me.egg.intact() and me.held == null:
				_wait -= dt
				if _wait <= 0:
					damage(me, 999.0, actors[1])

func _on_event(e: Dictionary) -> void:
	if e.type == "hatch" and e.actor == 0:
		_grow = GROW_UP
		_again[0] = GROW_UP
	var mine: bool = e.get("by" if e.type in ["hit", "stomp"] else "actor", -1) == 0
	if not mine:
		return
	match [id(), e.type]:
		["jump", "jump"]:
			_did = _did or absf(me.global_position.z - BARRELS_Z) < 4.0
		["hook", "harvest"], ["kick", "egg_kick"], ["stomp", "stomp"]:
			_add()
		["rattler", "hit"], ["horn", "hit"], ["glass", "hit"]:
			var w: int = {"rattler": 1, "horn": 2, "glass": 3}[id()]
			# one shot of the horn is many pellets
			if me.weapon == w and _last_hit != tick and (w != 3 or me.aiming):
				_last_hit = tick
				_add()
		["bomb", "hit"]:
			if e.get("weapon", -1) == Rules.Weapon.BOMB and _last_hit != tick:
				_last_hit = tick
				_add()
		["defuse", "bomb_taken"]:
			_add()
		["build", "built"]:
			if not _kinds.has(e.kind):
				_kinds[e.kind] = true
				_add()
		["carry", "egg_down"]:
			if e.egg == 0 and _there(me.global_position): _add()
		["steal", "egg_down"]:
			if e.egg != 0 and _there(me.global_position): _add()
