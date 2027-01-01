class_name BuildView
extends Node3D
## Picture of all built parts and supply buoys: one MultiMesh per shape, so their number costs almost nothing.
## Only instances that are moving are touched.

const PIECES := {Rules.Kind.WALL: preload("res://assets/pieces/wall.glb"), Rules.Kind.RAMP: preload("res://assets/pieces/ramp.glb"), Rules.Kind.DECK: preload("res://assets/pieces/deck.glb")}
const BUOY := preload("res://assets/props/crate.glb")
const SIGNS := {"armor": preload("res://assets/props/shield.glb"), "health": preload("res://assets/props/cross.glb"), "timber": preload("res://assets/props/log.glb"),
	"weapon1": preload("res://assets/actors/rattler.glb"), "weapon2": preload("res://assets/actors/horn.glb"), "weapon3": preload("res://assets/actors/glass.glb"), "weapon4": preload("res://assets/actors/bomb.glb")}
const PIECE_SHADER := preload("res://src/view/shaders/piece.gdshader")
const CUT_SHADER := preload("res://src/view/shaders/piece_cut.gdshader")
const GHOST_SHADER := preload("res://src/view/shaders/ghost.gdshader")
const SIGN_SHADER := preload("res://src/view/shaders/sign.gdshader")

const SPARE := 48            # slots for parts that are still collapsing
const CRATES := 128
const POP := 0.2
const SHAKE := 0.28
const FALL := 0.25
const CRATE_POP := 0.35
const SIGN_HEIGHT := 1.95

class Item:
	var pool: Pool
	var slot := 0
	var xf: Transform3D
	var custom := Color(0, 0, 0, 0)
	var born := 0.0          # seconds since it appeared
	var hit := SHAKE         # seconds since the last damage
	var gone := -1.0         # seconds since removal, -1 while standing
	var seed := 0.0

## Instances of one mesh, kept densely packed.
class Pool:
	var node: MultiMeshInstance3D
	var swarm: Swarm
	var items: Array[Item] = []

	func add(it: Item) -> bool:
		if items.size() >= swarm.mm.instance_count:
			return false
		it.pool = self
		it.slot = items.size()
		items.append(it)
		swarm.show(items.size())
		node.visible = true
		swarm.paint(it.slot, Color.WHITE)
		swarm.custom(it.slot, it.custom)
		return true

	func remove(it: Item) -> void:
		var last: Item = items.pop_back()
		if last != it:
			items[it.slot] = last
			last.slot = it.slot
			swarm.copy(items.size(), last.slot)
		swarm.show(items.size())
		node.visible = not items.is_empty()

var _pieces := {}            # kind -> Pool
var _buoys: Pool
var _signs := {}             # loot key -> Pool
var _built := {}             # piece id -> Item
var _where := {}             # piece id -> position, kept for late askers
var _crates := {}            # crate id -> [buoy Item, sign Item]
var _moving := {}            # Item -> true
var _whole := ShaderMaterial.new()
var _cut := ShaderMaterial.new()
var _open := 0.0             # how far what blocks the view is dissolved
var _ghost: MeshInstance3D
var _ghost_mat: ShaderMaterial
var _ghost_meshes := {}

func _init() -> void:
	_whole.shader = PIECE_SHADER
	_cut.shader = CUT_SHADER
	for kind in PIECES:
		var mesh := _mesh_in(PIECES[kind])
		_ghost_meshes[kind] = mesh
		_pieces[kind] = _pool(mesh, _whole, Rules.MAX_PIECES + SPARE)
	_buoys = _pool(_mesh_in(BUOY), Look.solid(), CRATES)
	var sign_mat := ShaderMaterial.new()
	sign_mat.shader = SIGN_SHADER
	for key in SIGNS:
		var mesh := _mesh_in(SIGNS[key])
		if key.begins_with("weapon"):
			mesh = _centred(mesh, 1.05)
		_signs[key] = _pool(mesh, sign_mat, CRATES)
	_ghost = MeshInstance3D.new()
	_ghost_mat = ShaderMaterial.new()
	_ghost_mat.shader = GHOST_SHADER
	_ghost.material_override = _ghost_mat
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.visible = false
	add_child(_ghost)

func _ready() -> void:
	apply_quality()
	_warm_up()

