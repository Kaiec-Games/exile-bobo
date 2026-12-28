class_name Piece
extends StaticBody3D
## One built sail (wall), raft (deck) or gangway (ramp).

var kind := ""
var key := ""
var cell := Vector2i.ZERO
var base := 0.0
var dir := Vector2i.ZERO
var hp := 120.0
var main: Node

func _init() -> void:
	collision_layer = 2
	collision_mask = 0

func build(t: Dictionary) -> void:
	kind = t.kind
	key = t.key
	cell = t.cell
	base = t.base
	dir = t.dir
	transform = t.xf
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	match kind:
		"wall":
			b.size = Vector3(4, 3, 0.25)
			cs.position.y = 1.5
		"deck":
			b.size = Vector3(4, 0.25, 4)
			cs.position.y = -0.04
		"ramp":
			b.size = Vector3(4, 0.2, 5)
			cs.transform = Transform3D(Basis(Vector3.RIGHT, atan2(3.0, 4.0)), Vector3(0, 1.45, 0))
	cs.shape = b
	add_child(cs)
	var m := MeshInstance3D.new()
	m.mesh = Kit.piece(kind)
	add_child(m)
	m.scale = Vector3.ONE * 0.4
	create_tween().tween_property(m, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func hurt(d: float) -> void:
	hp -= d
	if hp <= 0:
		main.remove_piece(self)
