extends Control
## Damage numbers floating at world positions. A fixed pool; quick hits on one target add up in one number.

const POOL := 12
const LIFE := 0.9

class Number extends Control:
	var target := -1
	var sum := 0.0
	var head := false
	var age := 99.0
	var at := Vector3.ZERO
	var side := 0.0

	func _draw() -> void:
		UiTheme.write(self, Vector2.ZERO, str(roundi(sum)), 36 if head else 28, Color("ffc52e") if head else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 9, UiTheme.title())

var _pool: Array[Number] = []
var _side := 1.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in POOL:
		var n := Number.new()
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		n.visible = false
		add_child(n)
		_pool.append(n)

func reset() -> void:
	for n in _pool:
		n.visible = false
		n.age = 99.0

func add(target: int, damage: float, head: bool, at: Vector3) -> void:
	var use: Number = null
	for n in _pool:
		if n.target == target and n.age < 0.45:
			use = n
	if use == null:
		use = _pool[0]
		for n in _pool:
			if n.age > use.age:
				use = n
		use.target = target
		use.sum = 0.0
		use.head = false
		_side = -_side
		use.side = _side * (18.0 + 14.0 * randf())
	use.sum += damage
	use.head = use.head or head
	use.at = at
	use.age = 0.0
	use.queue_redraw()

func update(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	for n in _pool:
		if n.age >= LIFE:
			n.visible = false
			continue
		n.age += dt
		if cam == null or cam.is_position_behind(n.at):
			n.visible = false
			continue
		n.visible = true
		var k := clampf(n.age / LIFE, 0, 1)
		n.position = cam.unproject_position(n.at) + Vector2(n.side, -26.0 - 46.0 * (1.0 - (1.0 - k) * (1.0 - k)))
		n.scale = Vector2.ONE * (1.0 + 0.35 * maxf(0.0, 1.0 - n.age * 9.0))
		n.modulate.a = 1.0 - smoothstep(0.65, 1.0, k)
