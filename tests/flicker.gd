extends SceneTree
## Looks for real flicker in the running game: pixels that jump and jump back from one frame to the next.
##   TW_HOME=/tmp/x OUT=/abs/worst.png tests/run.sh --resolution 960x540 -s tests/flicker.gd -- --level=low --seed=7
const JUMP := 40                # of 255, on any channel
var m: Node
var fails := 0

func _initialize() -> void: go()

func go() -> void:
	await process_frame
	m = load("res://main.tscn").instantiate()
	m.pause_unfocused = false
	root.add_child(m)
	await create_timer(1.0).timeout
	m.play()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var me: Actor = m.session.me
	await create_timer(1.0).timeout
	await series("standing", 0.0, false)
	await series("turning", 0.25, false)
	await series("running", 0.0, true)
	print("FAILED" if fails else "ALL OK")
	quit(fails)

func series(what: String, turn: float, run: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = KEY_W; e.keycode = KEY_W; e.pressed = run
	Input.parse_input_event(e)
	await create_timer(0.4).timeout
	var a := PackedByteArray(); var b := PackedByteArray()
	var keep := [] # saved at the end: writing files in between would itself make the picture jump
	var size := root.size
	var worst := 0.0; var sum := 0.0; var n := 0
	for i in 40:
		m.input.yaw += turn / 60.0
		await process_frame
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		var c := im.get_data()
		if a.size() == c.size():
			var hit := 0; var all := 0
			for k in range(0, c.size(), 3 * 7):
				all += 1
				var d1 := b[k] - a[k]; var d2 := c[k] - b[k]
				var g1 := b[k + 1] - a[k + 1]; var g2 := c[k + 1] - b[k + 1]
				if (absi(d1) > JUMP and absi(d2) > JUMP and d1 * d2 < 0) or (absi(g1) > JUMP and absi(g2) > JUMP and g1 * g2 < 0): hit += 1
			var p := 100.0 * hit / all
			sum += p; n += 1
			if p > worst:
				worst = p
				keep = [a, b, c]
		a = b; b = c
	if OS.has_environment("OUT"):
		for k in keep.size():
			Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGB8, keep[k]).save_png(OS.get_environment("OUT").replace(".png", "_%s_%d.png" % [what, k]))
	var limit := 1.5 if run or turn > 0 else 0.3
	var ok := sum / n < limit
	fails += int(not ok)
	print("%s %-9s flickering pixels: mean %.2f %%, worst frame %.2f %%" % ["ok   " if ok else "FAIL ", what, sum / n, worst])