## Draws every shape once, too small to see. Otherwise the first part built in a match costs a tenth of a second.
func _warm_up() -> void:
	var tiny := Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3.ZERO)
	var pools: Array = _pieces.values() + _signs.values() + [_buoys]
	for p: Pool in pools:
		if p.items.is_empty():
			p.swarm.place(0, tiny)
			p.swarm.show(1)
			p.node.visible = true
	_ghost.mesh = _ghost_meshes.values()[0]
	_ghost.transform = tiny
	_ghost.visible = true
	for i in 6:
		if i == 3:
			_wear(_cut)
		await get_tree().process_frame
	_wear(_whole)
	for p: Pool in pools:
		p.swarm.show(p.items.size())
		p.node.visible = not p.items.is_empty()

## Not part of the view contract's list, but harmless to call: shadows follow the level.
func apply_quality() -> void:
	var cast := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if Quality.now.shadows > 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for p in _pieces.values():
		p.node.cast_shadow = cast
	_buoys.node.cast_shadow = cast

static func _mesh_in(scene: PackedScene) -> Mesh:
	var n: Node = scene.instantiate()
	var mesh: Mesh = (n.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	n.free()
	return mesh

## A copy of a mesh, scaled and moved so that it turns about its middle.
static func _centred(mesh: Mesh, scale: float) -> Mesh:
	var st := SurfaceTool.new()
	var box := mesh.get_aabb()
	# the barrel runs along Z: lay it across so that it reads from the side first
	var basis := Basis(Vector3.UP, PI / 2) * Basis.from_scale(Vector3.ONE * scale)
	st.append_from(mesh, 0, Transform3D(basis, -(basis * box.get_center())))
	return st.commit()

func _pool(mesh: Mesh, mat: Material, capacity: int) -> Pool:
	var p := Pool.new()
	# without instance colours the Compatibility renderer turns vertex colours black
	p.swarm = Swarm.new(mesh, capacity, 0, true, true)
	p.node = p.swarm.node
	p.node.material_override = mat
	# the whole island: instances come and go, the bounds must not be recomputed each time
	p.node.custom_aabb = AABB(Vector3(-170, -30, -170), Vector3(340, 110, 340))
	p.node.visible = false
	add_child(p.node)
	return p

func on_event(e: Dictionary) -> void:
	match e.type:
		"built":
			_add_piece(e.piece, e.kind, e.xf)
		"piece_hurt":
			var it: Item = _built.get(e.piece)
			if it:
				it.custom.r = clampf(1.0 - e.hp, 0.0, 1.0)
				it.pool.swarm.custom(it.slot, it.custom)
				it.hit = 0.0
				_moving[it] = true
		"broken":
			var it: Item = _built.get(e.piece)
			if it:
				_built.erase(e.piece)
				it.gone = 0.0
				_moving[it] = true
		"crate":
			_add_crate(e.crate, e.at, e.loot)
		"crate_gone", "pickup":
			for it in _crates.get(e.crate, []):
				it.gone = 0.0
				_moving[it] = true
			_crates.erase(e.crate)

func _add_piece(id: int, kind: int, xf: Transform3D) -> void:
	_where[id] = xf.origin + Vector3(0, 0.0 if kind == Rules.Kind.DECK else 1.5, 0)
	var pool: Pool = _pieces[kind]
	var it := Item.new()
	it.seed = fposmod(id * 0.618, 1.0)
	it.custom = Color(0, it.seed, 0, 0)
	# Parts can share space (crossing walls, walls half a storey apart). A few centimetres
	# of difference keep their faces from fighting for the same pixels.
	var across := 1.0 if absf(xf.basis.x.x) < 0.5 else 0.0
	var half := float(posmod(roundi(xf.origin.y / 1.5), 2))
	xf.origin += Vector3(0, across * 0.022, 0) + (xf.basis.x + xf.basis.z) * half * 0.022
	it.xf = xf
	if pool.add(it):
		_built[id] = it
		_moving[it] = true
		_place(it)

func _add_crate(id: int, at: Vector3, loot: Dictionary) -> void:
	var key: String = loot.type
	var colour: Color
	if key == "weapon":
		key = "weapon%d" % loot.id
		colour = Look.TIERS[clampi(loot.tier, 0, 3)]
	else:
		colour = Look.LOOT[key]
	var seed := fposmod(id * 0.618, 1.0)
	var pair := []
	for part in [[_buoys, 0.0], [_signs[key], SIGN_HEIGHT]]:
		var it := Item.new()
		it.seed = seed
		it.xf = Transform3D(Basis(Vector3.UP, seed * TAU), at + Vector3(0, part[1], 0))
		it.custom = Color(colour.r, colour.g, colour.b, seed)
		if (part[0] as Pool).add(it):
			pair.append(it)
			_moving[it] = true
			_place(it)
	_crates[id] = pair

## Overshooting ease from 0 to 1.
static func _back(k: float) -> float:
	var t := k - 1.0
	return 1.0 + t * t * (2.9 * t + 1.9)

## Writes the transform for the item's current age; true once it is at rest.
func _place(it: Item) -> bool:
	var crate := it.pool == _buoys or _signs.values().has(it.pool)
	var pop := CRATE_POP if crate else POP
	var basis := it.xf.basis
	var at := it.xf.origin
	var size := Vector3.ONE
	if it.born < pop:
		var k := it.born / pop
		var s := 0.25 + 0.75 * _back(k)
		size = Vector3.ONE * s if crate else Vector3(lerpf(0.8, 1.0, _back(k)), s, lerpf(0.8, 1.0, _back(k)))
	if it.hit < SHAKE:
		var k := 1.0 - it.hit / SHAKE
		at += basis.x * sin(it.hit * 75.0) * 0.055 * k + basis.z * sin(it.hit * 61.0) * 0.04 * k
	if it.gone >= 0.0:
		var k := clampf(it.gone / FALL, 0.0, 1.0)
		if crate:
			size *= maxf(1.0 - k * k, 0.001)
		else:
			basis = basis * Basis(Vector3.RIGHT, (it.seed - 0.5) * 0.7 * k) * Basis(Vector3.BACK, (fposmod(it.seed * 7.0, 1.0) - 0.5) * 0.6 * k)
			size *= Vector3(1.0 - 0.45 * k * k, maxf(1.0 - k * k, 0.02), 1.0 - 0.45 * k * k)
			at.y += sin(k * PI) * 0.25 - k * k * 0.5
	it.pool.swarm.place(it.slot, Transform3D(basis * Basis.from_scale(size), at))
	return it.born >= pop and it.hit >= SHAKE and it.gone < 0.0

func _process(dt: float) -> void:
	for it: Item in _moving.keys():
		it.born += dt
		it.hit += dt
		if it.gone >= 0.0:
			it.gone += dt
			if it.gone >= FALL:
				it.pool.remove(it)
				_moving.erase(it)
				continue
		if _place(it):
			_moving.erase(it)

func _wear(mat: ShaderMaterial) -> void:
	for p: Pool in _pieces.values():
		p.node.material_override = mat

## Dissolves built parts between the camera and the fighter it follows while `blocked`.
func see_through(eye: Vector3, focus: Vector3, blocked: bool, dt: float) -> void:
	blocked = blocked or _behind_posts(eye, focus)
	var was := _open
	_open = move_toward(_open, 1.0 if blocked else 0.0, dt * (25.0 if blocked else 5.0))
	if _open > 0.0:
		_cut.set_shader_parameter("eye", eye)
		_cut.set_shader_parameter("focus", focus)
		_cut.set_shader_parameter("open", _open)
	if (_open > 0.0) != (was > 0.0):
		_wear(_cut if _open > 0.0 else _whole)

## The posts and beams below a ramp stop nobody, so the camera does not feel them.
func _behind_posts(eye: Vector3, focus: Vector3) -> bool:
	for it in (_pieces[Rules.Kind.RAMP] as Pool).items:
		if it.xf.origin.distance_squared_to(focus) > 64.0:
			continue
		var a := it.xf.affine_inverse() * eye
		var b := it.xf.affine_inverse() * focus
		for side: Plane in [Plane(Vector3.RIGHT, 1.9), Plane(Vector3.LEFT, 1.9), Plane(Vector3.FORWARD, 1.9)]:
			var hit: Variant = side.intersects_segment(a, b)
			if hit != null and absf(hit.x) < 2.2 and absf(hit.z) < 2.2 and hit.y > -0.2 and hit.y < 1.8 - hit.z * 0.75:
				return true
	return false

func show_ghost(kind: int, xf: Transform3D, affordable: bool) -> void:
	_ghost.mesh = _ghost_meshes[kind]
	_ghost.transform = xf
	_ghost_mat.set_shader_parameter("color", Color(0.22, 0.62, 1.0) if affordable else Color(1.0, 0.3, 0.3))
	_ghost.visible = true

func hide_ghost() -> void:
	_ghost.visible = false

func piece_position(id: int) -> Vector3:
	return _where.get(id, Vector3.ZERO)
