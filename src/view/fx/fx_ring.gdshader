shader_type spatial;
// Expanding flat ring that gets thinner. size = surface normal. custom = (radius, thickness, -, -)
render_mode unshaded, skip_vertex_transform, cull_disabled, shadows_disabled;
#include "fx_common.gdshaderinc"
varying vec3 col;

void vertex() {
	vec3 v = MODEL_MATRIX[0].xyz;
	vec3 timing = MODEL_MATRIX[1].xyz;
	vec3 up = MODEL_MATRIX[2].xyz;
	vec3 origin = MODEL_MATRIX[3].xyz;
	float age = clock - timing.x;
	float t = age / timing.y;
	vec3 world = vec3(0.0);
	if (age >= 0.0 && t < 0.85) { // stop before it is a shimmering hairline
		float out_t = 1.0 - (1.0 - t) * (1.0 - t);
		float r = INSTANCE_CUSTOM.x * mix(0.25, 1.0, out_t);
		float th = INSTANCE_CUSTOM.y * (1.0 - t);
		mat3 b = aim(up);
		float rr = max(r - th * VERTEX.y, 0.0);
		world = origin + v * age + (b[0] * VERTEX.x + b[1] * VERTEX.z) * rr;
	}
	col = COLOR.rgb;
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
}

void fragment() {
	ALBEDO = albedo_of(col, OUTPUT_IS_SRGB);
}
