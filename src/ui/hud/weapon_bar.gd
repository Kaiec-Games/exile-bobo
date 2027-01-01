extends "res://src/ui/hud/hud_part.gd"
## The weapon slots with ammunition and reload progress, and the three building keys.

const SLOT := Vector2(92, 82)
const BUILD := [[Rules.Kind.WALL, "wall", "Sail"], [Rules.Kind.RAMP, "ramp", "Gangway"], [Rules.Kind.DECK, "deck", "Raft"]]

var me: Actor
var building := 0           # Rules.Kind being placed
var _poor := 0.0
var fingers := false:        # weapon slots only, without key names
	set(on):
		fingers = on
		queue_redraw()

func _init() -> void:
	super()
	place(Vector2(1, 1), Vector2(-880, -130), Vector2(856, 110))

func slot_at(at: Vector2) -> int:
	var p := (get_global_transform().affine_inverse() * at) - Vector2(-2, 6)
	if not is_visible_in_tree() or p.y < 0 or p.y > SLOT.y + 24:
		return -1
	var i := floori(p.x / (SLOT.x + 12))
	return i if i >= 0 and i < Rules.WEAPONS.size() else -1

func short_of_timber() -> void:
	_poor = 1.0

func update(a: Actor, held: int, dt: float) -> void:
	me = a
	building = held
	_poor = move_toward(_poor, 0.0, dt * 1.2)
	var share := _reload_share()
	refresh([a.busy(), a.spare, a.weapon, a.tiers.duplicate(), a.ammo.duplicate(), int(share * 40), held, a.timber >= Rules.BUILD_COST, int(_poor * 6), Bindings.version])

func _reload_share() -> float:
	if me == null or me.reloading <= 0:
		return 0.0
	return 1.0 - clampf(me.reloading / maxf(me.reload_time(), 0.01), 0, 1)

func _draw() -> void:
	if me == null:
		return
	modulate.a = 0.4 if me.busy() else 1.0
	var p := UiPaint.new()
	var texts := []
	for i in Rules.WEAPONS.size():
		var has: bool = me.tiers[i] > 0
		var on: bool = me.weapon == i
		var r := Rect2(Vector2(4 + i * (SLOT.x + 12), 24.0 - (12.0 if on else 0.0)), SLOT)
		var tier: Color = Look.TIERS[maxi(me.tiers[i], 1) - 1] if i > 0 else Look.TIERS[0]
		if on:
			p.poly(UiPaint.outline(r.grow(7), 20, 9), UiTheme.PAPER)
		if has:
			p.panel(r, tier.darkened(0.15), tier.darkened(0.62), 15, 9, 5, 3, 0.3)
		else:
			p.panel(r, Color(UiTheme.PANEL_TOP, 0.55), Color(UiTheme.PANEL_LOW, 0.6), 15, 9, 0, 3, 0.15)
		UiIcons.weapon(p, i, r.position + Vector2(48, 36), 27.0, Color("f4f8ff") if has else Color(0.75, 0.82, 0.95, 0.25))
		if not fingers and Bindings.code(Bindings.device, Bindings.WEAPONS[i]) != 0:
			var key := Bindings.label(Bindings.WEAPONS[i])
			var wide := maxf(24.0, UiTheme.width(key, 17) + 12.0)
			p.panel(Rect2(r.position + Vector2(4, -6), Vector2(wide, 24)), UiTheme.DEEP, UiTheme.DEEP, 11, 0, 0, 0, 0.0)
			texts.append([r.position + Vector2(4 + wide * 0.5, 6), key, UiTheme.PAPER if has else UiTheme.MUTED, false])
		if has and i > 0:
			var empty: bool = me.ammo[i] == 0
			texts.append([r.position + Vector2(46, 64), str(me.ammo[i]) if i == Rules.Weapon.BOMB or me.ammo[i] > Rules.WEAPONS[i].mag else "%d/%d" % [me.ammo[i], me.spare if i == Rules.Weapon.GLASS else Rules.WEAPONS[i].mag], Look.CORAL.lightened(0.2) if empty else UiTheme.PAPER, true])
		if on and me.reloading > 0:
			p.poly(UiPaint.outline(Rect2(r.position + Vector2(4, 3), Vector2(r.size.x - 8, (r.size.y - 11) * (1.0 - _reload_share()))), 10, 2), Color(0.04, 0.07, 0.16, 0.66))
			var bar := Rect2(r.position + Vector2(6, SLOT.y - 9), Vector2(SLOT.x - 12, 7))
			p.poly(UiPaint.outline(bar.grow(2), 4, 2), UiTheme.DEEP)
			p.bar(bar, _reload_share(), UiTheme.PICK_TOP, UiTheme.PICK_LOW, 2)
	var poor := me.timber < Rules.BUILD_COST
	for i in (0 if fingers else BUILD.size()):
		var kind: int = BUILD[i][0]
		var on := building == kind
		var r := Rect2(Vector2(536 + i * 108, 24.0 - (12.0 if on else 0.0)), Vector2(96, 82))
		if on:
			p.poly(UiPaint.outline(r.grow(7), 20, 9), UiTheme.PICK_TOP)
		if _poor > 0:
			p.poly(UiPaint.outline(r.grow(6), 19, 9), Color(Look.CORAL, _poor))
		p.panel(r, Color(UiTheme.BUTTON_TOP if on else UiTheme.PANEL_TOP, 0.94), Color(UiTheme.BUTTON_LOW if on else UiTheme.PANEL_LOW, 0.94), 15, 9, 5, 3, 0.3)
		UiIcons.piece(p, kind, r.position + Vector2(48, 31), 23.0, 0.35 if poor else 1.0)
		# before the building mode is on, only the button that turns it on
		var key := Bindings.label(BUILD[i][1])
		if building == 0 and Bindings.needs_mode(Bindings.device, BUILD[i][1]):
			key = Bindings.label("build") if i == 0 else ""
		if key != "":
			var wide := maxf(24.0, UiTheme.width(key, 17) + 12.0)
			p.panel(Rect2(r.position + Vector2(4, -6), Vector2(wide, 24)), UiTheme.PAPER, Color("cfd8ee"), 6, 3, 3, 2, 0.0)
			texts.append([r.position + Vector2(4 + wide * 0.5, 4), key, UiTheme.DEEP, false])
		texts.append([r.position + Vector2(48, 62), tr(BUILD[i][2]), Look.CORAL.lightened(0.25) if poor else UiTheme.PAPER, true])
	p.flush(self)
	UiTheme.write_group(self, texts, 17, 6)
