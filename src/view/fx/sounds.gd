class_name Sounds
extends Node3D
## All audio of the game. The files in assets/sounds are computed by Synth (tools/bake_sounds.gd).
## Players are pooled: nothing is created while playing.

const VOICES := 20      # positioned
const OWN_VOICES := 10  # own actions, interface
const SPREAD := 0.06    # random pitch
const THROATS := [1.0, 0.86, 1.14, 0.94, 1.22, 0.8, 1.07, 0.9] # every dodo has a voice of its own
const CHICK := 1.75     # chicks speak that much higher
const EARSHOT := 28.0   # how far idle talk carries

static var _bank := {}

var _position := Callable()
var _actor := Callable()
var _spoke := {}            # actor -> [time, priority, player], nobody says two things at once
var _talk_at := 5.0
var _latest: Node            # the player started last
var _voices: Array[AudioStreamPlayer3D] = []
var _own: Array[AudioStreamPlayer] = []
var _rank := {}             # player -> [priority, started at]
var _last := {}             # sound -> time, against machine-gunning the same one
var _later: Array = []      # [time, name]
var _clock := 0.0
var _surf: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _music: AudioStreamPlayer
var _layers: AudioStreamSynchronized
var _music_on := false
var _music_level := 0.0
var _tension := 0.0
var _rising_until := 0.0
var _tide := 0.0
var _stage := 0
var _gull_at := 6.0
var _armor := {}
var _pieces := {}
var _lost := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # the interface clicks while the game is paused
	_buses()
	for i in VOICES:
		var p := AudioStreamPlayer3D.new()
		p.bus = &"Effects"
		p.unit_size = 9.0
		p.max_distance = 130.0
		p.max_db = 0.0
		p.attenuation_filter_cutoff_hz = 9000.0
		p.attenuation_filter_db = -12.0
		add_child(p)
		_voices.append(p)
	for i in OWN_VOICES:
		_own.append(_flat(&"Effects"))
	_surf = _flat(&"Effects")
	_wind = _flat(&"Effects")
	_music = _flat(&"Music")
	for n in Synth.all(): # not in the middle of a match
		stream_of(n)

func _exit_tree() -> void:
	for p in get_children():
		p.stop()

func _flat(bus: StringName) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p

static func _buses() -> void:
	for n in ["Music", "Effects"]:
		if AudioServer.get_bus_index(n) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, n)
			AudioServer.set_bus_send(i, &"Master")
			if n == "Effects": # many shots at once must not clip
				var limit := AudioEffectHardLimiter.new()
				limit.ceiling_db = -2.0
				AudioServer.add_bus_effect(i, limit)

static func stream_of(name: String) -> AudioStreamWAV:
	if not _bank.has(name):
		_bank[name] = load("res://assets/sounds/%s.res" % name)
	return _bank[name]

## ---- interface to the game ----
## actor_of is optional; with it chicks sound like chicks and quiet moments get some talk.
func setup(position_of: Callable, actor_of := Callable()) -> void:
	_position = position_of
	_actor = actor_of
	_spoke.clear()
	_armor.clear()
	_pieces.clear()
	_later.clear()
	_last.clear()
	_lost = false
	_stage = 0
	_tide = 0.0
	_rising_until = 0.0
	for p in _voices:
		p.stop()

func ui(name: String) -> void:
	var n := "ui_" + name
	_play(n if n in Synth.EFFECTS else "ui_click", 8, -4.0)

func set_tide(y: float) -> void:
	if y > _tide + 0.0005:
		_rising_until = maxf(_rising_until, _clock + 1.0)
	_tide = y

func music(on: bool) -> void:
	_music_on = on

## surface: "ground"/"grass", "sand", "wood", "rock" or "water"
func step(pos: Vector3, surface: String) -> void:
	var n := "step_" + surface
	if not n in Synth.EFFECTS:
		n = "step_ground"
	_at(n, pos, 1, -9.0, 0.03)

func splash(pos: Vector3) -> void:
	_at("splash", pos, 3, -2.0, 0.08)

