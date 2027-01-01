class_name Device
## What the game runs on. The only place that asks for the platform.

static var web := OS.has_feature("web")
static var ios := OS.has_feature("ios") or OS.has_feature("web_ios")
static var app := OS.has_feature("mobile")   # installed on a phone or tablet, not in its browser
static var handheld := app or OS.has_feature("web_android") or OS.has_feature("web_ios")
## A Steam Deck, in its own mode or on its desktop. A normal Linux build that notices where it runs.
static var deck := OS.get_cmdline_user_args().has("--deck") or (OS.has_feature("linux") and _is_deck(OS.get_environment("SteamDeck"), _read("/sys/devices/virtual/dmi/id/product_name")))
## Steered by fingers. Starts as a guess; Main follows whatever is used last.
static var touch := handheld or OS.get_cmdline_user_args().has("--touch")

## Steam sets the variable; started without Steam the name of the board tells (first model, then the one with OLED).
static func _is_deck(steam: String, board: String) -> bool:
	return steam == "1" or board.strip_edges() in ["Jupiter", "Galileo"]

static func _read(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	return f.get_line() if f else "" # files in /sys have no length, so no get_as_text

## Everywhere but in browsers, where the page is closed instead.
static func can_quit() -> bool:
	return not web

static func can_fullscreen() -> bool:
	return not app and not ios

## Browsers on Android can put the page sideways after a tap, those on iPhones cannot.
static func can_turn() -> bool:
	return web and handheld and bool(JavaScriptBridge.eval("!!(screen.orientation && screen.orientation.lock)"))

## Defaults that differ from the ones for computers.
static func default(key: String, usual: Variant) -> Variant:
	if handheld:
		match key:
			"fps": return 60 # more only costs battery
			"window": return "fullscreen"
	if deck and key == "window":
		return "fullscreen"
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
