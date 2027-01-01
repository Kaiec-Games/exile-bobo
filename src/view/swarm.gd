class_name Swarm
extends RefCounted
## Many instances of one mesh that change during play. Always use this and not one MultiMesh: when its data change,
## some phones (PowerVR, Pixel 11) go on reading the old memory, which others may be using by then, and draw huge
## shapes across the sky. So there are two that take turns: a buffer with another name makes the driver look again.

var mm: MultiMesh            # the one on screen
var node := MultiMeshInstance3D.new()
var _other: MultiMesh
var _data := PackedFloat32Array()
var _stride := 12
var _colors := false
var _shown := 0
var _stale := true

func _init(mesh: Mesh, count: int, shown: int, colors: bool, custom: bool) -> void:
	mm = _make(mesh, count, colors, custom)
	_other = _make(mesh, count, colors, custom)
	node.multimesh = mm
	_colors = colors
	_stride = 12 + (4 if colors else 0) + (4 if custom else 0)
	_data.resize(count * _stride)
	_shown = shown
	RenderingServer.frame_pre_draw.connect(flush)

static func _make(mesh: Mesh, count: int, colors: bool, custom: bool) -> MultiMesh:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = colors
	m.use_custom_data = custom
	m.mesh = mesh
	m.instance_count = count
	return m

func place(i: int, t: Transform3D) -> void:
	var o := i * _stride
	var b := t.basis
	_data[o] = b.x.x
	_data[o + 1] = b.y.x
	_data[o + 2] = b.z.x
	_data[o + 3] = t.origin.x
	_data[o + 4] = b.x.y
	_data[o + 5] = b.y.y
	_data[o + 6] = b.z.y
	_data[o + 7] = t.origin.y
	_data[o + 8] = b.x.z
	_data[o + 9] = b.y.z
	_data[o + 10] = b.z.z
	_data[o + 11] = t.origin.z
	_stale = true

func paint(i: int, c: Color) -> void:
	_four(i * _stride + 12, c)

func custom(i: int, c: Color) -> void:
	_four(i * _stride + (16 if _colors else 12), c)

func _four(o: int, c: Color) -> void:
	_data[o] = c.r
	_data[o + 1] = c.g
	_data[o + 2] = c.b
	_data[o + 3] = c.a
	_stale = true

func copy(from: int, to: int) -> void:
	for k in _stride:
		_data[to * _stride + k] = _data[from * _stride + k]
	_stale = true

## Only the first n are drawn.
func show(n: int) -> void:
	if n != _shown:
		_shown = n
		_stale = true

## Happens by itself before each frame; needed only to ask for the bounds earlier.
func flush() -> void:
	if _stale and mm.instance_count > 0:
		_stale = false
		_other.visible_instance_count = _shown # first, as it marks parts of the buffer for overwriting
		_other.buffer = _data
		var old := mm
		mm = _other
		_other = old
		if is_instance_valid(node):
			node.multimesh = mm