## A dodo says something. Own voice without direction and quieter; the more important word cuts in.
func say(id: int, name: String, priority: int, me: int, db := 0.0, late := 0.0) -> void:
	if id < 0:
		return
	if late > 0.0:
		_later.append([_clock + late, name, id, priority, me, db])
		return
	var before: Array = _spoke.get(id, [-9.0, 0, null, null])
	if _clock - before[0] < 0.9:
		# a knock-out cuts in at once, anything else more important after a moment
		if priority <= before[1] or (priority < 9 and _clock - before[0] < 0.45):
			return
		if before[2] and before[2].stream == before[3]:
			before[2].stop()
	var pitch: float = THROATS[id % THROATS.size()] * (CHICK if _is_chick(id) else 1.0)
	_latest = null
	if id == me:
		_play(name, priority, db - 7.0, 0.0, pitch)
	else:
		_at(name, _where(id), priority, db + 1.0, 0.0, pitch)
	_spoke[id] = [_clock, priority, _latest, stream_of(name)]

func _is_chick(id: int) -> bool:
	return _actor.is_valid() and (_actor.call(id) as Actor).chick

func _voices_of(e: Dictionary, me: int) -> void:
	match e.type:
		"jump":
			if randf() < 0.35:
				say(e.actor, "v_hop", 1, me, -8.0)
		"hit":
			say(e.actor, "v_hurt_" + ["a", "b", "c"].pick_random(), 5, me, -2.0)
		"down", "out":
			say(e.actor, "v_out", 9, me, 2.0)
		"laid":
			say(e.actor, "v_laid", 6, me, 0.0, 0.45)
		"hatch":
			say(e.actor, "v_cheep", 6, me, 0.0, 0.8)
		"egg_kick":
			say(e.actor, "v_kick", 4, me, -3.0)
		"egg_taken":
			if e.egg != e.actor:
				say(e.actor, "v_grin", 5, me)
				say(e.egg, "v_angry", 7, me, 0.0, 0.7)
		"egg_lost":
			say(e.egg, "v_angry", 7, me, 0.0, 0.5)
		"over":
			say(e.winner, "v_win", 9, me, 3.0, 1.2)

## Now and then a dodo nearby talks to itself. Whoever ducks keeps quiet.
func _chatter(dt: float) -> void:
	_talk_at -= dt
	if _talk_at > 0.0 or not _actor.is_valid():
		return
	_talk_at = randf_range(2.5, 6.0)
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var near := []
	for id in THROATS.size():
		var a := _actor.call(id) as Actor
		if a and a.alive and a.hatching <= 0.0 and a.low < 0.5 and cam.global_position.distance_to(a.position) < EARSHOT:
			near.append(id)
	if near:
		var id: int = near.pick_random()
		say(id, "v_cheep" if _is_chick(id) else "v_talk_" + ["a", "b", "c"].pick_random(), 1, -1, -7.0)

