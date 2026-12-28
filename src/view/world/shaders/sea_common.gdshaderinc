#include "terrain.gdshaderinc"

uniform vec3 shallow_color : source_color;
uniform vec3 deep_color : source_color;
uniform vec3 foam_color : source_color;
uniform vec3 far_color : source_color;

// metres of water above the ground; deep outside the island
float water_depth(vec2 p) {
	if (max(abs(p.x), abs(p.y)) >= HALF) {
		return tide + 6.0;
	}
	return tide - texture(height_tex, data_uv(p)).r;
}

vec3 sea_color(float depth) {
	vec3 bright = mix(shallow_color, vec3(0.45, 0.92, 0.84), smoothstep(1.2, 0.1, depth));
	vec3 c = mix(bright, shallow_color * vec3(0.8, 0.9, 0.97), smoothstep(1.0, 2.6, depth));
	return mix(c, deep_color, smoothstep(2.2, 5.6, depth));
}
