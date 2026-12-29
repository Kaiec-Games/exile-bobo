extends "res://src/ui/hud/hud_part.gd"
## Health, armor and timber, bottom left. Lost health stays visible for a moment and then drains.

var hp := 100.0
var most := 100.0            # a chick has a shorter bar
var armor := 0.0
var timber := 0
var _hp_trail := 100.0
var _armor_trail := 0.0
var _wait := 0.0
var _bump := 0.0

func _init() -> void:
	super()
	place(Vector2(0, 1), Vector2(24, -186), Vector2(380, 166))

func reset(h: float, a: float, t: int) -> void:
	hp = h
	_hp_trail = h
	armor = a
	_armor_trail = a
	timber = t

func update(h: float, a: float, t: int, dt: float) -> void:
	if h < hp - 0.01 or a < armor - 0.01:
		# only the first loss starts the pause, steady fire must not freeze the trail
		if _hp_trail - hp < 0.5 and _armor_trail - armor < 0.5:
			_wait = 0.45
	if t > timber:
		_bump = 1.0
	hp = h
	armor = a
	timber = t
	_wait -= dt
	_hp_trail = maxf(_hp_trail, hp)
	_armor_trail = maxf(_armor_trail, armor)
	if _wait <= 0:
		_hp_trail = move_toward(_hp_trail, hp, dt * 55.0)
		_armor_trail = move_toward(_armor_trail, armor, dt * 55.0)
	_bump = move_toward(_bump, 0.0, dt * 4.0)
	refresh([most, ceili(hp), ceili(armor), timber, int(_hp_trail * 3), int(_armor_trail * 3), int(_bump * 8)])

func _draw() -> void:
	var p := UiPaint.new()
	p.panel(Rect2(10, 56, 346, 100), Color(UiTheme.PANEL_TOP, 0.92), Color(UiTheme.PANEL_LOW, 0.94), 18, 12)
	# armor on top, health below, the thicker one
	var armor_box := Rect2(58, 68, 224, 18)
	var hp_box := Rect2(55, 96, 224, 34)
	p.poly(UiPaint.outline(armor_box.grow(3), 6, 6), UiTheme.DEEP)
	p.bar(armor_box, _armor_trail / 100.0, Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.8), 6)
	p.bar(armor_box, armor / 100.0, Look.LOOT.armor.lightened(0.25), Look.LOOT.armor.darkened(0.15), 6)
	p.poly(UiPaint.outline(hp_box.grow(3), 7, 7), UiTheme.DEEP)
	var low := hp <= most * 0.3
	p.bar(hp_box, _hp_trail / most, Color(1.0, 0.93, 0.7), Color(1.0, 0.8, 0.45), 7)
	p.bar(hp_box, hp / most, Look.CORAL.lightened(0.1) if low else Color("9cf277"), Look.CORAL.darkened(0.2) if low else Color("3fb84a"), 7)
	for i in range(1, 4):
		p.line(PackedVector2Array([Vector2(hp_box.position.x + i * 56 + 3, 97), Vector2(hp_box.position.x + i * 56 - 3, 129)]), 2.0, Color(UiTheme.DEEP, 0.45))
	UiIcons.shield(p, Vector2(34, 76), 13, Look.LOOT.armor)
	UiIcons.heart(p, Vector2(32, 113), 17, Look.CORAL)
	# timber pill
	var lift := _bump * 4.0
	p.panel(Rect2(14, 6 - lift, 134, 40), Color("8a5434"), Color("5e3629"), 13, 9, 4)
	UiIcons.logs(p, Vector2(44, 23 - lift), 14)
	p.flush(self)
	UiTheme.write_group(self, [[Vector2(312, 77), str(ceili(armor)), Look.LOOT.armor.lightened(0.35), true], [Vector2(100, 24 - lift), str(timber), UiTheme.PAPER, true]], 24, 6, UiTheme.title())
	UiTheme.write(self, Vector2(312, 114), str(ceili(hp)), 34, UiTheme.PAPER, HORIZONTAL_ALIGNMENT_CENTER, 7, UiTheme.title())
