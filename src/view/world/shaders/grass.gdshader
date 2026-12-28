shader_type spatial;
render_mode diffuse_burley, specular_disabled, cull_disabled;

#include "terrain.gdshaderinc"
#include "meadow.gdshaderinc"

uniform float far_end = 45.0;

varying vec3 col;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float part = UV.x;
	float h = UV.y;
	// the same colour as the ground under the root
	vec3 base = meadow(textureLod(noise_tex, root.xz / 90.0, 0.0).r, textureLod(noise_tex, root.xz / 23.0, 0.0).g);
	col = mix(base * 0.93, base * vec3(1.3, 1.22, 0.9), h);
	if (part > 1.5) {
		int kind = int(INSTANCE_CUSTOM.r + 0.5);
		col = kind == 1 ? vec3(1.0, 0.97, 0.88) : (kind == 2 ? vec3(1.0, 0.45, 0.38) : vec3(0.72, 0.6, 1.0));
		if (part > 2.5) {
			col = vec3(1.0, 0.78, 0.2);
		}
	}
	float keep = 1.0 - smoothstep(far_end * 0.65, far_end, distance(root, CAMERA_POSITION_WORLD));
	// gone where the tide has turned the ground to sand
	keep *= smoothstep(max(1.3, tide + 0.8), max(1.3, tide + 0.8) + 0.3, root.y);
	if (part > 0.5 && INSTANCE_CUSTOM.r < 0.5) {
		keep = 0.0;
	}
	VERTEX *= keep;
	float phase = root.x * 0.35 + root.z * 0.27;
	float w = sin(TIME * 1.7 + phase) + 0.4 * sin(TIME * 3.3 + phase * 1.7);
	VERTEX.x += w * 0.05 * h * h * keep;
	VERTEX.z += w * 0.03 * h * h * keep;
}

void fragment() {
	ALBEDO = OUTPUT_IS_SRGB ? col : pow(col, vec3(2.2));
	ROUGHNESS = 0.95;
	// both sides are lit like the ground below
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
}

void light() {
	float d = clamp((dot(NORMAL, LIGHT) + 0.25) / 1.25, 0.0, 1.0);
	d = smoothstep(0.0, 0.75, d);
	DIFFUSE_LIGHT += d * ATTENUATION * LIGHT_COLOR / PI;
}
