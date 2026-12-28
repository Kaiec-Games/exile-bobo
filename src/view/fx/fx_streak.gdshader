shader_type spatial;
// The only see-through layer: tracers, rifle trails and the column of light.
// custom = (mode, -, -, -): 0 tracer (velocity = end - start, size = width, tail, speed),
// 1 column (size = radius, height), 2 lingering trail (velocity = end - start, size.x = width)
render_mode unshaded, skip_vertex_transform, cull_back, depth_draw_never, shadows_disabled, blend_mix;
#include "fx_common.gdshaderinc"
varying vec4 col;

void vertex() {
	vec3 v = MODEL_MATRIX[0].xyz;
	vec3 timing = MODEL_MATRIX[1].xyz;
	vec3 size = MODEL_MATRIX[2].xyz;
	vec3 origin = MODEL_MATRIX[3].xyz;
	float age = clock - timing.x;
	float t = age / timing.y;
	float mode = INSTANCE_CUSTOM.x;
	float z = VERTEX.z; // 0 tail, 1 head
	vec3 world = vec3(0.0);
	col = vec4(COLOR.rgb, 0.0);
	if (age >= 0.0 && t < 1.0) {
		float d = max(length(v), 0.001);
		vec3 dir = v / d;
		if (mode < 0.5) {
			float head = age * size.z;
			float tail = clamp(head - size.y, 0.0, d);
			head = min(head, d);
			world = origin + dir * mix(tail, head, z);
			// never wider than a thin line on screen, however close it passes the camera
			float w = min(size.x, distance(world, CAMERA_POSITION_WORLD) * 0.005);
			world += aim(dir) * vec3(VERTEX.xy * w, 0.0);
			col = vec4(mix(COLOR.rgb * vec3(1.0, 0.75, 0.55), vec3(1.0, 0.98, 0.9), z * z), mix(0.55, 1.0, z));
		} else if (mode < 1.5) {
			float grow = 1.0 - pow(1.0 - min(t / 0.2, 1.0), 3.0);
			float w = size.x * (1.0 - smoothstep(0.3, 1.0, t)) * grow;
			world = origin + vec3(VERTEX.x * w, z * size.y * grow, VERTEX.y * w);
			col = vec4(mix(vec3(1.0, 0.95, 0.75), COLOR.rgb, min(z * 3.0, 1.0)), 0.6 * (1.0 - z) * (1.0 - t));
		} else {
			float w = size.x * (1.0 - t);
			world = origin + aim(dir) * vec3(VERTEX.xy * w, z * d);
			col = vec4(COLOR.rgb, 0.8 * (1.0 - t) * mix(0.35, 1.0, z));
		}
	}
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
}

void fragment() {
	ALBEDO = albedo_of(col.rgb, OUTPUT_IS_SRGB);
	ALPHA = col.a;
}
