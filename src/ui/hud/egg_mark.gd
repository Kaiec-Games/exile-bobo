extends "res://src/ui/hud/hud_part.gd"
## Shows where the own egg is, also through walls and at the edge of the screen, and what the egg button does now.
## Only the owner sees it: hiding an egg has to be worth it.

const EDGE := 64.0

var me: Actor
var fingers := false
var lift := 0.0              # touch: room for the buttons below
var _mark := Vector2.INF
var _far := 0
var _alarm := false
var _hint := ""
var _share := 0.0
var _clock := 0.0

func _init() -> void:
	super()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func update(sim: MatchSim, own: Actor, dt: float) -> void:
	me = own
	_clock += dt
	var g := own.egg
	_mark = Vector2.INF
	_alarm = false
	if own.in_match() and g.intact() and g.carrier != own.id:
		var cam := get_viewport().get_camera_3d()
		if cam:
			_mark = _on_screen(cam, g.global_position + Vector3(0, 0.95, 0))
			_far = roundi(g.global_position.distance_to(own.global_position if own.alive else cam.global_position))
		# in someone else's wings, being kicked, or the next rise will take it
		_alarm = g.carrier >= 0 or (g.last_touch != own.id and g.velocity.length() > 1.0) or not sim.dry and g.global_position.y < sim.tide + (Rules.RISE_BY if not sim.rising else 1.5)
	_share = 1.0 - own.laying / Rules.LAY_TIME if own.laying > 0 else 0.0
	_hint = _what(sim, own)
	refresh([_mark.round() if _mark != Vector2.INF else _mark, _far, _alarm and fmod(_clock, 0.6) < 0.3, _alarm, _hint, int(_share * 60), fingers, Bindings.version])

func _what(sim: MatchSim, a: Actor) -> String:
	if not a.alive:
		return tr("Your egg is hatching") if a.hatching > 0 else ""
	if a.laying > 0:
		return tr("Laying")
	if a.held:
		return tr("Put the egg down")
	var b := a.bomb_near()
	if b:
		return tr("Take your bomb") if b.by == a.id else tr("Take the bomb of %s") % sim.actors[b.by].title
	var near := sim.egg_near(a.global_position, Rules.EGG_REACH)
	if near:
		return tr("Pick up your egg") if near.id == a.id else tr("Take the egg of %s") % sim.actors[near.id].title
	if a.can_lay():
		return tr("Lay your egg")
	return ""

func _on_screen(cam: Camera3D, p: Vector3) -> Vector2:
	var box := Rect2(Vector2.ZERO, size).grow(-EDGE)
	box.size.y -= 150.0 # the bars at the bottom
	var at := cam.unproject_position(p)
	if cam.is_position_behind(p):
		# mirrored behind the camera: send it to the lower edge on the right side
		at = size - at
		at.y = size.y
	return at.clamp(box.position, box.end)

func _draw() -> void:
	if me == null:
		return
	var p := UiPaint.new()
	var texts := []
	if _mark != Vector2.INF:
		var blink := _alarm and fmod(_clock, 0.6) < 0.3
		p.disc(_mark, 25, Color(Look.INK, 0.8), Color(Look.INK, 0.8), 28)
		p.arc(_mark, 24, 4.0, 0, TAU, Look.CORAL if _alarm else UiTheme.PAPER)
		UiIcons.egg(p, _mark, 13, Outfit.colour(me.id) if not blink else Look.CORAL)
		texts.append([_mark + Vector2(0, 38), "%d m" % _far, Look.CORAL.lightened(0.3) if _alarm else UiTheme.PAPER, false])
	if _hint != "":
		var key := not fingers and me.alive and me.laying <= 0
		var at := Vector2(size.x * 0.5, size.y - (196 if fingers else 150))
		var cap := maxf(28.0, UiTheme.width(Bindings.label("egg"), 21) + 14.0) if key else 0.0
		var w := UiTheme.width(_hint, 21) + (46 + cap if key else 40.0)
		var r := Rect2(at - Vector2(w * 0.5, 20), Vector2(w, 40))
		p.panel(r, Color(UiTheme.PANEL_TOP, 0.9), Color(UiTheme.PANEL_LOW, 0.92), 13, 9, 3)
		if _share > 0:
			p.bar(Rect2(r.position + Vector2(12, 32), Vector2(w - 24, 6)), _share, UiTheme.PICK_TOP, UiTheme.PICK_LOW, 2)
		if key:
			p.panel(Rect2(r.position + Vector2(9, 6), Vector2(cap, 26)), UiTheme.PAPER, Color("cfd8ee"), 6, 3, 3, 2, 0.0)
			texts.append([r.position + Vector2(9 + cap * 0.5, 18), Bindings.label("egg"), UiTheme.DEEP, false])
		texts.append([r.get_center() + Vector2(cap * 0.5 + 3.0 if key else 0.0, -3 if _share > 0 else -1), _hint, UiTheme.PAPER, false])
	p.flush(self)
	if texts:
		UiTheme.write_group(self, texts, 21, 6)
