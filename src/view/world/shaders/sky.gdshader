shader_type sky;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 top_color : source_color;
uniform vec3 low_color : source_color;
uniform vec3 sun_color : source_color;
uniform vec3 sun_dir;
uniform int layers = 1;

float puff(vec2 uv) {
	vec4 n = texture(noise_tex, uv);
	return n.b * 0.7 + texture(noise_tex, uv * 2.3).b * 0.3;
}

void sky() {
	vec3 d = EYEDIR;
	float y = max(d.y, 0.0);
	vec3 col = mix(low_color, top_color, pow(smoothstep(0.0, 0.75, y), 0.7));
	col = mix(col, top_color * vec3(0.8, 0.85, 0.98), smoothstep(0.55, 1.0, y));
	float s = max(dot(d, sun_dir), 0.0);
	col += sun_color * (pow(s, 14.0) * 0.22 + pow(s, 180.0) * 0.45);
	col = mix(col, vec3(1.0, 0.98, 0.86), smoothstep(0.9983, 0.9988, s));

	if (!AT_CUBEMAP_PASS && d.y > 0.0) {
		vec2 flat_uv = d.xz / (d.y + 0.22);
		float fade = smoothstep(0.015, 0.11, d.y);
		if (layers > 0) {
			// a far, pale layer behind the big puffs
			float far_c = puff(flat_uv * 0.27 + vec2(0.37 + TIME * 0.0011, 0.11));
			float a = smoothstep(0.645, 0.665, far_c) * smoothstep(0.01, 0.08, d.y);
			col = mix(col, mix(low_color, vec3(1.0), 0.55), a * 0.75);
		}
		vec2 uv = flat_uv * 0.14 + vec2(TIME * 0.0022, TIME * 0.0007);
		float c = puff(uv);
		float body = smoothstep(0.645, 0.66, c);
		if (body > 0.0) {
			// without the second look the thick middle stands in for the underside
			float lit = 1.0 - smoothstep(0.68, 0.76, c);
			if (layers > 0) {
				// thicker towards the sun means this pixel lies in the cloud's own shade
				lit = 1.0 - smoothstep(0.62, 0.71, puff(uv + normalize(sun_dir.xz) * 0.017));
			}
			vec3 shade = mix(vec3(0.72, 0.8, 0.96), vec3(0.84, 0.9, 0.99), smoothstep(0.7, 0.65, c));
			vec3 cloud = mix(shade, vec3(1.0, 0.98, 0.94), lit);
			col = mix(col, mix(low_color, cloud, smoothstep(0.02, 0.25, d.y)), body * fade);
		}
	}
	COLOR = col;
}
