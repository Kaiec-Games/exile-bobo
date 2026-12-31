class_name Doll
extends SubViewportContainer
## One dodo that turns slowly in a menu, to try on an Outfit.

var _view := SubViewport.new()
var _bird := ActorView.new()
var _actor := Actor.new()
var _yaw := PI - 0.5

func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	add_child(_view)
	var light := WorldEnvironment.new()
	light.environment = Look.make_environment()
	light.environment.background_mode = Environment.BG_CLEAR_COLOR
	_view.add_child(light)
	var sun := Look.make_sun()
	sun.rotation = Vector3(-0.7, 0.5, 0)
	Look.balance(sun, light.environment)
	_view.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 26
	_view.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.7, 6.6), Vector3(0, 1.18, 0))
	_bird.shadowless = true
	_view.add_child(_bird)
	_bird.setup(0)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_actor.free()

func wear(o: Array) -> void:
	_bird.dress(o)

func _process(dt: float) -> void:
	_yaw = wrapf(_yaw + dt * 0.55, -PI, PI)
	_actor.last_yaw = _yaw
	_actor.yaw = _yaw
	_actor.grounded = true
	_bird.update_from(_actor, 1.0, dt)
