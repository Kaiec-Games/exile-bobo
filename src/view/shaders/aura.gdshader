shader_type spatial;
// Light around a glowing dodo: a soft disc that always faces the camera, mixed in rather than added, or it would be lost in daylight. Not dimmed by the haze, so it is seen from afar.
render_mode unshaded, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 tint : source_color = vec3(1.0);

void vertex() {
	float size = length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
}

void fragment() {
	float d = clamp(1.0 - length(UV - 0.5) * 2.0, 0.0, 1.0);
	ALBEDO = tint;
	ALPHA = smoothstep(0.0, 0.85, d) * (0.8 + 0.06 * sin(TIME * 1.4));
}
