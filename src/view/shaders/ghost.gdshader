shader_type spatial;
// Preview of a part: translucent, with stripes that travel upwards.
render_mode unshaded, blend_mix, depth_draw_always, cull_back, shadows_disabled;

uniform vec3 color : source_color = vec3(0.3, 0.7, 1.0);

varying vec3 at;

void vertex() {
	VERTEX += NORMAL * 0.025; // never on the same plane as a part that stands there
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float stripe = smoothstep(-0.25, 0.25, sin((at.x + at.y * 1.4 + at.z) * 5.0 - TIME * 4.0));
	float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 c = color + stripe * 0.18 + f * f * 0.3;
	ALBEDO = OUTPUT_IS_SRGB ? c : pow(c, vec3(2.2));
	ALPHA = 0.3 + stripe * 0.14 + f * 0.2;
}
