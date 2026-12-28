extends SceneTree
## Computes every sound with Synth and stores it compressed in assets/sounds. Run again after changing synth.gd:
##   godot --headless --path . -s tools/bake_sounds.gd

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/sounds")
	var total := 0
	for n: String in Synth.all():
		var raw := Synth.sound(n)
		var tmp := OS.get_cache_dir().path_join("exile_bobo_bake.wav")
		raw.save_to_wav(tmp)
		var s := AudioStreamWAV.load_from_file(tmp, {"compress/mode": 2, "edit/trim": false, "edit/normalize": false})
		DirAccess.remove_absolute(tmp)
		s.loop_mode = raw.loop_mode
		s.loop_begin = raw.loop_begin
		s.loop_end = raw.loop_end
		var bad := ResourceSaver.save(s, "res://assets/sounds/%s.res" % n)
		if bad or absf(s.get_length() - raw.get_length()) > 0.01:
			printerr("failed: ", n)
			quit(1)
			return
		total += s.data.size()
	print("%d sounds, %.1f MB" % [Synth.all().size(), total / 1048576.0])
	quit()
