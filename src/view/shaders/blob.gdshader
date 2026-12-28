shader_type spatial;
// Soft contact shadow for levels without real shadows.
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	ALBEDO = vec3(0.05, 0.07, 0.2);
	ALPHA = 0.42 * clamp(1.0 - dot(p, p), 0.0, 1.0);
}
