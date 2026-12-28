extends SceneTree
## Checks the stored sounds, writes them as WAV if OUT is set, and then plays a mock match through the pool.
##   OUT=/abs/dir tests/run.sh --headless -s tests/sounds.gd
func _initialize() -> void: go()

func go() -> void:
	await process_frame
	var out := OS.get_environment("OUT")
	var s := Sounds.new()
	root.add_child(s)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	s.setup(func(id: int) -> Vector3: return Vector3(id * 4.0, 1.0, -5.0))
	var bytes := 0
	for n in Synth.all():
		var w := Sounds.stream_of(n)
		bytes += w.data.size()
		if out != "":
			Synth.sound(n).save_to_wav(out + "/" + n + ".wav")
	print("sample memory %.1f MB" % (bytes / 1048576.0))
	s.music(true)
	for i in 10:
		await process_frame
	var nodes := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var rng := RandomNumberGenerator.new()
	var events := [{"type": "weapon", "actor": 0, "weapon": 2}, {"type": "reload", "actor": 0, "time": 0.3}, {"type": "no_timber", "actor": 0},
		{"type": "jump", "actor": 1}, {"type": "hit", "actor": 1, "by": 0, "damage": 9.0, "head": false, "at": Vector3.ZERO},
		{"type": "hit", "actor": 0, "by": 1, "damage": 9.0, "head": true, "at": Vector3.ZERO},
		{"type": "impact", "at": Vector3(1, 0, -4), "normal": Vector3.UP, "what": "ground", "by": 1},
		{"type": "harvest", "prop": 0, "at": Vector3(1, 1, -3), "actor": 0, "amount": 24, "left": 1},
		{"type": "built", "piece": 1, "kind": 1, "xf": Transform3D(), "actor": 2}, {"type": "broken", "piece": 1},
		{"type": "pickup", "actor": 0, "crate": 1, "loot": {"type": "armor", "amount": 50}},
		{"type": "out", "actor": 3, "by": 0, "place": 4}, {"type": "tide", "stage": 1}, {"type": "over", "winner": 0}]
	for i in 400:
		s.on_event({"type": "fire", "actor": i % 8, "weapon": i % 4, "ends": PackedVector3Array()}, 0)
		s.on_event(events[i % events.size()], 0)
		s.step(Vector3(1, 0, -2), ["grass", "sand", "wood", "water", "rock"][i % 5])
		s.ui("hover" if i % 2 == 0 else "click")
		s.set_tide(i * 0.01)
		await process_frame
		if i % 8 == 0:
			OS.delay_msec(20)
	s.splash(Vector3(2, 0, -2))
	print("nodes %d -> %d, voices busy %d/%d and %d/%d, tension %.2f" % [nodes, Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		s._voices.filter(func(p: Node) -> bool: return p.playing).size(), Sounds.VOICES,
		s._own.filter(func(p: Node) -> bool: return p.playing).size(), Sounds.OWN_VOICES, s._tension])
	s.queue_free()
	for i in 20:
		OS.delay_msec(30) # let the mixer drop its playbacks
		await process_frame
	quit()