func on_event(e: Dictionary, me: int) -> void:
	_voices_of(e, me)
	match e.type:
		"fire":
			var n: String = ["swing", "rattler", "horn", "glass", "reload_end"][e.weapon]
			if e.actor == me:
				_play(n, 7, -5.0)
			else:
				_at(n, _where(e.actor), 4, 1.0)
		"trigger":
			if e.actor == me:
				_play("trigger", 7, -5.0)
		"blast":
			_at("blast", e.at, 8, 7.0, 0.03)
		"bomb_taken":
			if e.actor == me:
				_play("pick_weapon", 7, -4.0)
			else:
				_at("pick_weapon", e.at, 3, -2.0)
		"bomb_lost":
			_at("splash", e.at, 4, 0.0)
		"weapon":
			if e.actor == me:
				_later = _later.filter(func(l: Array) -> bool: return l[1] != "reload_end")
				_play("weapon", 6, -6.0)
		"reload":
			if e.actor == me:
				_play("reload", 6, -6.0)
				_later.append([_clock + maxf(e.time - 0.2, 0.1), "reload_end"])
		"no_timber":
			if e.actor == me:
				_play("dry", 6, -4.0)
		"jump":
			if e.actor == me:
				_play("jump", 3, -8.0)
			else:
				_at("jump", _where(e.actor), 1, -8.0)
		"hit":
			var armor: float = _armor.get(e.actor, 0.0)
			_armor[e.actor] = maxf(armor - e.damage, 0.0)
			var n := "hit_head" if e.head else ("hit_armor" if armor > 0.0 else "hit_body")
			if e.by == me:
				_play(n, 8, -3.0, 0.04)
			if e.actor == me:
				_play("hurt", 8, -2.0, 0.08)
			elif e.by != me:
				_at(n, e.at, 3, -4.0, 0.05)
		"fell":
			if e.actor == me:
				_play("hurt", 8, -2.0, 0.08)
			_at("hit_body", e.at, 4, -2.0, 0.05)
		"impact":
			_at("imp_" + e.what, e.at, 2, -4.0, 0.045)
		"harvest":
			if e.actor == me:
				_play("chop", 7, -3.0)
			else:
				_at("chop", e.at, 3, 0.0)
		"built":
			_pieces[e.piece] = (e.xf as Transform3D).origin + Vector3(0, 1.2, 0)
			if e.actor == me:
				_play("build", 6, -5.0, 0.1)
			else:
				_at("build", _pieces[e.piece], 3, 0.0, 0.08)
		"broken":
			if _pieces.has(e.piece):
				_at("break", _pieces[e.piece], 5, 2.0, 0.08)
				_pieces.erase(e.piece)
		"pickup":
			if e.loot.type == "armor":
				_armor[e.actor] = minf(_armor.get(e.actor, 0.0) + e.loot.amount, 100.0)
			var n: String = "pick_" + e.loot.type
			if e.actor == me:
				_play(n, 7, -4.0)
			else:
				_at(n, _where(e.actor), 2, -6.0)
		"out":
			if e.actor == me:
				_play("out", 9, -2.0)
				_play("extinct", 9, -3.0)
				_lost = true
				_later.append([_clock + 0.9, "lose"])
			else:
				_at("out", _where(e.actor), 6, 4.0)
				if e.by == me:
					_play("kill", 8, -3.0)
		"down":
			if e.actor == me:
				_play("out", 9, -2.0)
			else:
				_at("out", _where(e.actor), 6, 4.0)
				if e.by == me:
					_play("kill", 8, -3.0)
		"laying", "laid", "hatch", "stomp":
			var n: String = {"laying": "strain", "laid": "plop", "hatch": "hatch", "stomp": "squash"}[e.type]
			if e.actor == me:
				_play(n, 8, -2.0)
			else:
				_at(n, _where(e.actor), 6, 5.0)
		"egg_taken", "egg_down":
			if e.actor == me:
				_play("egg_grab", 6, -5.0)
			elif e.egg == me and e.type == "egg_taken":
				_play("alarm", 9, -3.0)
		"egg_kick":
			_at("egg_kick", e.at, 5, 2.0, 0.1)
			if e.egg == me and e.actor != me:
				_play("alarm", 9, -5.0, 2.0)
		"egg_hurt":
			_at("egg_crack", e.at, 5, 0.0, 0.05)
			if e.egg == me:
				_play("alarm", 9, -5.0, 2.0)
		"egg_lost":
			_at("splash" if e.how == "tide" else "egg_break", e.at, 6, 3.0)
			if e.egg == me:
				_play("extinct", 8, -8.0)
		"tide":
			_stage = e.stage
			_rising_until = _clock + Rules.RISE
			_play("tide_horn", 9, -4.0)
		"over":
			_stage = 0
			_rising_until = 0.0
			if e.winner == me:
				_later.append([_clock + 0.5, "win"])
			elif not _lost:
				_later.append([_clock + 0.5, "lose"])

func _where(id: int) -> Vector3:
	return _position.call(id) + Vector3(0, 1.2, 0) if _position.is_valid() else Vector3.ZERO

## ---- voices ----
## A free player, else the least important and oldest one that is not more important than this.
func _voice(pool: Array, priority: int) -> Node:
	var best: Node = null
	var best_rank: Array = [priority, INF]
	for p in pool:
		if not p.playing:
			return p
		var r: Array = _rank.get(p, [0, 0.0])
		if r[0] < best_rank[0] or (r[0] == best_rank[0] and r[1] < best_rank[1]):
			best = p
			best_rank = r
	return best

