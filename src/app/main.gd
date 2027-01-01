extends Node
## Puts a match, its views and the menus together. The island behind the menu is the one the next match is played on.

var session: Session
var world: WorldView
var builds: BuildView
var sight: SeeThrough
var eggs: EggView
var bombs: BombView
var marks: PracticeView      # practice island only
var fx: Fx
var sounds: Sounds
var hud: Hud
var menus: Menus
var input := PlayerInput.new()
var governor := Governor.new()
var lan: Lan:               # games with others, in the local network or with a code, as chosen in the menu
	get: return menus.lan if menus else null
var camera := ChaseCamera.new()
var fighters: Array[ActorView] = []
var footwork: Footwork
var watched: Actor
const ASLEEP := 5.0         # seconds without a frame
var pause_unfocused := true # tests switch this off
var playing := false        # a match is on screen, running or paused
var _hud_layer := CanvasLayer.new()
var _fps := Label.new()
var _turn: ColorRect        # asks for landscape
var _pad := TouchPad.new()
var _bots_only := false     # --watch: no player, for looking and measuring
var _clock := 0.0
var _settling := 0          # frames after the start of a match that may take long: shaders are compiled
var _awake := Time.get_unix_time_from_system()
var _waiting := 0.0         # when the camera goes from the fallen dodo to its egg

func _ready() -> void:
	randomize()
	process_physics_priority = -10 # commands arrive before the simulation steps
	Menus.apply_language()
	_bots_only = OS.get_cmdline_user_args().has("--watch")
	add_child(camera)
	input.use_pad(_pad)
	input.pause.connect(pause)
	input.skip.connect(_skip)
	input.other.connect(_watch_other)
	Input.joy_connection_changed.connect(func(id: int, on: bool):
		Bindings.version += 1
		Bindings.menu_buttons()
		if not on and Bindings.device == "pad" and id == Bindings.pad_id:
			pause())
	Bindings.menu_buttons()
	Bindings.ask_steam()
	var often := Timer.new()
	often.wait_time = 2.0
	often.autostart = true
	often.timeout.connect(Bindings.ask_steam)
	add_child(often)
	add_child(input)
	add_child(governor)
	governor.level_changed.connect(_apply_graphics)
	sounds = Sounds.new()
	sounds.add_to_group("sounds") # menus click through this group
	add_child(sounds)
	_hud_layer.layer = 1
	add_child(_hud_layer)
	_hud_layer.add_child(_pad)
	var top := CanvasLayer.new()
	top.layer = 2
	add_child(top)
	menus = Menus.new()
	top.add_child(menus)
	for way: Lan in ([] if Device.web else [Lan.new()]) + ([Online.new()] if Online.possible() else []):
		add_child(way)
		menus.use(way)
		way.started.connect(_play_together)
		way.closed.connect(_cut_off)
	menus.lobby.connect(func(): menus.open("lobby"))
	_fps.position = Vector2(12, 8)
	top.add_child(_fps)
	_pad.slot_at = func(at: Vector2) -> int: return hud.slot_at(at)
	_pad.pause.connect(pause)
	_turn = _cover(top, tr("Tap here or turn the device sideways" if Device.can_turn() else "Turn the device sideways")) # the page does it, see html/head_include
	(_turn.get_child(0) as Label).add_theme_font_size_override("font_size", 76)
	_turn.visible = false
	_load_behind(_cover(top, tr("Loading")))
	get_viewport().size_changed.connect(_arrange)
	get_tree().quit_on_go_back = false
	menus.play.connect(play)
	menus.practice.connect(practice)
	menus.profile_changed.connect(_dress)
	menus.resume.connect(resume)
	menus.leave.connect(leave)
	menus.quit.connect(get_tree().quit)
	menus.settings_changed.connect(_setting)
	_choose_level()
	_new_island()
	for k in ["window", "fps", "show_fps", "sound", "music"]:
		if k != "window" or not Device.web: # refused before the first click, see play()
			_setting(k)
	menus.open("home")
	sounds.music(true)
	if _bots_only:
		play()

## ---- a match from start to end ----
## net: what Lan.started said about a match with others.
var _chosen := 0            # the choice the present island was made for

