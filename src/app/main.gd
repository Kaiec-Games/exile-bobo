extends Node
## Puts a match, its views and the menus together. The island behind the menu is the one the next match is played on.

var session: Session
var world: WorldView
var builds: BuildView
var fx: Fx
var sounds: Sounds
var hud: Hud
var menus: Menus
var input := PlayerInput.new()
var governor := Governor.new()
var camera := ChaseCamera.new()
var fighters: Array[ActorView] = []
var footwork: Footwork
var watched: Actor
var pause_unfocused := true # tests switch this off
var playing := false        # a match is on screen, running or paused
var _hud_layer := CanvasLayer.new()
var _fps := Label.new()
var _bots_only := false     # --watch: no player, for looking and measuring
var _clock := 0.0

func _ready() -> void:
	randomize()
	process_physics_priority = -10 # commands arrive before the simulation steps
	Menus.apply_language()
	_bots_only = OS.get_cmdline_user_args().has("--watch")
	add_child(camera)
	add_child(input)
	add_child(governor)
	governor.level_changed.connect(_apply_graphics)
	sounds = Sounds.new()
	sounds.add_to_group("sounds") # menus click through this group
	add_child(sounds)
	_hud_layer.layer = 1
	add_child(_hud_layer)
	var top := CanvasLayer.new()
	top.layer = 2
	add_child(top)
	menus = Menus.new()
	top.add_child(menus)
	_fps.position = Vector2(12, 8)
	top.add_child(_fps)
	menus.play.connect(play)
	menus.resume.connect(resume)
	menus.leave.connect(leave)
	menus.quit.connect(get_tree().quit)
	menus.settings_changed.connect(_setting)
	_choose_level()
	_new_island()
	for k in ["window", "fps", "show_fps", "sound", "music"]:
		_setting(k)
	menus.open("home")
	sounds.music(true)
	if _bots_only:
		play()

## ---- a match from start to end ----
func _new_island() -> void:
	if session:
		for n: Node in [session, world, builds, fx, hud]:
			n.queue_free()
		for f in fighters:
			f.queue_free()
		fighters.clear()
	session = Session.new()
	add_child(session)
	session.open(_seed(), "" if _bots_only else tr("You"), Menus.setting("bots"))
	world = WorldView.new()
	add_child(world)
	world.setup(session.sim.island)
	builds = BuildView.new()
	add_child(builds)
	fx = Fx.new()
	add_child(fx)
	fx.setup(func(id: int) -> Vector3: return fighters[id].muzzle())
	sounds.setup(func(id: int) -> Vector3: return session.sim.actors[id].position)
	for a in session.sim.actors:
		var v: ActorView = ActorView.new()
		add_child(v)
		v.setup(a.id)
		fighters.append(v)
	hud = Hud.new()
	_hud_layer.add_child(hud)
	hud.setup(session.sim, session.me)
	hud.visible = false
	session.sim.event.connect(_on_event)
	footwork = Footwork.new(session.sim, fx, sounds)
	watched = session.me
	playing = false
	_apply_graphics()

func _seed() -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			return a.trim_prefix("--seed=").to_int()
	return randi() & 0x7fffffff

func play() -> void:
	if session.sim.tick > 0:
		_new_island()
	# opponents may have been changed in the menu after the island was made
	session.sim.bot_level = Menus.setting("bots")
	playing = true
	watched = session.me
	hud.visible = true
	hud.watch(null)
	menus.close()
	camera.snap()
	input.reset(session.me.yaw)
	input.set_active(not _bots_only)
	session.start()
	governor.settle()

func pause() -> void:
	if playing and input.active:
		session.pause(true)
		input.set_active(false)
		menus.open("pause")

func resume() -> void:
	session.pause(false)
	menus.close()
	input.set_active(true)

func leave() -> void:
	_new_island()
	input.set_active(false)
	menus.open("home")

func _finish() -> void:
	input.set_active(false)
	var won := session.me.place == 1
	Prefs.put("matches", Prefs.value("matches", 0) + 1)
	if won:
		Prefs.put("wins", Prefs.value("wins", 0) + 1)
	var s := session
	await get_tree().create_timer(1.6).timeout
	if s == session and playing:
		menus.show_result(session.sim, session.me)

func _on_event(e: Dictionary) -> void:
	builds.on_event(e)
	fx.on_event(e, watched.id)
	sounds.on_event(e, session.me.id)
	hud.on_event(e)
	if e.has("actor"):
		fighters[e.actor].on_event(e)
	match e.type:
		"fire":
			if e.actor == watched.id:
				camera.kick += [0.0, 0.004, 0.03, 0.035][e.weapon]
		"harvest":
			if e.left > 0:
				world.prop_hit(e.prop)
			else:
				world.remove_prop(e.prop)
		"out":
			if e.actor == watched.id:
				_watch_next(e.by)
			if e.actor == session.me.id and not _bots_only:
				_finish()
		"over":
			if e.winner == session.me.id and not _bots_only:
				_finish()
			elif _bots_only:
				_again()

