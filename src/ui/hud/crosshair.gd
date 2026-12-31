extends "res://src/ui/hud/hud_part.gd"
## Crosshair of the held weapon; it opens with movement and firing and marks hits.

var _weapon := 1
var _open := 0.0
var _kick := 0.0
var _mark := 0.0
var _head := false
var _out := 0.0
var _reload := 0.0

func _init() -> void:
	super()
	place(Vector2(0.5, 0.5), Vector2(-90, -90), Vector2(180, 180))

func fired(weapon: int) -> void:
	_kick = minf(_kick + [6.0, 4.0, 10.0, 14.0, 8.0][weapon], 16.0)

func hit(head: bool) -> void:
	# a running mark is not restarted brighter: steady fire keeps it steady
	_head = head or (_head and _mark > 0.5)
	_mark = 1.0

func knocked_out() -> void:
	_out = 1.0

func update(a: Actor, dt: float) -> void:
	_weapon = a.weapon
	var speed := Vector2(a.velocity.x, a.velocity.z).length()
	var target := speed * 1.1 + (0.0 if a.grounded else 5.0) - (4.0 if a.aiming else 0.0)
	_open = lerpf(_open, target, 1.0 - exp(-12.0 * dt))
	_kick = lerpf(_kick, 0.0, 1.0 - exp(-9.0 * dt))
	_mark = move_toward(_mark, 0.0, dt * 4.0)
	_out = move_toward(_out, 0.0, dt * 1.3)
	_reload = 0.0
	if a.reloading > 0:
		_reload = 1.0 - clampf(a.reloading / maxf(Rules.WEAPONS[a.weapon].reload, 0.01), 0, 1)
	refresh([_weapon, int((_open + _kick) * 2), int(_mark * 12), _head, int(_out * 16), int(_reload * 40)])

func _draw() -> void:
	var p := UiPaint.new()
	var c := Vector2.ONE * 90
	var o := _open + _kick
	var ink := Color(Look.INK, 0.8)
	var white := Color(1, 1, 1, 0.95)
	var lines := []
	match _weapon:
		Rules.Weapon.HOOK:
			for side in [-1.0, 1.0]:
				lines.append([c + Vector2(side * 9, -11), c + Vector2(side * 14, 0), c + Vector2(side * 9, 11)])
		Rules.Weapon.RATTLER:
			for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				lines.append([c + d * (7 + o), c + d * (16 + o)])
		Rules.Weapon.HORN:
			for i in 4:
				var arc := PackedVector2Array()
				for j in 7:
					arc.append(c + Vector2.from_angle(i * PI / 2 - 0.5 + j / 6.0) * (25 + o))
				lines.append(arc)
		Rules.Weapon.BOMB: # it falls: marks below the middle
			for side in [-1.0, 1.0]:
				lines.append([c + Vector2(side * 16, -8), c + Vector2(side * 20, 0), c + Vector2(side * 16, 8)])
			for i in 2:
				lines.append([c + Vector2(-6 + i * 2, 14 + i * 9), c + Vector2(6 - i * 2, 14 + i * 9)])
		_:
			for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				lines.append([c + d * (5 + o), c + d * (26 + o)])
	for l in lines:
		p.line(PackedVector2Array(l), 5.5, ink)
	for l in lines:
		p.line(PackedVector2Array(l), 2.6, white)
	p.disc(c, 3.6, ink, ink, 12)
	p.disc(c, 2.0, white, white, 12)
	if _mark > 0:
		var col := Color(Color("ffc52e") if _head else Color.WHITE, minf(_mark * 2.0, 1.0))
		var far := 24.0 if _head else 20.0
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var seg := PackedVector2Array([c + d.normalized() * 10, c + d.normalized() * far])
			p.line(seg, 7.0, Color(ink, ink.a * col.a))
			p.line(seg, 4.0 if _head else 3.0, col)
	if _out > 0:
		# knocked out: a coral ring with a cross below, unlike any hit mark
		var a := minf(_out * 2.5, 1.0)
		var grow := 30.0 + (1.0 - _out) * 10.0
		p.arc(c, grow, 7.0, 0, TAU, Color(Look.INK, 0.7 * a))
		p.arc(c, grow, 3.5, 0, TAU, Color(Look.CORAL, a))
		var at := c + Vector2(0, grow + 18)
		p.disc(at, 13, Color(Look.INK, 0.85 * a))
		UiIcons.cross(p, at, 8, Color(Look.CORAL.lightened(0.1), a))
	if _reload > 0:
		p.arc(c, 40, 7.0, 0, TAU, Color(Look.INK, 0.5))
		p.arc(c, 40, 4.0, -PI / 2, -PI / 2 + TAU * _reload, UiTheme.PICK_TOP)
	p.flush(self)
