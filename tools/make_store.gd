extends SceneTree
## Screenshots for Google Play, 1920 x 1080, as on a phone: store/make.sh calls it for both languages.
##   TW_HOME=$(mktemp -d) OUT=/abs/folder LANG2=de tests/run.sh --resolution 1920x1080 -s tools/make_store.gd -- --touch --level=high --seed=7
## Real matches, only the opponents are put where they can be seen.
var m: Node
var sim: MatchSim
var me: Actor
var out := OS.get_environment("OUT")
var only := OS.get_environment("ONLY")
const LOOKS := [[0, 12, 1, 1, 0, 0, 0, 0], [2, 1, 1, 13, 0, 0, 0, 0], [3, 12, 5, 12, 2, 0, 0, 0], [6, 12, 2, 9, 0, 0, 1, 0],
	[9, 1, 4, 0, 0, 0, 2, 1], [4, 1, 6, 10, 0, 1, 0, 0], [1, 13, 4, 6, 0, 0, 0, 0], [12, 6, 3, 11, 0, 0, 0, 0]]

func _initialize() -> void: go()

func frames(n: int) -> void:
	for i in n: await process_frame

func shot(n: String) -> void:
	RenderingServer.force_draw()
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	if img.get_size() != Vector2i(1920, 1080): print("size ", img.get_size())
	img.save_png("%s/%s.png" % [out, n])
	print(n)

func begin(map: int) -> void:
	if m.playing: m.leave()
	Prefs.put("map", map)
	await frames(5)
	m.play()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	sim = m.session.sim
	me = m.session.me
	for i in 8:
		Outfit.worn[i] = LOOKS[i]
		m.fighters[i].dress(LOOKS[i])
		var a: Actor = sim.actors[i]
		if a == me: continue
		a.bot = null
		a.cmd = Command.new()
	m.eggs.dress()
	await frames(20)

func ground(x: float, z: float) -> Vector3:
	var hit := sim.ray(Vector3(x, 60, z), Vector3(x, -5, z), Rules.L_WORLD)
	return hit.position if hit else Vector3(x, -9, z)

func put(a: Actor, at: Vector3, yaw: float, weapon: int) -> void:
	a.position = at + Vector3(0, 0.05, 0); a.last_pos = a.position; a.velocity = Vector3.ZERO
	a.yaw = yaw; a.last_yaw = yaw
	a.weapon = weapon
	a.cmd.yaw = yaw; a.cmd.weapon = -1

## Somewhere from where all places ahead are on open, even ground. Places: x to the right, y ahead.
func find(places: Array, steep: float, from := 0) -> Array:
	for i in range(from, 9000):
		var p := ground(fposmod(i * 37.7, 130.0) - 65.0, fposmod(i * 91.3, 130.0) - 65.0)
		if p.y < 2.0 or p.y > 14.0: continue
		var yaw := i * 0.7
		var ahead := Vector3(-sin(yaw), 0, -cos(yaw))
		var right := Vector3(cos(yaw), 0, -sin(yaw))
		var ok := sim.ray(p + Vector3(0, 2.4, 0), p + Vector3(0, 2.8, 0) - ahead * 5.0, Rules.L_WORLD).is_empty()
		for side: float in [-1.0, 1.0]: # nothing big right beside the camera
			ok = ok and sim.ray(p + Vector3(0, 1.5, 0), p + Vector3(0, 1.5, 0) + right * side * 4.0, Rules.L_WORLD).is_empty() \
				and sim.ray(p + Vector3(0, 1.8, 0) - ahead * 3.0, p + Vector3(0, 1.8, 0) - ahead * 3.0 + right * side * 4.0, Rules.L_WORLD).is_empty()
		for q: Vector2 in places:
			var t := ground(p.x + right.x * q.x + ahead.x * q.y, p.z + right.z * q.x + ahead.z * q.y)
			ok = ok and absf(t.y - p.y) < steep and sim.ray(p + Vector3(0, 1.8, 0), t + Vector3(0, 1.2, 0), Rules.L_WORLD).is_empty()
			if not ok: break
		if ok: return [p, yaw, ahead, right, i]
	print("no place found")
	return [Vector3(0, 8, 0), 0.0, Vector3.FORWARD, Vector3.RIGHT, 0]

func there(w: Array, q: Vector2) -> Vector3:
	return ground(w[0].x + w[3].x * q.x + w[2].x * q.y, w[0].z + w[3].z * q.x + w[2].z * q.y)

func stand(w: Array, pitch: float, weapon: int) -> void:
	me.tiers = [1, 2, 2, 1, 1]; me.ammo = [0, 28, 10, 1, 2]; me.timber = 120; me.armor = 50; me.spare = 5
	put(me, w[0], w[1], weapon)
	m.input.yaw = w[1]; m.input.pitch = pitch

