shader_type spatial;
// Opaque cartoon puffs (dust, smoke, foam): pop up, drift, shrink away. No transparency, no overdraw.
// custom = (drag, -, -, seed)
render_mode unshaded, skip_vertex_transform, cull_back, shadows_disabled;
#include "fx_common.gdshaderinc"
varying vec3 col;
varying vec3 nrm;

void vertex() {
	vec3 v = MODEL_MATRIX[0].xyz;
	vec3 timing = MODEL_MATRIX[1].xyz;
	vec3 size = MODEL_MATRIX[2].xyz;
	vec3 origin = MODEL_MATRIX[3].xyz;
	float age = clock - timing.x;
	float t = age / timing.y;
	vec3 world = vec3(0.0);
	nrm = vec3(0.0, 1.0, 0.0);
	if (age >= 0.0 && t < 1.0) {
		float a = min(t / 0.22, 1.0) - 1.0;
		float pop = 1.0 + a * a * (2.7 * a + 1.7); // overshoots a little
		float s = mix(0.3, 1.0, pop) * (1.0 - smoothstep(0.4, 1.0, t));
		float yaw = INSTANCE_CUSTOM.w * 6.28;
		mat3 r = mat3(vec3(cos(yaw), 0.0, -sin(yaw)), vec3(0.0, 1.0, 0.0), vec3(sin(yaw), 0.0, cos(yaw)));
		world = flight(origin, v, timing.z, INSTANCE_CUSTOM.x, age) + (r * VERTEX) * size * s;
		nrm = r * NORMAL;
	}
	col = COLOR.rgb;
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
}

void fragment() {
	ALBEDO = albedo_of(toon(col, normalize(nrm)), OUTPUT_IS_SRGB);
}