func _again() -> void:
	await get_tree().create_timer(3.0).timeout
	play()

func _watch_next(by: int) -> void:
	# stay a moment with the one who fell
	await get_tree().create_timer(1.4).timeout
	if by >= 0 and session.sim.actors[by].alive:
		watched = session.sim.actors[by]
	else:
		for a in session.sim.actors:
			if a.alive:
				watched = a
				break
	hud.watch(watched)

## ---- every tick, every frame ----
func _physics_process(dt: float) -> void:
	if session.sim.running:
		footwork.step(dt, camera.position)
	if playing and not _bots_only and session.me.alive and session.sim.running:
		session.send(input.command(session.me))

func _process(dt: float) -> void:
	_clock += dt
	var sim := session.sim
	var alpha := Engine.get_physics_interpolation_fraction() if sim.running else 1.0
	world.set_tide(lerpf(sim.last_tide, sim.tide, alpha))
	fx.set_tide(sim.tide)
	sounds.set_tide(sim.tide)
	for i in fighters.size():
		fighters[i].update_from(sim.actors[i], alpha, dt)
	if not playing:
		camera.orbit(_clock, sim.island.top)
	elif watched == session.me and not _bots_only:
		camera.follow(watched, input.yaw, input.pitch, alpha, dt)
		input.zoom = camera.fov / ChaseCamera.FOV
	else:
		camera.follow(watched, lerp_angle(watched.last_yaw, watched.yaw, alpha), lerpf(watched.last_pitch, watched.pitch, alpha), alpha, dt)
	hud.building = input.building
	_preview(sim)
	if _fps.visible:
		_fps.text = "%d fps  %s  %d%%" % [Engine.get_frames_per_second(), Quality.level, roundi(get_viewport().scaling_3d_scale * 100)]

func _preview(sim: MatchSim) -> void:
	var t := {}
	if input.active and input.building != Rules.Kind.NONE and session.me.alive:
		t = sim.grid.target(session.me, input.building)
	if t:
		builds.show_ghost(t.kind, t.xf, session.me.timber >= Rules.BUILD_COST)
	else:
		builds.hide_ghost()

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.physical_keycode == KEY_ESCAPE and input.active:
			pause()
			get_viewport().set_input_as_handled()
		elif ev.physical_keycode == KEY_F11:
			Prefs.put("window", "window" if Menus.setting("window") == "fullscreen" else "fullscreen")
			_setting("window")

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and playing and pause_unfocused:
		pause()

## ---- settings ----
func _choose_level() -> void:
	var g: String = Menus.setting("graphics")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--level="):
			g = a.trim_prefix("--level=")
	governor.enabled = g == "auto"
	Quality.use(Prefs.value("auto_level", Quality.guess()) if g == "auto" else g)

func _apply_graphics() -> void:
	var v := get_viewport()
	Quality.apply_viewport(v)
	var percent: int = Menus.setting("scale")
	if percent > 0:
		v.scaling_3d_scale = percent / 100.0
	governor.scale_now = v.scaling_3d_scale
	governor.settle()
	world.apply_quality()
	fx.apply_quality()
	builds.apply_quality()
	for f in fighters:
		f.apply_quality()

func _setting(key: String) -> void:
	match key:
		"graphics":
			Prefs.put("auto_level", Quality.guess()) # start measuring afresh
			_choose_level()
			_apply_graphics()
		"scale":
			_apply_graphics()
		"window":
			var full: bool = Menus.setting("window") == "fullscreen"
			if DisplayServer.get_name() != "headless" and not OS.get_cmdline_args().has("--resolution"):
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if full else DisplayServer.WINDOW_MODE_WINDOWED)
		"fps":
			var f: int = Menus.setting("fps")
			# "display" caps just above the refresh rate: vsync does the pacing, the cap catches drivers that ignore it
			var hz := DisplayServer.screen_get_refresh_rate()
			Engine.max_fps = maxi(f, 0) if f != 0 else (int(hz) + 2 if hz > 0 else 120)
		"show_fps":
			_fps.visible = Menus.setting("show_fps") or OS.get_cmdline_user_args().has("--fps")
		"sound", "music":
			for b in [["Effects", "sound"], ["Music", "music"]]:
				var i := AudioServer.get_bus_index(b[0])
				if i >= 0:
					var x: int = Menus.setting(b[1])
					AudioServer.set_bus_volume_linear(i, x / 100.0)
					AudioServer.set_bus_mute(i, x == 0)
