class_name WorldView
extends Node3D
## The scenery of one island: sun, environment, sky, sea, ground, plants and props.

var island: Island
var sun: DirectionalLight3D
var environment: Environment
var data: WorldData
var ground: WorldGround
var sea: WorldSea
var sky: WorldSky
var plants: WorldPlants
var props: WorldProps
var _tide := 0.0

func setup(i: Island) -> void:
	island = i
	data = WorldData.new(island)
	sun = Look.make_sun()
	add_child(sun)
	environment = Look.make_environment()
	var we := WorldEnvironment.new()
	we.environment = environment
	add_child(we)
	sky = WorldSky.new()
	add_child(sky)
	sky.setup(environment, sun, data)
	ground = WorldGround.new()
	add_child(ground)
	ground.setup(island, data)
	sea = WorldSea.new()
	add_child(sea)
	sea.setup(data)
	props = WorldProps.new()
	add_child(props)
	props.setup(island)
	plants = WorldPlants.new()
	add_child(plants)
	plants.setup(island, data)
	apply_quality()
	set_tide(_tide)

func apply_quality() -> void:
	Quality.apply_sun(sun)
	Look.balance(sun, environment)
	environment.glow_enabled = Quality.now.glow
	# blobs stand in for shadows where there are none, and only ground the props where there are
	ground.material.set_shader_parameter("blob", 0.3 if sun.shadow_enabled else 0.5)
	sky.apply_quality()
	sea.apply_quality()
	props.apply_quality()
	plants.apply_quality()

func set_tide(y: float) -> void:
	_tide = y
	ground.material.set_shader_parameter("tide", y)
	sea.set_tide(y)
	plants.material.set_shader_parameter("tide", y)

func prop_hit(id: int) -> void:
	props.hit(id)

func remove_prop(id: int) -> void:
	if props.remove(id):
		data.remove_blob(id)
