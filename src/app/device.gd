class_name Device
## What the game runs on. The only place that asks for the platform.

static var web := OS.has_feature("web")
static var ios := OS.has_feature("ios") or OS.has_feature("web_ios")
static var app := OS.has_feature("mobile")   # installed on a phone or tablet, not in its browser
static var handheld := app or OS.has_feature("web_android") or OS.has_feature("web_ios")
## Steered by fingers. Starts as a guess; Main follows whatever is used last.
static var touch := handheld or OS.get_cmdline_user_args().has("--touch")

static func can_quit() -> bool:
	return not web and not handheld

static func can_fullscreen() -> bool:
	return not app and not ios

## Defaults that differ from the ones for computers.
static func default(key: String, usual: Variant) -> Variant:
	if handheld:
		match key:
			"fps": return 60 # more only costs battery
			"window": return "fullscreen"
	return usual

## Room taken by the camera cutout, left and right, in interface units.
static func insets(view: Viewport) -> Vector2:
	if not app:
		return Vector2.ZERO
	var win := DisplayServer.window_get_size()
	var safe := DisplayServer.get_display_safe_area()
	if win.x <= 0 or safe.size.x <= 0:
		return Vector2.ZERO
	return Vector2(maxf(0, safe.position.x), maxf(0, win.x - safe.end.x)) * view.get_visible_rect().size.x / win.x