func fight(name_: String, places: Array, steep: float, pitch: float, from := 0) -> void:
	var w := find(places, steep, from)
	print(name_, " ", w[4])
	stand(w, pitch, 1)
	for i in 7: # the others first out of sight
		var a: Actor = sim.actors[i + 1]
		if i < places.size():
			var at := there(w, places[i])
			put(a, at, w[1] + PI + [0.5, -0.5, 0.25, -0.9, 0.9, 0.0, 0.4][i], [1, 2, 3, 1, 2, 1, 1][i])
			a.cmd.yaw = a.yaw
		else:
			put(a, ground(-60 + i * 4, 60), 0, 1)
	await frames(50)
	for a in sim.actors:
		if a != me and a.id <= places.size(): a.cmd.buttons = Command.FIRE
	await frames(7)
	await shot(name_)
	for a in sim.actors: a.cmd.buttons = 0

func go() -> void:
	await process_frame
	Prefs.put("language", OS.get_environment("LANG2"))
	Prefs.put("name", "Kai")
	Prefs.put("outfit", LOOKS[0])
	Prefs.put("recent", [true, true, true])
	Prefs.put("matches", 3); Prefs.put("wins", 3)
	m = load("res://main.tscn").instantiate()
	m.pause_unfocused = false
	root.add_child(m)
	await frames(60)
	var all := only == ""
	if all or "1" in only:
		await begin(0)
		await fight("1-fight", [Vector2(-3.4, 5.5), Vector2(1.5, 5), Vector2(3.6, 8.5), Vector2(-1.4, 11)], 0.9, -0.02)
	if all or "2" in only:
		await begin(0)
		var q := [Vector2(1.6, 5), Vector2(-3.6, 6.5), Vector2(3.6, 9), Vector2(0.4, 3)]
		var w := find(q, 0.8, 1000)
		stand(w, -0.1, 1)
		put(sim.actors[2], there(w, q[0]), w[1] + PI - 0.5, 1)
		put(sim.actors[4], there(w, q[1]), w[1] + PI + 0.4, 2)
		put(sim.actors[3], there(w, q[2]), w[1] + PI + 0.2, 3)
		sim.eggs[0].lay(there(w, q[0]) + Vector3(0, 0.6, 0))
		sim.eggs[4].lay(there(w, Vector2(-2.2, 4.6)) + Vector3(0, 0.45, 0))
		await frames(4)
		sim.eggs[0].pick_up(sim.actors[2])
		await frames(50)
		await shot("2-egg")
	if all or "3" in only:
		await begin(0)
		var q := [Vector2(-5, 8), Vector2(6, 8), Vector2(6, 20), Vector2(-5, 20), Vector2(0, 14), Vector2(0, 8), Vector2(0, 20)]
		var w := find(q, 1.0, 900)
		stand(w, 0.16, 1)
		var c: Vector3 = there(w, Vector2(1, 10))
		var x := floori(c.x / Rules.CELL); var z := floori(c.z / Rules.CELL)
		var d := Vector2i(roundi(w[2].x), 0) if absf(w[2].x) > absf(w[2].z) else Vector2i(0, roundi(w[2].z))
		var side := Vector2i(-d.y, d.x)
		var by: Actor = sim.actors[5]
		var at := func(a: int, b: int) -> Vector2i: return Vector2i(x, z) + d * a + side * b
		for k in 3: part(Rules.Kind.RAMP, at.call(k, 0), c.y + k * 3.0, d, by)
		for h in 3:
			for b: int in [1, 2]:
				part(Rules.Kind.WALL, at.call(0, b), c.y + h * 3.0, d, by)
				part(Rules.Kind.DECK, at.call(1, b), c.y + (h + 1) * 3.0, d, by)
		part(Rules.Kind.DECK, at.call(3, 0), c.y + 9.0, d, by)
		await frames(40)
		var size := Rules.CELL
		for v in [[5, 1, 0, 6.2, 2], [2, 1, 1, 9.4, 3], [3, 1, 2, 9.4, 1]]:
			var cell: Vector2i = at.call(v[1], v[2])
			put(sim.actors[v[0]], Vector3((cell.x + 0.5) * size, c.y + v[3], (cell.y + 0.5) * size), w[1] + PI, v[4])
		await frames(60)
		await shot("3-build")
	if all or "4" in only:
		await begin(3)
		await fight("4-fortress", [Vector2(-3.4, 6), Vector2(1.6, 5), Vector2(3, 9)], 0.9, 0.1)
	if m.playing: m.leave()
	if all or "5" in only:
		await frames(10)
		m.menus.open("profile")
		Prefs.put("outfit", LOOKS[2])
		m.menus.open("profile")
		await frames(70)
		await shot("5-looks")
	if all or "6" in only:
		Prefs.put("map", 3)
		m.menus.open("maps")
		await frames(40)
		await shot("6-maps")
	quit()

func part(kind: int, cell: Vector2i, base: float, d: Vector2i, by: Actor) -> void:
	var s: Dictionary = sim.grid._slot(kind, cell, base, d)
	if s: sim.grid.place(s, by)
