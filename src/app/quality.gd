class_name Quality
## Graphics levels. Views read `Quality.now` in apply_quality(); nobody else asks for the level itself.

const LEVELS := ["low", "medium", "high"]
const TABLE := {
	# integrated graphics of old laptops: no real shadows, few plants, lower inner resolution
	"low": {"scale": 0.7, "msaa": 0, "shadows": 0, "shadow_range": 0.0, "grass": 0.12, "far_detail": 60.0, "water": 0, "glow": false, "particles": 0.5, "clouds": 0},
	"medium": {"scale": 0.9, "msaa": 0, "shadows": 2048, "shadow_range": 45.0, "grass": 0.4, "far_detail": 100.0, "water": 1, "glow": false, "particles": 1.0, "clouds": 1},
	"high": {"scale": 1.0, "msaa": 2, "shadows": 4096, "shadow_range": 80.0, "grass": 1.0, "far_detail": 160.0, "water": 1, "glow": true, "particles": 1.0, "clouds": 1}}

static var level := "medium"
static var now: Dictionary = TABLE["medium"]

static func use(l: String) -> void:
	level = l if TABLE.has(l) else "medium"
	now = TABLE[level]

## First guess from the graphics chip; the game corrects it by measuring.
static func guess() -> String:
	if Device.deck:
		return "medium"
	var n := RenderingServer.get_video_adapter_name().to_lower()
	if Device.handheld:
		for strong in ["adreno (tm) 7", "adreno (tm) 8", "mali-g71", "mali-g72", "immortalis", "apple"]:
			# the older Mali-G71 and G72 share their first digits with the G710 and G720
			if n.contains(strong) and not (n + " ").contains(strong + " mc") and not n.ends_with(strong if strong.begins_with("mali") else "?"):
				return "medium"
		return "low"
	if n.contains("intel") and not n.contains("arc"):
		return "low"
	if n.contains("llvmpipe") or n.contains("swiftshader") or n.contains("microsoft basic"):
		return "low"
	if n.contains("rtx") or n.contains("apple m") or n.contains("radeon rx") or n.contains("arc"):
		return "high"
	return "medium"

## A Deck shows few pixels and has a graphics chip to match, so medium keeps all of them there.
static func full_scale() -> float:
	return 1.0 if Device.deck and level != "low" else now.scale

static func apply_viewport(v: Viewport) -> void:
	v.scaling_3d_scale = full_scale()
	if Device.handheld: # small screens have more pixels than anyone can see
		var win := v.get_window().size if v.get_window() else Vector2i(1280, 720)
		v.scaling_3d_scale = clampf(800.0 / maxf(mini(win.x, win.y), 1.0), 0.4, now.scale)
	v.msaa_3d = {0: Viewport.MSAA_DISABLED, 2: Viewport.MSAA_2X, 4: Viewport.MSAA_4X}[now.msaa]
	RenderingServer.directional_shadow_atlas_set_size(maxi(now.shadows, 256), true)

static func apply_sun(s: DirectionalLight3D) -> void:
	s.shadow_enabled = now.shadows > 0
	s.directional_shadow_max_distance = maxf(now.shadow_range, 1.0)
	s.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	s.directional_shadow_blend_splits = true
	s.directional_shadow_fade_start = 0.7
	s.shadow_bias = 0.08
	s.shadow_normal_bias = 2.5