func _new_island(practice := false, net := {}) -> void:
	if session:
		for n: Node in [session, world, builds, sight, eggs, bombs, fx, hud]:
			n.queue_free()
		if marks:
			marks.queue_free()
			marks = null
		for f in fighters:
			f.queue_free()
		fighters.clear()
	if net:
		session = HostSession.new() if net.you == 0 else GuestSession.new()
		add_child(session)
		session.open_match(lan, net)
	else:
		session = Session.new()
		add_child(session)
		session.open(_seed(), "" if _bots_only else tr("You"), Menus.setting("bots"), practice)
	menus.practising = practice
	menus.at_stake = false
	Outfit.worn = net.looks if net else Outfit.cast([] if _bots_only else [Profiles.outfit()], session.sim.actors.size())
	world = WorldView.new()
	add_child(world)
	world.setup(session.sim.island)
	builds = BuildView.new()
	add_child(builds)
	sight = SeeThrough.new()
	sight.add(builds.nodes(), builds.material, preload("res://src/view/shaders/piece_cut.gdshader"))
	sight.add(world.props.solid_nodes(), Look.solid(), preload("res://src/view/shaders/stylized_cut.gdshader"))
	add_child(sight)
	eggs = EggView.new()
	add_child(eggs)
	eggs.setup(session.sim)
	bombs = BombView.new()
	add_child(bombs)
	bombs.setup(session.sim)
	if practice:
		marks = PracticeView.new()
		add_child(marks)
	fx = Fx.new()
	add_child(fx)
	fx.setup(func(id: int) -> Vector3: return fighters[id].muzzle())
	sounds.setup(func(id: int) -> Vector3: return session.sim.actors[id].position,
		func(id: int) -> Actor: return session.sim.actors[id] if id < session.sim.actors.size() else null)
	for a in session.sim.actors:
		var v: ActorView = ActorView.new()
		add_child(v)
		v.setup(a.id)
		fighters.append(v)
	hud = Hud.new()
	_hud_layer.add_child(hud)
	hud.setup(session.sim, session.me)
	hud.visible = false
	_hud_layer.move_child(hud, 0)
	_arrange()
	session.sim.event.connect(_on_event)
	footwork = Footwork.new(session.sim, fx, sounds)
	watched = session.me
	playing = false
	_apply_graphics()

## The look or the profile has changed while the island is only the background.
func _dress() -> void:
	if playing or _together():
		return
	Outfit.worn = Outfit.cast([] if _bots_only else [Profiles.outfit()], session.sim.actors.size())
	for f in fighters:
		f.dress(Outfit.of(f.id))
	eggs.dress()
	bombs.dress()

## known: how many maps everybody who plays has.
func _seed(known := Maps.LIST.size()) -> int:
	var s := randi() & 0x7fffffff
	var choice: int = Menus.setting("map")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			s = a.trim_prefix("--seed=").to_int()
		elif a.begins_with("--map="):
			choice = a.trim_prefix("--map=").to_int()
	_chosen = choice
	return Maps.join(Maps.pick(choice, known, Maps.of(session.sim.island.seed_value) if session and choice < 0 else -1), s)

func play() -> void:
	if lan and lan.on():
		if menus.can_start():
			lan.begin(_seed(lan.maps_known()), Menus.setting("lan_bots"), Menus.setting("bots"))
		return
	_ask_browser()
	if session.sim.tick > 0 or session.sim is Practice or _together() or _chosen != Menus.setting("map"):
		_new_island()
	_begin()

## The practice island: every move, every weapon and the egg, one step after the other.
func practice() -> void:
	_ask_browser()
	_new_island(true)
	_begin()

## A match with others, as host or guest.
func _play_together(info: Dictionary) -> void:
	_new_island(false, info)
	_begin()

## The way to the others is gone.
func _cut_off(why: String) -> void:
	if session is GuestSession:
		_new_island()
		input.set_active(false)
	menus.message = why
	menus.open("lan")

func _together() -> bool:
	return session is HostSession or session is GuestSession

## Browsers allow full screen only right after a click, so ask before the island is made: that can take a slow phone too long.
func _ask_browser() -> void:
	if Device.web:
		_setting("window")

func _begin() -> void:
	if _together():
		_ask_browser()
	# opponents may have been changed in the menu after the island was made
	if not _together():
		session.sim.bot_level = Menus.setting("bots")
	if not session is GuestSession:
		session.sim.set_flood(Menus.setting("flood"), Menus.setting("flood_way"))
	playing = true
	menus.at_stake = not _bots_only and not menus.practising
	_settling = 5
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
	if Device.web:
		_setting("window")
	input.set_active(true)

func leave() -> void:
	_count(false) # whoever leaves before the end has lost
	if lan:
		lan.leave()
	if playing or session.sim.tick > 0:
		_new_island()
	input.set_active(false)
	menus.open("home")

## Once for each match. Practice does not count, nor does a match that a broken connection has ended.
func _count(won: bool) -> void:
	if menus.at_stake:
		menus.at_stake = false
		Profiles.count(won)