func _start(p: Node, s: AudioStreamWAV, priority: int, db: float, pitch := 1.0) -> void:
	_rank[p] = [priority, _clock]
	_latest = p
	p.stream = s
	p.volume_db = db
	p.pitch_scale = pitch * randf_range(1.0 - SPREAD, 1.0 + SPREAD)
	p.play()

func _too_soon(name: String, gap: float) -> bool:
	if gap > 0.0 and _clock - _last.get(name, -10.0) < gap:
		return true
	_last[name] = _clock
	return false

func _play(name: String, priority: int, db: float, gap := 0.0, pitch := 1.0) -> void:
	var s := stream_of(name)
	if s == null or _too_soon("own " + name, gap):
		return
	var p := _voice(_own, priority)
	if p:
		_start(p, s, priority, db, pitch)

func _at(name: String, pos: Vector3, priority: int, db: float, gap := 0.0, pitch := 1.0) -> void:
	var s := stream_of(name)
	if s == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_squared_to(pos) > 130.0 * 130.0:
		return
	if _too_soon(name, gap):
		return
	var p := _voice(_voices, priority) as AudioStreamPlayer3D
	if p:
		p.global_position = pos
		_start(p, s, priority, db, pitch)

## ---- the running background ----
func _process(dt: float) -> void:
	var paused := get_tree().paused
	if not paused:
		_clock += dt
		for i in range(_later.size() - 1, -1, -1):
			if _clock >= _later[i][0]:
				var l: Array = _later[i]
				_later.remove_at(i)
				if l.size() > 2:
					say(l[2], l[1], l[3], l[4], l[5])
				else:
					_play(l[1], 8, -4.0)
		_chatter(dt)
	_ambience(dt)
	_soundtrack(dt)

func _ambience(dt: float) -> void:
	if not _surf.playing:
		_loop(_surf, "surf")
	if not _wind.playing:
		_loop(_wind, "wind")
	var cam := get_viewport().get_camera_3d()
	var near := 0.4
	var high := 0.3
	if cam:
		var at := cam.global_position
		near = clampf(maxf(1.0 - (at.y - _tide - 1.0) / 15.0, smoothstep(55.0, 95.0, Vector2(at.x, at.z).length())), 0.0, 1.0)
		high = clampf((at.y - _tide) / 25.0, 0.0, 1.0)
	var k := 1.0 - exp(-2.0 * dt)
	_surf.volume_db = lerpf(_surf.volume_db, linear_to_db(0.14 + 0.45 * near + minf(_tide / 14.0, 1.0) * 0.15), k)
	_wind.volume_db = lerpf(_wind.volume_db, linear_to_db(0.08 + 0.22 * high), k)
	_gull_at -= dt
	if _gull_at <= 0.0 and cam:
		_gull_at = randf_range(9.0, 24.0)
		var a := randf() * TAU
		_at("gull_a" if randf() < 0.5 else "gull_b", cam.global_position + Vector3(cos(a) * 24.0, 12.0, sin(a) * 24.0), 1, -4.0)

func _loop(p: AudioStreamPlayer, name: String) -> void:
	var s := stream_of(name)
	if s:
		p.stream = s
		p.volume_db = -30.0
		p.play()

func _soundtrack(dt: float) -> void:
	if _layers == null:
		_layers = AudioStreamSynchronized.new()
		_layers.stream_count = 2
		_layers.set_sync_stream(0, stream_of("music_calm"))
		_layers.set_sync_stream(1, stream_of("music_tense"))
		_layers.set_sync_stream_volume(1, -60.0)
		_music.stream = _layers
	_music_level = move_toward(_music_level, 1.0 if _music_on else 0.0, dt / 1.2)
	if _music_level <= 0.0:
		if _music.playing:
			_music.stop()
		return
	if not _music.playing:
		_music.play()
	var want := 1.0 if _clock < _rising_until else minf(_stage * 0.1, 0.35)
	_tension = move_toward(_tension, want, dt * (0.6 if want > _tension else 0.2))
	_music.volume_db = linear_to_db(_music_level * 0.5)
	_layers.set_sync_stream_volume(0, linear_to_db(1.0 - 0.3 * _tension))
	_layers.set_sync_stream_volume(1, linear_to_db(maxf(_tension, 0.001)))
