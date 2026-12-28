class_name Sounds
extends Node3D
## All audio of the game. Sounds are computed once per run in a worker thread (Synth); until one is
## ready it is simply silent. Players are pooled: nothing is created while playing.

const VOICES := 20      # positioned
const OWN_VOICES := 10  # own actions, interface
const SPREAD := 0.06    # random pitch

static var _bank := {}
static var _lock := Mutex.new()
static var _task := -1
static var _abort := false

var _position := Callable()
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
	_generate()

func _exit_tree() -> void:
	for p in get_children():
		p.stop()
	if _task >= 0:
		_abort = true
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_abort = false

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

## ---- generation ----
static func _generate() -> void:
	if _task < 0 and not _bank.has("music_tense"):
		_task = WorkerThreadPool.add_task(_work, false, "sounds")

static func _work() -> void:
	# effects first, they are needed soonest; the two music layers take longest
	var jobs: Array = []
	for n in ["ui_hover", "ui_click", "ui_back"] + Synth.EFFECTS:
		jobs.append([n, Synth.effect.bind(n)])
	for n in Synth.AMBIENT:
		jobs.append([n, Synth.ambient.bind(n)])
	jobs.append(["music_calm", Synth.music.bind(false)])
	jobs.append(["music_tense", Synth.music.bind(true)])
	for j in jobs:
		if _abort:
			return
		if stream_of(j[0]) == null:
			var s: AudioStreamWAV = j[1].call()
			_lock.lock()
			_bank[j[0]] = s
			_lock.unlock()

static func stream_of(name: String) -> AudioStreamWAV:
	_lock.lock()
	var s: AudioStreamWAV = _bank.get(name)
	_lock.unlock()
	return s

## True once everything has been computed (tests, loading screens).
static func complete() -> bool:
	return stream_of("music_tense") != null

## ---- interface to the game ----
func setup(position_of: Callable) -> void:
	_position = position_of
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

func on_event(e: Dictionary, me: int) -> void:
	match e.type:
		"fire":
			var n: String = ["swing", "rattler", "horn", "glass"][e.weapon]
			if e.actor == me:
				_play(n, 7, -5.0)
			else:
				_at(n, _where(e.actor), 4, 1.0)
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
				_lost = true
				_later.append([_clock + 0.9, "lose"])
			else:
				_at("out", _where(e.actor), 6, 4.0)
				if e.by == me:
					_play("kill", 8, -3.0)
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

func _start(p: Node, s: AudioStreamWAV, priority: int, db: float) -> void:
	_rank[p] = [priority, _clock]
	p.stream = s
	p.volume_db = db
	p.pitch_scale = randf_range(1.0 - SPREAD, 1.0 + SPREAD)
	p.play()

func _too_soon(name: String, gap: float) -> bool:
	if gap > 0.0 and _clock - _last.get(name, -10.0) < gap:
		return true
	_last[name] = _clock
	return false

func _play(name: String, priority: int, db: float, gap := 0.0) -> void:
	var s := stream_of(name)
	if s == null or _too_soon("own " + name, gap):
		return
	var p := _voice(_own, priority)
	if p:
		_start(p, s, priority, db)

func _at(name: String, pos: Vector3, priority: int, db: float, gap := 0.0) -> void:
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
		_start(p, s, priority, db)

## ---- the running background ----
func _process(dt: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	var paused := get_tree().paused
	if not paused:
		_clock += dt
		for i in range(_later.size() - 1, -1, -1):
			if _clock >= _later[i][0]:
				_play(_later[i][1], 8, -4.0)
				_later.remove_at(i)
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
		if not complete():
			# the calm layer alone would start out of step with the second one, so wait for both
			return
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
