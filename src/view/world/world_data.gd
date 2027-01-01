class_name WorldData
extends RefCounted
## Small textures the scenery shaders read, all computed from the island: noise, heights and a ground mask.

const RES := Island.N * 2 + 1   # one texel per metre
const NOISE := 256

var seed_value: int
var noise: ImageTexture      # r soft patches, g edge wobble, b puffy, a speckle
var heights: ImageTexture    # ground height in metres
var mask: ImageTexture       # r trodden dirt, g darkening under props
var _mask_image: Image
var _blobs := {}             # prop id -> [centre: Vector2, half: Vector2, yaw, strength]

func _init(island: Island) -> void:
	seed_value = island.seed_value
	_make_noise(seed_value)
	_make_heights(island)
	_make_mask(island)

static func _layer(s: int, type: int, freq: float, octaves: int) -> PackedByteArray:
	var n := FastNoiseLite.new()
	n.seed = s
	n.noise_type = type
	n.frequency = freq
	n.fractal_octaves = octaves
	if octaves == 1:
		n.fractal_type = FastNoiseLite.FRACTAL_NONE
	n.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
	n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	var img := n.get_seamless_image(NOISE, NOISE)
	img.convert(Image.FORMAT_L8)
	return img.get_data()

func _make_noise(s: int) -> void:
	s &= 0x7fffffff
	var soft := _layer(s, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 3.0 / NOISE, 3)
	var wob := _layer(s + 1, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 9.0 / NOISE, 2)
	var cells := _layer(s + 2, FastNoiseLite.TYPE_CELLULAR, 6.0 / NOISE, 1)
	var speck := _layer(s + 3, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 28.0 / NOISE, 1)
	var out := PackedByteArray()
	out.resize(NOISE * NOISE * 4)
	for i in NOISE * NOISE:
		out[i * 4] = soft[i]
		out[i * 4 + 1] = wob[i]
		out[i * 4 + 2] = clampi(int((255 - cells[i]) * 0.6 + soft[i] * 0.4), 0, 255)
		out[i * 4 + 3] = speck[i]
	var img := Image.create_from_data(NOISE, NOISE, false, Image.FORMAT_RGBA8, out)
	img.generate_mipmaps()
	noise = ImageTexture.create_from_image(img)

func _make_heights(island: Island) -> void:
	var img := Image.create(RES, RES, false, Image.FORMAT_RH)
	for j in RES:
		for i in RES:
			img.set_pixel(i, j, Color(island.height(i - Island.HALF, j - Island.HALF), 0, 0))
	heights = ImageTexture.create_from_image(img)

func _make_mask(island: Island) -> void:
	_mask_image = Image.create(RES, RES, false, Image.FORMAT_RGBA8)
	_mask_image.fill(Color(0, 0, 0, 1))
	var hub: Vector3 = island.places[0].pos
	for p in island.places:
		var c := Vector2(p.pos.x, p.pos.z)
		match p.kind:
			"village":
				_dirt_disc(c, p.radius * 0.42)
				_path(Vector2(hub.x, hub.z), c, 1.5)
			"lighthouse":
				_dirt_disc(c, 5.5)
			"wreck":
				_path(Vector2(island.places[1].pos.x, island.places[1].pos.z), c, 1.2)
	if island.plan:
		for c: Vector2i in island.plan.paved:
			if island.plan.paved[c]:
				_dirt_cell(c)
	for i in island.props.size():
		var p: Dictionary = island.props[i]
		var o: Vector3 = p.xf.origin
		var c := Vector2(o.x, o.z)
		var s: float = p.scale
		var half := Vector2.ZERO
		var strength := 1.0
		match p.kind:
			"palm": half = Vector2(1.3, 1.3)
			"pine": half = Vector2(2.2, 2.2)
			"bush": half = Vector2(1.0, 1.0)
			"rock": half = Vector2(2.3, 2.3)
			"cliff": half = Vector2(3.3, 2.7)
			"boat": half = Vector2(2.0, 3.6)
			"barrels": half = Vector2(1.6, 1.3)
			"hut":
				half = Vector2(5.3, 4.3)
				_dirt_disc(c, 4.8)
				if island.plan == null:
					_path(c, c.lerp(_nearest_place(island, c), 0.85), 0.9)
			"lighthouse": half = Vector2(4.2, 4.2)
			"shipwreck": half = Vector2(5.0, 11.5)
			"gate": half = Vector2(6.4, 0.8)
			"cargo": half = Vector2(2.6, 4.8)
			"maze_wall": half = Vector2(4.2, 1.5)
			_: continue
		_blobs[i] = [c, half * s, p.xf.basis.get_euler().y, strength]
	for i in _blobs:
		_splat(i, Rect2i(0, 0, RES, RES))
	mask = ImageTexture.create_from_image(_mask_image)

