shader_type spatial;
// Solid tumbling bits: dirt, chips, planks, cloth, glass. custom = (floor, spin, drag, seed)
render_mode unshaded, skip_vertex_transform, cull_disabled, shadows_disabled;
#include "fx_common.gdshaderinc"
varying vec3 col;

vec3 turn(vec3 v, vec3 a, float ang) {
	return v * cos(ang) + cross(a, v) * sin(ang) + a * dot(a, v) * (1.0 - cos(ang));
}

void vertex() {
	vec3 v = MODEL_MATRIX[0].xyz;
	vec3 timing = MODEL_MATRIX[1].xyz;
	vec3 size = MODEL_MATRIX[2].xyz;
	vec3 origin = MODEL_MATRIX[3].xyz;
	float age = clock - timing.x;
	float t = age / timing.y;
	vec3 n = vec3(0.0, 1.0, 0.0);
	vec3 world = vec3(0.0);
	if (age >= 0.0 && t < 1.0) {
		float g = max(timing.z, 0.01);
		float rest = min(INSTANCE_CUSTOM.x, 0.0);
		float land = (v.y + sqrt(max(v.y * v.y - 2.0 * g * rest, 0.0))) / g;
		float ft = min(age, land);
		vec3 p = flight(origin, v, timing.z, INSTANCE_CUSTOM.z, ft);
		p.y = max(p.y, origin.y + rest);
		float seed = INSTANCE_CUSTOM.w;
		vec3 axis = normalize(vec3(sin(seed * 17.0), cos(seed * 29.0), sin(seed * 41.0 + 1.0)) + 0.001);
		float ang = seed * 6.28 + INSTANCE_CUSTOM.y * ft;
		float s = 1.0 - smoothstep(0.7, 1.0, t);
		world = p + turn(VERTEX * size * s, axis, ang);
		n = turn(NORMAL, axis, ang);
	}
	col = toon(COLOR.rgb, n);
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
}

void fragment() {
	ALBEDO = albedo_of(col, OUTPUT_IS_SRGB);
}
