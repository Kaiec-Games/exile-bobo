shader_type canvas_item;
// Height map coloured by the current tide. Heights are stored as (h + 8) / 56.
uniform sampler2D heights : filter_linear, repeat_disable;
uniform float tide = 0.0;
uniform float next_tide = 3.6;
uniform vec3 deep : source_color;
uniform vec3 shallow : source_color;
uniform vec3 sand : source_color;
uniform vec3 grass : source_color;
uniform vec3 high : source_color;
uniform vec3 rock : source_color;
uniform vec3 foam : source_color;

void fragment() {
	// sample centres lie on the grid points
	vec2 uv = UV * (104.0 / 105.0) + 0.5 / 105.0;
	float h = texture(heights, uv).r * 56.0 - 8.0;
	float above = h - tide;
	vec3 c = mix(shallow, deep, clamp(-above / 6.0, 0.0, 1.0));
	if (above > 0.0) {
		float z = h;
		c = mix(sand, grass, smoothstep(1.2, 2.4, z));
		c = mix(c, high, smoothstep(7.0, 12.0, z));
		c = mix(c, rock, smoothstep(17.0, 22.0, z));
		// light from the north west
		vec2 e = vec2(1.0 / 105.0);
		float slope = (texture(heights, uv - e).r - texture(heights, uv + e).r) * 56.0;
		c *= clamp(1.0 - slope * 0.07, 0.72, 1.22);
		// land the next rise will take
		if (h < next_tide) {
			float stripe = step(0.5, fract((UV.x + UV.y) * 26.0));
			c = mix(c, shallow, 0.34 + 0.22 * stripe);
		}
		c = mix(foam, c, smoothstep(0.0, 0.55, above));
	}
	float d = length(UV - 0.5) * 2.0;
	COLOR = vec4(c, 1.0 - smoothstep(0.975, 0.995, d));
}
