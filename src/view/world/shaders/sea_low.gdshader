shader_type spatial;
render_mode unshaded;

#include "sea_common.gdshaderinc"

varying vec2 p;

void vertex() {
	p = VERTEX.xz;
}

void fragment() {
	float depth = water_depth(p);
	vec4 n = texture(noise_tex, p / 31.0 + vec2(TIME * 0.008, TIME * 0.005));
	float wob = n.g - 0.5;
	vec3 col = sea_color(depth + wob * 0.5);
	col *= 1.0 + smoothstep(0.62, 0.72, n.r) * 0.07;
	// short flecks of light
	col = mix(col, foam_color, smoothstep(0.7, 0.76, n.a) * smoothstep(0.45, 0.6, n.r) * 0.16);
	float foam = smoothstep(0.3, 0.22, depth + wob * 0.45 + sin(TIME * 1.1) * 0.05);
	col = mix(col, foam_color, foam);
	ALBEDO = OUTPUT_IS_SRGB ? col : pow(col, vec3(2.2));
}