func _finish() -> void:
	input.set_active(false)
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
		"practice":
			sounds.ui("click")
		"fire":
			if e.actor == watched.id:
				camera.kick += [0.0, 0.004, 0.03, 0.035, 0.0][e.weapon]
		"blast":
			camera.kick += 0.05 * clampf(1.0 - camera.position.distance_to(e.at) / 22.0, 0.0, 1.0)
		"harvest":
			if e.left > 0:
				world.prop_hit(e.prop)
			else:
				world.remove_prop(e.prop)
		"down":
			_waiting = _clock + 0.9 if e.actor == watched.id else _waiting
		"out":
			if e.actor == watched.id:
				_watch_next(e.by)
			if e.actor == session.me.id and not _bots_only:
				_count(false)
				if _together():
					_look_on()
				else:
					_finish()
		"over":
			if session is HostSession:
				lan.set_busy(false)
			if _bots_only:
				_again()
			elif e.winner == session.me.id:
				_count(true)
				_finish()
			elif _together() or session.me.in_match(): # the time is up
				_count(false)
				_finish()

func _again() -> void:
	await get_tree().create_timer(3.0).timeout
	play()

## Out, but the match of the others goes on: from now on the controls choose whom to watch.
func _look_on() -> void:
	input.watch()
	var s := session
	await get_tree().create_timer(1.6).timeout
	if s == session and playing and not s.sim.over and not menus.visible:
		input.set_active(true)

func _watch_next(by: int) -> void:
	# stay a moment with the one who fell
	var fallen := watched
	await get_tree().create_timer(1.4).timeout
	if watched != fallen: # somebody else was chosen meanwhile, or it is another match
		return
	if by >= 0 and session.sim.actors[by].in_match():
		_watch(session.sim.actors[by])
	else:
		_watch_other(1)

func _watch(a: Actor) -> void:
	watched = a
	_waiting = 0.0
	hud.watch(a)

## The next one who is still in the match, in either direction.
func _watch_other(way: int) -> void:
	var all := session.sim.actors
	for i in range(1, all.size() + 1):
		var a := all[posmod(watched.id + way * i, all.size())]
		if a.in_match() and a != session.me:
			if a != watched:
				_watch(a)
			return

## ---- every tick, every frame ----
func _physics_process(dt: float) -> void:
	if session.sim.running:
		footwork.step(dt, camera.position)
	if playing and not _bots_only and session.sim.running and (session.me.alive or session is GuestSession):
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
	eggs.update_from(sim, alpha, dt)
	bombs.update_from(sim, alpha)
	bombs.aim(sim, session.me, input.active and input.preview() == Rules.Kind.NONE, input.yaw, input.pitch, alpha)
	if marks:
		marks.update_from(sim as Practice, dt)
	var instead := eggs.place_of(watched.id) if watched.hatching > 0 and _clock > _waiting else Vector3.INF
	if not playing:
		camera.orbit(_clock, sim.island.top)
	elif watched == session.me and not _bots_only:
		camera.follow(watched, input.yaw, input.pitch, alpha, dt, instead)
		input.zoom = camera.fov / ChaseCamera.FOV
	else:
		camera.follow(watched, lerp_angle(watched.last_yaw, watched.yaw, alpha), lerpf(watched.last_pitch, watched.pitch, alpha), alpha, dt, instead)
	sight.update(camera.global_position, camera.focus, playing and (camera.blocked or builds.behind_posts(camera.global_position, camera.focus)), dt)
	hud.building = input.preview()
	hud.choosing = input.watching
	if input.active and Bindings.device == "pad":
		input.slow = _near_opponent()
	if input.mouse_lost() or _slept():
		pause()
	if playing and _together():
		_connection()
	_preview(sim)
	if _fps.visible:
		_fps.text = "%d fps  %s  %d%%" % [Engine.get_frames_per_second(), Quality.level, roundi(get_viewport().scaling_3d_scale * 100)]
		if session is GuestSession and lan:
			_fps.text += "  %d ms" % lan.latency()

func _connection() -> void:
	var s := ""
	if session is HostSession:
		s = tr("Waiting for the others") if (session as HostSession).waiting else ""
	elif not session.sim.over and (session as GuestSession).silence() > 1.0:
		s = tr("Waiting for the others") if session.sim.tick == 0 else tr("No connection")
	hud.network(s)

## The device was asleep since the last frame: the clock on the wall went on, the game did not.
func _slept() -> bool:
	var now := Time.get_unix_time_from_system()
	var gap := now - _awake
	_awake = now
	if _settling > 0:
		_settling -= 1
		return false
	return gap > ASLEEP and pause_unfocused

