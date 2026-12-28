extends Control
## Own damage: a soft red edge that eases in and out (never a flash), a blue one in water, and arcs towards the attackers.
## Both edges are drawn once; only their opacity changes.

const Part := preload("res://src/ui/hud/hud_part.gd")

var _red := Part.new()
var _blue := Part.new()
var _arcs := Part.new()
var _want := 0.0
var _red_now := 0.0
var _blue_now := 0.0
var _from := {}          # attacker id -> strength
var _angles := []        # [screen angle, strength]

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for part in [_blue, _red, _arcs]:
		part.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(part)
	_red.draw.connect(_draw_edge.bind(_red, Color(0.86, 0.08, 0.1)))
	_blue.draw.connect(_draw_edge.bind(_blue, Color(0.04, 0.36, 0.72)))
	_arcs.draw.connect(_draw_arcs)
	_red.visible = false
	_blue.visible = false
	resized.connect(func(): _red.queue_redraw(); _blue.queue_redraw())

func reset() -> void:
	_want = 0.0
	_red_now = 0.0
	_blue_now = 0.0
	_from.clear()
	_red.visible = false
	_blue.visible = false
	_arcs.refresh([])

func hurt(amount: float, attacker: int) -> void:
	_want = minf(_want + amount / 70.0, 1.0)
	if attacker >= 0:
		_from[attacker] = 1.0

func update(sim: MatchSim, me: Actor, dt: float) -> void:
	_want = move_toward(_want, 0.0, dt * 0.55)
	_red_now = lerpf(_red_now, _want, 1.0 - exp(-(7.0 if _want > _red_now else 3.0) * dt))
	_blue_now = move_toward(_blue_now, 1.0 if me.alive and me.in_water else 0.0, dt * 2.0)
	_fade(_red, _red_now * 0.95)
	_fade(_blue, _blue_now * 0.8)
	_angles.clear()
	var key := []
	for id in _from.keys():
		_from[id] -= dt * 0.65
		if _from[id] <= 0 or not me.alive:
			_from.erase(id)
			continue
		var d: Vector3 = sim.actors[id].global_position - me.global_position
		# 0 = ahead = top of the screen, positive to the right
		var a := atan2(d.x * cos(me.yaw) - d.z * sin(me.yaw), -d.x * sin(me.yaw) - d.z * cos(me.yaw))
		var strength := minf(_from[id] * 1.8, 1.0)
		_angles.append([a, strength])
		key.append(Vector2i(int(a * 60), int(strength * 20)))
	_arcs.refresh(key)

func _fade(part: Control, a: float) -> void:
	part.visible = a > 0.01
	part.modulate.a = a

## A frame from the screen edge inwards; the middle stays untouched, which also saves fill rate.
func _draw_edge(part: Control, col: Color) -> void:
	var s := part.size
	var p := UiPaint.new()
	var inner := UiPaint.outline(Rect2(Vector2.ZERO, s).grow(-s.y * 0.2), s.y * 0.3)
	var outer := PackedVector2Array()
	var mid := PackedVector2Array()
	var c := s * 0.5
	for v in inner:
		# straight out from the middle to just past the screen edge, so the corners are covered
		var d := v - c
		var edge := c + d * (1.0 / maxf(absf(d.x) / c.x, absf(d.y) / c.y)) * 1.02
		outer.append(edge)
		mid.append(v.lerp(edge, 0.62))
	p.band(outer, mid, Color(col, 0.9), Color(col, 0.38))
	p.band(mid, inner, Color(col, 0.38), Color(col, 0.0))
	p.flush(part)

func _draw_arcs() -> void:
	var p := UiPaint.new()
	var c := _arcs.size * 0.5
	for e in _angles:
		var mid: float = e[0] - PI / 2
		var alpha: float = e[1]
		var pts := PackedVector2Array()
		var inner := PackedVector2Array()
		for i in 13:
			var t := i / 12.0
			var a := mid + (t - 0.5) * 0.85
			var thick := 4.0 + 18.0 * sin(t * PI)
			pts.append(c + Vector2.from_angle(a) * (128 + thick))
			inner.append(c + Vector2.from_angle(a) * 128)
		inner.reverse()
		pts.append_array(inner)
		p.line(pts, 4.0, Color(Look.INK, 0.55 * alpha), true)
		p.poly(pts, Color(Look.CORAL, 0.92 * alpha))
	p.flush(_arcs)
