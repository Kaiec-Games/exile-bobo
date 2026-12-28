shader_type spatial;
// The look of stylized.gdshader, with a top that bends in the wind. Keep fragment and light in step with it.
render_mode diffuse_burley, specular_disabled;

uniform vec3 shade_tint : source_color = vec3(0.36, 0.40, 0.72);
uniform float rim = 0.22;
uniform vec3 rim_color : source_color = vec3(0.62, 0.82, 1.0);
uniform float sway = 0.1;
uniform float from_height = 1.0;
uniform float to_height = 6.0;
uniform float far_end = 100000.0;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float t = clamp((VERTEX.y - from_height) / (to_height - from_height), 0.0, 1.5);
	float phase = root.x * 0.13 + root.z * 0.17;
	float w = sin(TIME * 1.3 + phase) * 0.7 + sin(TIME * 2.9 + phase * 2.0 + VERTEX.x * 0.8) * 0.3;
	VERTEX.x += w * sway * t * t;
	VERTEX.z += cos(TIME * 1.1 + phase) * sway * 0.6 * t * t;
	VERTEX *= 1.0 - smoothstep(far_end - 10.0, far_end, distance(root, CAMERA_POSITION_WORLD));
}

void fragment() {
	float ao = mix(0.45, 1.0, COLOR.a);
	vec3 c = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	ALBEDO = c * mix(shade_tint, vec3(1.0), ao);
	ROUGHNESS = 0.9;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	EMISSION = rim_color * f * rim * clamp(dot(NORMAL, up) * 0.5 + 0.5, 0.0, 1.0) * (0.3 + ALBEDO);
}

void light() {
	float d = clamp((dot(NORMAL, LIGHT) + 0.25) / 1.25, 0.0, 1.0);
	d = smoothstep(0.0, 0.75, d);
	DIFFUSE_LIGHT += d * ATTENUATION * LIGHT_COLOR / PI;
}