## Half speed while an opponent is close to the crosshair: thumbs on a stick are less exact than a mouse.
func _near_opponent() -> float:
	var ahead := -camera.global_basis.z
	for a in session.sim.actors:
		if a != session.me and a.alive:
			var d := a.position + Vector3.UP - camera.position
			if d.length_squared() < 3600.0 and d.normalized().dot(ahead) > 0.9965:
				return 0.5
	return 1.0

## ---- fingers or mouse, shape of the screen ----
## Letters and digits mean a keyboard; phones send keys for back and volume, too. On phones a mouse button or a stick that
## moves is no reason to take the buttons away: browsers report fingers as a mouse as well, and some sensors as a controller.
func _input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_HIDDEN:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if Device.deck and (ev is InputEventScreenTouch or ev is InputEventMouseButton):
		return # screen, trackpads and gyro help out, but the buttons stay the ones that are shown
	if ev is InputEventScreenTouch and ev.pressed:
		_use_touch(true)
		if input.active and hud.skips(ev.position):
			_skip()
	elif (ev is InputEventKey and ev.pressed and ev.physical_keycode in range(KEY_SPACE, KEY_Z + 1)) or (ev is InputEventMouseButton and ev.pressed and ev.device != InputEvent.DEVICE_ID_EMULATION and not Device.handheld):
		_use_touch(false)
		Bindings.use("keys")
	elif (ev is InputEventJoypadButton and ev.pressed) or (ev is InputEventJoypadMotion and absf(ev.axis_value) > 0.5 and (Bindings.device == "pad" or not Device.handheld)):
		_use_touch(false)
		if not input.active and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_HIDDEN # until it moves
		if Bindings.device != "pad" or ev.device != Bindings.pad_id:
			Bindings.use("pad", ev.device)
			Bindings.menu_buttons()

func _skip() -> void:
	if input.active and session.sim is Practice:
		(session.sim as Practice).skip()

func _use_touch(on: bool) -> void:
	if on == Device.touch:
		return
	Device.touch = on
	_arrange()
	if input.active:
		input.set_active(true)

func _arrange() -> void:
	var inset := Device.insets(get_viewport())
	if hud:
		hud.arrange(Device.touch, inset)
	_pad.arrange(inset)
	var s := get_viewport().get_visible_rect().size
	_turn.visible = Device.handheld and s.y > s.x
	if _turn.visible:
		pause()

## A plain page with one line of text above everything else.
func _cover(to: Node, text: String) -> ColorRect:
	var c := ColorRect.new()
	c.color = Color("14233f") # like the start screen
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	to.add_child(c)
	var l := Label.new()
	l.theme = UiTheme.theme()
	l.text = text
	l.add_theme_font_size_override("font_size", 76 if to.get_viewport().get_visible_rect().size.y > 1280 else 34)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.add_child(l)
	return c

## The first picture of the island takes seconds on slow graphics (shaders are compiled), so say so before it.
func _load_behind(cover: ColorRect) -> void:
	var v := get_viewport()
	v.disable_3d = true
	for i in 3:
		await get_tree().process_frame
	v.disable_3d = false
	for i in 2:
		await get_tree().process_frame
	cover.queue_free()
	governor.settle()

func _preview(sim: MatchSim) -> void:
	var t := {}
	if input.active and input.preview() != Rules.Kind.NONE and not session.me.busy() and session.me.alive:
		t = sim.grid.target(session.me, input.preview())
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
	if what == NOTIFICATION_WM_GO_BACK_REQUEST: # Android
		if input.active:
			pause()
		elif menus.page == "home":
			get_tree().quit()
		elif menus.visible:
			menus.back()
	if what == NOTIFICATION_WM_CLOSE_REQUEST and menus:
		_count(false)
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
	eggs.apply_quality()
	fx.apply_quality()
	builds.apply_quality()
	for f in fighters:
		f.apply_quality()

func _setting(key: String) -> void:
	match key:
		"touch_places", "touch_side":
			_arrange()
		"outfit":
			_dress()
		"graphics":
			Prefs.put("auto_level", Quality.guess()) # start measuring afresh
			_choose_level()
			_apply_graphics()
			governor.restart()
		"scale":
			_apply_graphics()
		"window":
			var full: bool = Menus.setting("window") == "fullscreen"
			if Device.can_fullscreen() and DisplayServer.get_name() != "headless" and not OS.get_cmdline_args().has("--resolution"):
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if full else DisplayServer.WINDOW_MODE_WINDOWED)
		"fps":
			var f: int = Menus.setting("fps")
			# "display" caps just above the refresh rate: vsync does the pacing, the cap catches drivers that ignore it
			# on a Deck the rate can change at any time from outside, 90 is the most its screen does
			var hz := 90.0 if Device.deck else DisplayServer.screen_get_refresh_rate()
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
