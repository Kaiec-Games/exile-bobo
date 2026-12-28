shader_type spatial;
// Bright diamonds stretched along a direction: sparks, embers, muzzle spikes, glints.
// size = (width, length, -). custom = (drag, -, -, mode): 0 flies, 1 flash spike, 2 glint spike
render_mode unshaded, skip_vertex_transform, cull_back, shadows_disabled;
#include "fx_common.gdshaderinc"
varying vec3 col;

void vertex() {
	vec3 v = MODEL_MATRIX[0].xyz;
	vec3 timing = MODEL_MATRIX[1].xyz;
	vec3 size = MODEL_MATRIX[2].xyz;
	vec3 origin = MODEL_MATRIX[3].xyz;
	float age = clock - timing.x;
	float t = age / timing.y;
	vec3 world = vec3(0.0);
	float tip = VERTEX.z;
	if (age >= 0.0 && t < 1.0) {
		float mode = INSTANCE_CUSTOM.w;
		vec3 p = origin;
		vec3 dir = v;
		float w = size.x;
		float len = size.y;
		if (mode < 0.5) {
			p = flight(origin, v, timing.z, INSTANCE_CUSTOM.x, age);
			dir = v * exp(-INSTANCE_CUSTOM.x * age) + vec3(0.0, -timing.z * age, 0.0);
			float s = 1.0 - t * t;
			w *= s;
			len *= s;
		} else if (mode < 1.5) {
			float s = 1.0 - 0.6 * t * t;
			w *= s;
			len *= s;
		} else {
			float s = sin(t * 3.14159);
			w *= s;
			len *= s;
		}
		world = p + aim(dir) * vec3(VERTEX.x * w, VERTEX.y * w, VERTEX.z * len);
	}
	// white-hot near the root, full colour towards the tip
	col = mix(mix(COLOR.rgb, vec3(1.0, 0.98, 0.88), 0.65), COLOR.rgb, smoothstep(0.1, 0.8, tip));
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
}

void fragment() {
	ALBEDO = albedo_of(col, OUTPUT_IS_SRGB);
}