func _nearest_place(island: Island, c: Vector2) -> Vector2:
	var best := c
	var d := 1e9
	for p in island.places:
		var q := Vector2(p.pos.x, p.pos.z)
		if c.distance_to(q) < d:
			d = c.distance_to(q)
			best = q
	return best

func _rect(centre: Vector2, reach: float) -> Rect2i:
	var a := Vector2i((centre + Vector2.ONE * (Island.HALF - reach)).floor())
	var b := Vector2i((centre + Vector2.ONE * (Island.HALF + reach)).ceil())
	return Rect2i(a, b - a + Vector2i.ONE).intersection(Rect2i(0, 0, RES, RES))

func _set_dirt(i: int, j: int, v: float) -> void:
	var c := _mask_image.get_pixel(i, j)
	if v > c.r:
		c.r = v
		_mask_image.set_pixel(i, j, c)

## One cell of the building grid, with a soft edge.
func _dirt_cell(c: Vector2i) -> void:
	var m := Plan.middle(c)
	var box := _rect(m, 2.6)
	for j in range(box.position.y, box.end.y):
		for i in range(box.position.x, box.end.x):
			var d := Vector2(i - Island.HALF, j - Island.HALF) - m
			_set_dirt(i, j, 1.0 - smoothstep(1.7, 2.9, maxf(absf(d.x), absf(d.y))))

func _dirt_disc(c: Vector2, r: float) -> void:
	var box := _rect(c, r * 1.4)
	for j in range(box.position.y, box.end.y):
		for i in range(box.position.x, box.end.x):
			var d := Vector2(i - Island.HALF, j - Island.HALF).distance_to(c)
			_set_dirt(i, j, 1.0 - smoothstep(r * 0.65, r * 1.35, d))

func _path(a: Vector2, b: Vector2, width: float) -> void:
	var side := (b - a).orthogonal().normalized()
	var steps := maxi(int(a.distance_to(b)), 1)
	for k in steps + 1:
		var t := float(k) / steps
		# a lazy curve, trodden paths are never straight
		var c := a.lerp(b, t) + side * sin(t * PI * 2.0) * minf(a.distance_to(b) * 0.06, 4.0)
		var box := _rect(c, width * 2.0)
		for j in range(box.position.y, box.end.y):
			for i in range(box.position.x, box.end.x):
				var d := Vector2(i - Island.HALF, j - Island.HALF).distance_to(c)
				_set_dirt(i, j, 1.0 - smoothstep(width * 0.4, width * 1.6, d))

func _splat(id: int, clip: Rect2i) -> void:
	var b: Array = _blobs[id]
	var c: Vector2 = b[0]
	var half: Vector2 = b[1]
	var box := _rect(c, maxf(half.x, half.y)).intersection(clip)
	var cs := cos(b[2])
	var sn := sin(b[2])
	for j in range(box.position.y, box.end.y):
		for i in range(box.position.x, box.end.x):
			var d := Vector2(i - Island.HALF, j - Island.HALF) - c
			var local := Vector2(d.x * cs - d.y * sn, d.x * sn + d.y * cs) / half
			var v: float = (1.0 - smoothstep(0.35, 1.0, local.length())) * b[3]
			var p := _mask_image.get_pixel(i, j)
			if v > p.g:
				p.g = v
				_mask_image.set_pixel(i, j, p)

func remove_blob(id: int) -> void:
	if not _blobs.has(id):
		return
	var b: Array = _blobs[id]
	var box := _rect(b[0], maxf(b[1].x, b[1].y))
	_blobs.erase(id)
	for j in range(box.position.y, box.end.y):
		for i in range(box.position.x, box.end.x):
			var p := _mask_image.get_pixel(i, j)
			p.g = 0.0
			_mask_image.set_pixel(i, j, p)
	for other in _blobs:
		_splat(other, box)
	mask.update(_mask_image)

func dirt_at(x: float, z: float) -> float:
	return _mask_image.get_pixel(clampi(roundi(x + Island.HALF), 0, RES - 1), clampi(roundi(z + Island.HALF), 0, RES - 1)).r

func apply_to(m: ShaderMaterial) -> void:
	m.set_shader_parameter("noise_tex", noise)
	m.set_shader_parameter("height_tex", heights)
	m.set_shader_parameter("mask_tex", mask)
