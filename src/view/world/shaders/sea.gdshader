shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_opaque;

#include "sea_common.gdshaderinc"

varying vec2 p;
varying float swell;

void vertex() {
	p = VERTEX.xz;
	// only in the middle, where there are vertices; flat towards the shore so it never cuts through the beach
	float amp = smoothstep(0.8, 4.0, water_depth(p)) * (1.0 - smoothstep(100.0, 124.0, max(abs(p.x), abs(p.y))));
	float w = sin(p.x * 0.19 + TIME * 0.9) * 0.6 + sin(p.y * 0.27 - TIME * 0.7 + p.x * 0.08) * 0.4;
	swell = w * amp;
	VERTEX.y += swell * 0.16;
}

void fragment() {
	float depth = water_depth(p);
	vec4 a = texture(noise_tex, p / 37.0 + vec2(TIME * 0.009, TIME * 0.004));
	vec4 b = texture(noise_tex, p / 19.0 - vec2(TIME * 0.006, TIME * 0.011));
	float wob = a.g - 0.5;
	vec3 col = sea_color(depth + wob * 0.7);
	// slow drifting light and dark fields, then thin bright crests where the two layers cross
	col *= 0.95 + smoothstep(0.45, 0.6, a.r) * 0.08 + swell * 0.05;
	float net = 1.0 - smoothstep(0.0, 0.07, abs(a.r + b.g - 1.02));
	float dist = length(VERTEX);
	col = mix(col, foam_color, net * 0.13 * smoothstep(110.0, 25.0, dist) * smoothstep(0.35, 0.65, b.r));

	float surge = sin(TIME * 1.1 + a.r * 9.0);
	float edge = depth + wob * 0.5 + surge * 0.07;
	float foam = smoothstep(0.34, 0.26, edge);
	// a second, broken line that runs towards the beach
	float run = fract(TIME * 0.16 + a.r * 1.5);
	float ring = 1.0 - smoothstep(0.05, 0.11, abs(edge - mix(1.5, 0.35, run)));
	foam = max(foam, ring * smoothstep(0.42, 0.55, b.r) * smoothstep(0.0, 0.25, run) * 0.8);
	col = mix(col, foam_color, foam);

	// stylised glints: small four-point sparkles that swell and vanish
	vec2 cell = floor(p / 5.0);
	float r = fract(sin(dot(cell, vec2(12.99, 78.23))) * 43758.5);
	vec2 q = fract(p / 5.0) - 0.5 - (vec2(r, fract(r * 17.0)) - 0.5) * 0.6;
	float life = max(sin(TIME * (0.8 + r) + r * 40.0), 0.0);
	float star = step(abs(q.x) * abs(q.y) * 60.0 + (abs(q.x) + abs(q.y)), 0.1 * life * life * step(0.7, fract(r * 7.0)));
	col = mix(col, vec3(1.0), star * smoothstep(90.0, 40.0, dist) * step(2.0, depth));

	// a bit more sky at flat angles
	vec3 upward = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float graze = pow(1.0 - clamp(dot(VIEW, upward), 0.0, 1.0), 5.0);
	col = mix(col, far_color, graze * 0.35);

	ALBEDO = OUTPUT_IS_SRGB ? col : pow(col, vec3(2.2));
	// the sand shows through in the shallows
	ALPHA = max(mix(0.45, 1.0, smoothstep(0.1, 1.8, depth)), foam);
}
