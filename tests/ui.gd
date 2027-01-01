extends SceneTree
## Menus in both languages at two sizes, saved choices, and the HUD over a running match with faked events.
##   TW_HOME=/tmp/x OUT=/abs/folder tests/run.sh --resolution 1280x720 -s tests/ui.gd -- [menus] [hud]
## With --deck as on a Steam Deck. Without a window (--headless) only the checks run. Settings are changed: always use a scratch TW_HOME.

const PAGES := ["home", "who", "profile", "lan", "lobby", "maps", "ask", "code", "codelobby", "pause", "sure", "result", "help", "settings0", "settings1", "settings2", "settings3", "buttons0", "buttons1", "touch", "settings2t", "licenses"]
const SIZES := [Vector2i(1280, 720), Vector2i(2560, 1080)]

var fails := 0
var out := ""
var draws := false

func check(what: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	fails += int(not ok)

func _initialize() -> void:
	go()

func go() -> void:
	await process_frame
	out = OS.get_environment("OUT")
	draws = DisplayServer.get_name() != "headless" and out != ""
	var args := OS.get_cmdline_user_args()
	Texts.install()
	if args.is_empty() or args.has("menus"):
		await menus()
	if args.is_empty() or args.has("hud"):
		await hud()
	print("FAILED" if fails else "ALL OK")
	quit(fails)

## A view of the given logical height as the stretch mode "expand" would make it.
func view(window: Vector2i) -> SubViewport:
	var v := SubViewport.new()
	var k := minf(window.x / 1280.0, window.y / 720.0)
	v.size = window
	v.size_2d_override = Vector2i((Vector2(window) / k).round())
	v.size_2d_override_stretch = true
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	v.gui_disable_input = false
	root.add_child(v)
	return v

func shot(v: SubViewport, file: String) -> void:
	if not draws:
		return
	await RenderingServer.frame_post_draw
	v.get_texture().get_image().save_png(out.path_join(file + ".png"))

func frames(n: int) -> void:
	for i in n:
		await process_frame

## stands in for the island behind the menus
func backdrop(v: SubViewport) -> void:
	var sky := ColorRect.new()
	sky.color = Look.SKY_LOW
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.add_child(sky)
	for q in [[0.55, Look.WATER, 0.62, 1.0], [0.6, Look.SAND, 0.56, 0.3], [0.62, Look.GRASS, 0.5, 0.24]]:
		var p := Polygon2D.new()
		var s := Vector2(v.size_2d_override)
		p.color = q[1]
		if q[3] == 1.0:
			p.polygon = [Vector2(0, s.y * q[2]), Vector2(s.x, s.y * q[2]), s, Vector2(0, s.y)]
		else:
			p.polygon = [Vector2(s.x * (q[0] - q[3]), s.y * 0.72), Vector2(s.x * q[0], s.y * (q[2] - q[3])), Vector2(s.x * (q[0] + q[3]), s.y * 0.72)]
		v.add_child(p)

func overflowing(n: Node, bad: PackedStringArray, screen: Rect2) -> void:
	if n is Button and n.is_visible_in_tree():
		var b := n as Button
		var f := b.get_theme_font("font")
		var px := b.get_theme_font_size("font_size")
		var room := b.size.x - b.get_theme_stylebox("normal").get_minimum_size().x
		for line in b.text.split("\n"):
			if f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room + 1.0:
				bad.append("button '%s'" % line)
		if not screen.grow(1).encloses(b.get_global_rect()):
			bad.append("off screen '%s' %s" % [b.text, b.get_global_rect()])
	if n is PanelContainer and n.is_visible_in_tree() and not screen.grow(1).encloses(n.get_global_rect()):
		bad.append("panel off screen %s" % n.get_global_rect())
	for c in n.get_children():
		overflowing(c, bad, screen)

func menus() -> void:
	# a match that is over, for the result page
	var sim := MatchSim.new()
	root.add_child(sim)
	sim.setup(5, [])
	sim.time = 431.0
	var me := sim.actors[0]
	me.alive = false
	me.place = 3
	me.kills = 2
	sim.actors[1].place = 1
	Prefs.put("matches", 12)
	Prefs.put("wins", 3)
	Prefs.put("recent", [true, false, false, true, false, false, false, false, true, false])
	while Profiles.list().size() < Profiles.MOST:
		Profiles.add()
		Prefs.put("name", "WWWWWWWWWWWWWWWW")
	for lang in ["en", "de"] if not OS.has_environment("ONLY") else [OS.get_environment("ONLY")]:
		for window in [Vector2i(1280, 800)] if Device.deck else SIZES:
			Prefs.put("language", lang)
			var v := view(window)
			backdrop(v)
			var m := Menus.new()
			v.add_child(m)
			var lan := Lan.new() # never opened: only its lists are shown
			m.use(lan)
			var far := Online.new()
			m.use(far)
			far.role = Lan.HOST
			far.code = "WWWWWWWW"
			far.meeting.reachable = true
			lan.role = Lan.HOST
			for i in 8:
				lan.people.append({"name": "WWWWWWWWWWWWWWWW"})
				far.people.append({"name": "WWWWWWWWWWWWWWWW"})
				lan.finder.games[i] = {"name": "WWWWWWWWWWWWWWWW", "address": "192.168.100.100", "port": 1, "people": i, "most": 8, "busy": i == 0, "proto": Lan.PROTO + int(i == 2), "age": 0.0}
			for p in PAGES:
				Device.touch = p in ["touch", "settings2t"]
				if p.begins_with("settings"):
					m.tab = int(p[8])
					m.open("settings")
				elif p.begins_with("buttons"):
					m.pad_page = p.ends_with("1")
					m.open("buttons")
				elif p in ["ask", "code", "codelobby"]:
					Prefs.put("way", "code")
					Prefs.put("online", p != "ask")
					m._pick_way()
					m.message = "The meeting point on the internet cannot be reached" if p == "code" else ""
					m.open("lobby" if p == "codelobby" else "lan")
					Prefs.put("way", "near")
					m._pick_way()
				elif p == "lan":
					m.message = "The other device has a different version"
					m.open(p)
				elif p == "result":
					m.show_result(sim, me)
				else:
					m.open(p)
				await frames(4)
				var bad := PackedStringArray()
				overflowing(m, bad, Rect2(Vector2.ZERO, Vector2(v.size_2d_override)))
				check("%s %s %d fits %s" % [lang, p, window.x, ", ".join(bad)], bad.is_empty())
				await shot(v, "%s_%d_%s" % [lang, window.x, p])
				if p == "pause" and v.gui_get_focus_owner():
					v.gui_get_focus_owner().grab_focus()
					await frames(20)
					await shot(v, "%s_%d_focus" % [lang, window.x])
			lan.role = Lan.OFF
			v.queue_free()
			lan.free()
			far.free()
			await frames(2)
	await closing()
	await choices()
	sim.queue_free()

func closing() -> void:
	var v := view(SIZES[0])
	var m := Menus.new()
	v.add_child(m)
	var lan := Lan.new()
	m.use(lan)
	var left := [0]
	m.leave.connect(func(): left[0] += 1)
	lan.role = Lan.HOST
	lan.people.append({"name": "a"})
	for p in ["lobby", "result"]:
		m.open(p)
		for i in 5:
			m.back()
		check("host in %s: Back again and again closes nothing" % p, left[0] == 0 and m.page == "sure")
		m.back()
		check("and returns", m.page == p)
	for p in ["lobby", "pause", "result"]:
		m.open(p)
		for b in m.find_children("*", "Button", true, false):
			if b.text in [m.tr("Leave the game"), m.tr("Menu")]:
				b.pressed.emit()
				break
		check("the button in %s asks" % p, m.page == "sure" and left[0] == 0)
	(m.find_child("CloseGame", true, false) as Button).pressed.emit()
	check("then it closes", left[0] == 1)
	lan.role = Lan.GUEST
	m.open("lobby")
	m.back()
	check("a guest is not asked", left[0] == 2)
	lan.role = Lan.OFF
	v.queue_free()
	lan.free()

func choices() -> void:
	Prefs.put("language", "en")
	var v := view(SIZES[0])
	var m := Menus.new()
	v.add_child(m)
	var seen := []
	m.settings_changed.connect(func(k): seen.append(k))
	m.tab = 0
	m.open("settings")
	for b in ["graphics_low", "scale_70", "window_fullscreen", "fps_-1", "show_fps_true"]:
		(m.find_child(b, true, false) as Button).pressed.emit()
	m.tab = 1
	m.open("settings")
	(m.find_child("sound", true, false) as HSlider).value = 35
	(m.find_child("music", true, false) as HSlider).value = 0
	m.tab = 2
	m.open("settings")
	(m.find_child("mouse", true, false) as HSlider).value = 1.7
	(m.find_child("invert_y_true", true, false) as Button).pressed.emit()
	m.tab = 3
	m.open("settings")
	(m.find_child("bots_2", true, false) as Button).pressed.emit()
	(m.find_child("language_de", true, false) as Button).pressed.emit()
	Prefs._file = null # read back from disk
	var want := {"graphics": "low", "scale": 70, "window": "fullscreen", "fps": -1, "show_fps": true,
		"sound": 35, "music": 0, "invert_y": true, "bots": 2, "language": "de"}
	for k in want:
		check("saved %s = %s" % [k, want[k]], Menus.setting(k) == want[k] and seen.has(k))
	check("saved mouse = 1.7", is_equal_approx(Menus.setting("mouse"), 1.7) and seen.has("mouse"))
	check("language applied", TranslationServer.get_locale().begins_with("de"))

	# Esc steps back through the pages
	var got := []
	m.resume.connect(func(): got.append("resume"))
	m.open("pause")
	m.open("settings")
	m.open("licenses")
	m.back()
	m.back()
	m.back()
	check("back goes licenses, settings, pause, game", m.page == "pause" and got == ["resume"])
	v.queue_free()
	Prefs.put("language", "auto")
	for k in Menus.DEFAULTS:
		Prefs.put(k, Menus.DEFAULTS[k])

func hud() -> void:
	Prefs.put("language", OS.get_environment("LANGUAGE_UI") if OS.has_environment("LANGUAGE_UI") else "de")
	Menus.apply_language()
	var window: Vector2i = root.size
	var v := view(window)
	v.own_world_3d = true
	var sim := MatchSim.new()
	v.add_child(sim)
	sim.setup(100, ["Du"])
	var env := WorldEnvironment.new()
	env.environment = Look.make_environment()
	v.add_child(env)
	var sun := Look.make_sun()
	Look.balance(sun, env.environment)
	v.add_child(sun)
	var me := sim.actors[0]
	var h := Hud.new()
	h.theme = UiTheme.theme()
	var layer := CanvasLayer.new()
	v.add_child(layer)
	sim.start()
	stand_in(v, sim.island)
	var cam := Camera3D.new()
	v.add_child(cam)
	cam.current = true
	layer.add_child(h)
	h.setup(sim, me)
	sim.event.connect(h.on_event)
	await frames(30)
	follow(cam, me)
	var other := sim.actors[1]
	me.tiers = [1, 2, 1, 3, 0]
	me.ammo = [0, 19, 5, 0, 0]
	me.hp = 100.0
	me.armor = 50.0
	me.timber = 230
	await frames(10)
	await shot(v, "hud_1_calm")
	await cost(v, h, "calm")

	var front := func() -> Vector3: return me.global_position + me.forward() * 8.0 + Vector3(0, 1.4, 0)
	for i in 3:
		h.on_event({"type": "fire", "actor": me.id, "weapon": me.weapon, "ends": PackedVector3Array()})
		h.on_event({"type": "hit", "actor": other.id, "by": me.id, "damage": 10.0, "head": false, "at": front.call()})
	h.on_event({"type": "hit", "actor": sim.actors[2].id, "by": me.id, "damage": 15.0, "head": true, "at": front.call() + me.forward().cross(Vector3.UP) * 2.5})
	other.global_position = me.global_position + me.forward().cross(Vector3.UP) * 12.0
	me.hp = 46.0
	me.armor = 8.0
	h.on_event({"type": "hit", "actor": me.id, "by": other.id, "damage": 42.0, "head": false, "at": me.eye()})
	h.on_event({"type": "pickup", "actor": me.id, "crate": 1, "loot": {"type": "weapon", "id": 2, "tier": 2}})
	h.on_event({"type": "pickup", "actor": me.id, "crate": 2, "loot": {"type": "armor", "amount": 50}})
	h.on_event({"type": "out", "actor": sim.actors[3].id, "by": sim.actors[4].id, "place": 8})
	h.on_event({"type": "out", "actor": sim.actors[5].id, "by": -1, "place": 7})
	me.kills = 1
	h.on_event({"type": "out", "actor": sim.actors[6].id, "by": me.id, "place": 6})
	h.building = Rules.Kind.RAMP
	await seconds(0.18)
	follow(cam, me)
	await shot(v, "hud_2_fight")
	await cost(v, h, "fight")

	h.building = 0
	# keep the tide where the test puts it
	sim.running = false
	me.weapon = Rules.Weapon.HORN
	me.reloading = 1.0
	me.timber = 4
	sim.rising = true
	sim.phase_left = 8.0
	sim.phase_length = Rules.RISE
	sim.tide = me.global_position.y + 1.6
	me.in_water = true
	h.on_event({"type": "tide", "stage": 1})
	h.on_event({"type": "no_timber", "actor": me.id})
	await seconds(0.7)
	await shot(v, "hud_3_water")

	for w in [0, 1, 2, 3]:
		me.weapon = w
		me.reloading = 0.0
		me.in_water = false
		await seconds(0.1)
		h.on_event({"type": "hit", "actor": other.id, "by": me.id, "damage": 9.0, "head": w == 3, "at": front.call()})
		await frames(3)
		await shot(v, "hud_4_cross%d" % w)

	# many events at once must not add nodes
	var before := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	for i in 100:
		h.on_event({"type": "hit", "actor": i % 7 + 1, "by": me.id, "damage": 5.0, "head": false, "at": front.call()})
		h.on_event({"type": "hit", "actor": me.id, "by": i % 7 + 1, "damage": 5.0, "head": false, "at": me.eye()})
		h.on_event({"type": "harvest", "actor": me.id, "amount": 24, "left": 2, "prop": 0, "at": Vector3.ZERO})
		if i % 10 == 0:
			await process_frame
	check("no nodes allocated during play", Performance.get_monitor(Performance.OBJECT_NODE_COUNT) == before)

	me.alive = false
	h.on_event({"type": "out", "actor": me.id, "by": other.id, "place": 4})
	h.choosing = true
	h.watch(other)
	await seconds(0.5)
	await shot(v, "hud_5_out")
	check("spectator hides own controls", not h._weapons.visible and not h._crosshair.visible)

	Prefs.put("language", "auto")

## canvas draw calls of the interface, in total and part by part
func cost(v: SubViewport, h: Hud, state: String) -> void:
	if not draws:
		return
	var total := await calls(v)
	var parts := PackedStringArray()
	for c in h.get_children():
		var was: bool = c.visible
		c.visible = false
		var less := total - await calls(v)
		c.visible = was
		parts.append("%s %d" % [c.get_script().resource_path.get_file().get_basename(), less])
	print("HUD draw calls %s: %d (%s)" % [state, total, ", ".join(parts)])

func calls(v: SubViewport) -> int:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	return RenderingServer.viewport_get_render_info(v.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)

func seconds(t: float) -> void:
	await create_timer(t).timeout

func follow(cam: Camera3D, me: Actor) -> void:
	var pivot := Rules.pivot(me.global_position, me.yaw, false)
	cam.global_transform = Transform3D(Rules.look_basis(me.yaw, -0.12), pivot - (-Rules.look_basis(me.yaw, -0.12).z) * 4.5)

## the island's ground and sea, only to have a bright world behind the interface
func stand_in(v: SubViewport, island: Island) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in Island.N:
		for i in Island.N:
			for q in [[0, 0], [1, 0], [0, 1], [1, 0], [1, 1], [0, 1]]:
				var x: float = (i + q[0]) * Island.STEP - Island.HALF
				var z: float = (j + q[1]) * Island.STEP - Island.HALF
				var y := island.height(x, z)
				st.set_color(Look.SAND if y < 1.6 else (Look.GRASS if y < 14 else Look.ROCK))
				st.add_vertex(Vector3(x, y, z))
	st.generate_normals()
	var ground := MeshInstance3D.new()
	ground.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	ground.material_override = m
	v.add_child(ground)
	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1000, 1000)
	sea.mesh = plane
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Look.WATER
	sea.material_override = sm
	v.add_child(sea)
