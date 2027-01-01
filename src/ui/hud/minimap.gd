extends "res://src/ui/hud/hud_part.gd"
## Round map, north up: the island as the current tide leaves it, its places and the own arrow.

const Part := preload("res://src/ui/hud/hud_part.gd")
const SIZE := 196.0
const VIEW := 96.0   # metres from the centre to the rim

var _map := ColorRect.new()
var _top := Part.new()
var _built := Part.new()      # walls and roofs of a map that is laid out, drawn once
var _plan: Plan
var _mat := ShaderMaterial.new()
var _places: Array = []
var _egg_col := Color.WHITE
var _at := Vector2.ZERO
var _yaw := 0.0
var _egg := Vector2.INF       # only the own one

func _init() -> void:
	super()
	place(Vector2(1, 0), Vector2(-SIZE - 26, 22), Vector2(SIZE, SIZE))
	_mat.shader = preload("res://src/ui/hud/minimap.gdshader")
	for k in [["deep", Look.WATER_DEEP], ["shallow", Look.WATER], ["sand", Look.SAND], ["grass", Look.GRASS], ["high", Look.GRASS_DARK], ["rock", Look.ROCK], ["foam", Look.FOAM]]:
		_mat.set_shader_parameter(k[0], k[1])
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map.material = _mat
	# the shader covers the whole island; show the part inside VIEW
	_map.size = Vector2.ONE * SIZE
	add_child(_map)
	_built.size = Vector2.ONE * SIZE
	_built.draw.connect(_draw_built)
	add_child(_built)
	_top.size = Vector2.ONE * SIZE
	_top.draw.connect(_draw_top)
	add_child(_top)

func build(island: Island) -> void:
	var n := Island.N + 1
	var data := PackedByteArray()
	data.resize(n * n)
	for i in n * n:
		data[i] = clampi(roundi((island.heights[i] + 8.0) / 56.0 * 255.0), 0, 255)
	_mat.set_shader_parameter("heights", ImageTexture.create_from_image(Image.create_from_data(n, n, false, Image.FORMAT_L8, data)))
	_plan = island.plan
	_built.queue_redraw()
	_places = [] if _plan else island.places.duplicate()
	_top.queue_redraw()

func update(sim: MatchSim, pos: Vector3, yaw: float, egg: Egg = null) -> void:
	_mat.set_shader_parameter("tide", sim.tide)
	var next: float = sim.tide if sim.dry else sim.tide + Rules.RISE_BY * (clampf(sim.phase_left / maxf(sim.phase_length, 0.1), 0, 1) if sim.rising else 1.0)
	_mat.set_shader_parameter("next_tide", next)
	_at = _on_map(pos)
	_yaw = yaw
	_egg = _on_map(egg.global_position) if egg and egg.intact() else Vector2.INF
	_egg_col = Outfit.sign_colour(egg.id) if egg else Color.WHITE
	_top.refresh([Vector2i(_at * 2.0), int(yaw * 40), _egg.round() if _egg != Vector2.INF else _egg])

## The map texture spans -HALF..HALF; the rect is scaled so that VIEW metres reach the rim.
func _on_map(p: Vector3) -> Vector2:
	var v := Vector2(p.x, p.z) / Island.HALF * (SIZE * 0.5)
	return Vector2.ONE * SIZE * 0.5 + v.limit_length(SIZE * 0.5 - 8.0)

func _draw() -> void:
	var p := UiPaint.new()
	var c := Vector2.ONE * SIZE * 0.5
	var rim := UiPaint.circle_points(c, SIZE * 0.5 + 7, 48)
	p.shadow(rim, Vector2(0, 6), 14, 0.35)
	p.disc(c, SIZE * 0.5 + 7, Look.INK, Look.INK, 48)
	p.disc(c, SIZE * 0.5 + 4, Look.BRASS.lightened(0.2), Look.BRASS.darkened(0.3), 48)
	p.disc(c, SIZE * 0.5, Look.WATER_DEEP, Look.WATER_DEEP, 48)
	p.flush(self)

func _draw_built() -> void:
	if _plan == null:
		return
	var p := UiPaint.new()
	var k := SIZE * 0.5 / Island.HALF
	var mid := Vector2.ONE * SIZE * 0.5
	for c in _plan.roofs:
		var a := mid + Vector2(c) * Plan.C * k
		if a.distance_to(mid) < SIZE * 0.5 - 9.0:
			p.poly(PackedVector2Array([a, a + Vector2(Plan.C * k, 0), a + Vector2.ONE * Plan.C * k, a + Vector2(0, Plan.C * k)]), Look.WOOD_LIGHT, Look.WOOD_LIGHT, false)
	for l: Array in _plan.lines:
		p.line(PackedVector2Array([mid + l[0] * k, mid + l[1] * k]), 1.6, Look.INK)
	p.flush(_built)

func _draw_top() -> void:
	var p := UiPaint.new()
	for place_ in _places:
		var q := _on_map(place_.pos)
		p.disc(q, 9, Color(Look.INK, 0.75), Color(Look.INK, 0.75), 16)
		match place_.kind:
			"lighthouse":
				p.poly(PackedVector2Array([q + Vector2(-2.5, -5), q + Vector2(2.5, -5), q + Vector2(4, 6), q + Vector2(-4, 6)]), Look.CLOTH)
				p.disc(q + Vector2(0, -5), 3, Look.LAMP)
			"village":
				p.poly(PackedVector2Array([q + Vector2(0, -6), q + Vector2(7, 0), q + Vector2(-7, 0)]), Look.CORAL)
				p.poly(PackedVector2Array([q + Vector2(-4, 0), q + Vector2(4, 0), q + Vector2(4, 5), q + Vector2(-4, 5)]), Look.CLOTH)
			_:
				p.poly(PackedVector2Array([q + Vector2(-6, 0), q + Vector2(6, -1), q + Vector2(3, 5), q + Vector2(-4, 5)]), Look.WOOD_LIGHT)
				p.line(PackedVector2Array([q + Vector2(0, -6), q + Vector2(0, 0)]), 2.0, Look.CLOTH)
	if _egg != Vector2.INF:
		p.disc(_egg, 11, Look.INK, Look.INK, 16)
		UiIcons.egg(p, _egg, 9, _egg_col)
	var f := Vector2(-sin(_yaw), -cos(_yaw))
	var s := Vector2(-f.y, f.x)
	var tri := PackedVector2Array([_at + f * 12, _at - f * 8 + s * 8, _at - f * 3, _at - f * 8 - s * 8])
	p.line(tri, 5.0, Look.INK, true)
	p.poly(tri, Color.WHITE, Color.WHITE)
	p.flush(_top)
