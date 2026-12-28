class_name Look
## Palette, shared material and light. All colours in the game come from here (sRGB hex).

const GRASS := Color("6fc24a")
const GRASS_DARK := Color("2f8f56")
const SAND := Color("f7dda0")
const ROCK := Color("8c86a8")
const DIRT := Color("b9805a")
const WOOD := Color("a5653b")
const WOOD_DARK := Color("6e3f35")
const WOOD_LIGHT := Color("d99a5b")
const CLOTH := Color("fff0cf")
const CORAL := Color("ff6b57")
const TEAL := Color("1fa7a8")
const BRASS := Color("f2b544")
const STEEL := Color("54628a")
const WATER := Color("1fb5c9")
const WATER_DEEP := Color("1762a8")
const FOAM := Color("eafcff")
const SKY_TOP := Color("2f7fe0")
const SKY_LOW := Color("bfe9f5")
const SUN := Color("fff0c9")
const AMBIENT := Color("a9c4ff")
const INK := Color("14233f")
const LAMP := Color("ffe08a")

const TIERS := [Color("c98f55"), Color("b8c7d9"), Color("ff7f66"), Color("b79bff")]
const LOOT := {"armor": Color("46b7ff"), "health": Color("6fe06a"), "timber": Color("f0a552")}
## One bright colour per fighter; index is the actor id.
const ACTORS := [Color("ff7a45"), Color("33a8e8"), Color("7ed04b"), Color("d86ce0"), Color("ffc93c"), Color("5f73f0"), Color("f0527a"), Color("2cc6a0")]

const SUN_ANGLES := Vector3(-0.82, 0.75, 0.0)

static var _solid: ShaderMaterial

static func solid() -> ShaderMaterial:
	if _solid == null:
		_solid = ShaderMaterial.new()
		_solid.shader = preload("res://src/view/shaders/stylized.gdshader")
	return _solid

## Puts the shared material on every surface of an imported model.
static func dress(n: Node) -> void:
	for m in n.find_children("*", "MeshInstance3D", true, false):
		m.material_override = solid()

## The mesh of an imported one-object model.
static func mesh_of(path: String) -> Mesh:
	var n: Node = load(path).instantiate()
	var found := n.find_children("*", "MeshInstance3D", true, false)
	var m: Mesh = found[0].mesh if found.size() > 0 else (n as MeshInstance3D).mesh
	n.free()
	return m

static func make_sun() -> DirectionalLight3D:
	var s := DirectionalLight3D.new()
	s.rotation = SUN_ANGLES
	s.light_color = SUN
	return s

static func make_environment() -> Environment:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = SKY_LOW
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = AMBIENT
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	return e

## Same brightness with and without shadows: the Compatibility renderer adds a shadow-casting light
## in sRGB space but one without shadows in linear space. Always call this after changing either.
static func balance(sun: DirectionalLight3D, e: Environment) -> void:
	sun.light_energy = 0.26 if sun.shadow_enabled else 0.75
	e.ambient_light_energy = 0.5 if sun.shadow_enabled else 0.58
