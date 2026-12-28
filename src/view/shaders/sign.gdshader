shader_type spatial;
// Floating loot sign: bobs and turns by itself. INSTANCE_CUSTOM.rgb is the loot colour, .a the phase.
render_mode unshaded, shadows_disabled;

varying vec3 tone;
varying vec3 normal;

void vertex() {
	float a = TIME * 1.4 + INSTANCE_CUSTOM.a * 6.283;
	mat3 turn = mat3(vec3(cos(a), 0.0, -sin(a)), vec3(0.0, 1.0, 0.0), vec3(sin(a), 0.0, cos(a)));
	VERTEX = turn * VERTEX;
	normal = turn * NORMAL;
	VERTEX.y += sin(TIME * 2.3 + INSTANCE_CUSTOM.a * 6.283) * 0.11;
	tone = INSTANCE_CUSTOM.rgb;
}

void fragment() {
	float shade = dot(normalize(normal), vec3(0.4, 0.75, 0.53)) * 0.5 + 0.5;
	float detail = 0.55 + 0.45 * sqrt(dot(COLOR.rgb, vec3(0.3, 0.6, 0.1)));
	float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 c = tone * detail * (0.6 + 0.45 * shade) + f * f * 0.28 + pow(shade, 10.0) * 0.14;
	ALBEDO = OUTPUT_IS_SRGB ? c : pow(c, vec3(2.2));
}
