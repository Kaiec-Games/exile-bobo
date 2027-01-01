shader_type spatial;
// stylized.gdshader for fighters and their weapons: pure key channels in the vertex colour are repainted
// per fighter, with an optional pattern (green: feathers, red: belly, tail and wing tips, blue: glowing glass on weapons), and hits flash.
render_mode diffuse_burley, specular_disabled;

uniform vec3 suit : source_color = vec3(1.0, 0.48, 0.27);
uniform vec3 second : source_color = vec3(1.0);
uniform int pattern = 0; // Outfit.PATTERNS; needs the place at rest in UV and UV2
uniform vec3 accent : source_color = vec3(1.0, 0.94, 0.81);
uniform vec3 lamp : source_color = vec3(1.0, 0.88, 0.54);
uniform float glow = 1.0;
uniform float flash = 0.0;
uniform vec3 shade_tint : source_color = vec3(0.36, 0.40, 0.72);
uniform float rim = 0.3;
uniform vec3 rim_color : source_color = vec3(0.62, 0.82, 1.0);

vec3 albedo_of(vec3 c) {
	return OUTPUT_IS_SRGB ? c : pow(c, vec3(2.2));
}

float edge(float d) { // 0 to 1 across the line d = 0, one pixel wide
	return clamp(d / max(fwidth(d), 0.0001) + 0.5, 0.0, 1.0);
}

float dice(vec3 c) {
	return fract(sin(dot(c, vec3(12.99, 78.23, 37.72))) * 43758.55);
}

// How much of the second colour is at p. middle: the heart of a flower.
float painted(vec3 p, out float middle) {
	middle = 0.0;
	if (pattern == 2) return edge(p.x);
	if (pattern == 3) return edge(0.84 + 0.02 * sin(atan(p.x, p.z) * 9.0) - p.y);
	if (pattern == 4) return edge(sin(p.y * 24.0) + 0.1);
	if (pattern == 5) {
		vec3 q = p * 4.6;
		vec3 c = floor(q);
		vec3 at = c + 0.5 + 0.2 * (vec3(dice(c), dice(c + 7.0), dice(c + 13.0)) - 0.5);
		return edge(0.24 + 0.12 * dice(c + 3.0) - distance(q, at));
	}
	if (pattern == 6) {
		vec2 q = vec2(atan(p.x, -p.z) * 1.75, p.y * 4.6);
		q.x += step(0.5, fract(floor(q.y) * 0.5)) * 0.5;
		vec2 c = floor(q);
		vec2 d = q - c - 0.5;
		float r = length(d);
		float turn = dice(vec3(c, 1.0)) * 6.28;
		middle = edge(0.1 - r);
		return edge(0.27 + 0.12 * cos(atan(d.y, d.x) * 5.0 + turn) - r);
	}
	if (pattern == 7) return 0.5 + 0.5 * sin(p.y * 6.0 + p.x * 2.0 + p.z * 2.0 - TIME * 1.2); // glowing: slow waves
	return 0.0;
}

// The same hue at full strength; even black gives some light.
vec3 neon(vec3 c) {
	return c / max(max(c.r, max(c.g, c.b)), 0.3);
}

void fragment() {
	vec3 c = COLOR.rgb;
	vec3 key = step(vec3(0.02), c); // which channels are present
	float is_suit = key.g * (1.0 - key.r) * (1.0 - key.b);
	float is_accent = key.r * (1.0 - key.g) * (1.0 - key.b);
	float is_glass = key.b * (1.0 - key.r) * (1.0 - key.g);
	vec3 coat = suit;
	if (pattern > 1) {
		float middle;
		coat = mix(coat, second, painted(vec3(UV, UV2.x), middle));
		coat = mix(coat, vec3(1.0, 0.82, 0.25), middle);
	}
	float shine = pattern == 7 ? 1.0 : 0.0;
	coat = mix(coat, neon(coat), shine);
	vec3 base = mix(c, coat * c.g, is_suit);
	base = mix(base, mix(accent, mix(neon(suit), vec3(1.0), 0.45), shine) * c.r, is_accent);
	base = mix(base, mix(vec3(0.13, 0.16, 0.24), lamp * 0.4, glow), is_glass);
	float ao = max(mix(0.45, 1.0, COLOR.a), is_glass);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = albedo_of(base) * mix(shade_tint, vec3(1.0), ao);
	ROUGHNESS = 0.9;
	float f = (1.0 - facing) * (1.0 - facing);
	f *= f;
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	vec3 e = rim_color * f * rim * clamp(dot(NORMAL, up) * 0.5 + 0.5, 0.0, 1.0) * (0.3 + ALBEDO);
	// hot middle, coloured edge
	float core = facing * facing * facing;
	e += mix(lamp, vec3(1.0, 0.95, 0.75), core * 0.45) * is_glass * glow * (0.72 + 0.4 * core);
	e += albedo_of(base) * shine * (is_suit * (0.55 + 0.45 * facing) + is_accent * 0.7);
	EMISSION = e + vec3(1.0, 0.85, 0.7) * flash * 0.4;
}

void light() {
	float d = clamp((dot(NORMAL, LIGHT) + 0.25) / 1.25, 0.0, 1.0);
	d = smoothstep(0.0, 0.75, d);
	DIFFUSE_LIGHT += d * ATTENUATION * LIGHT_COLOR / PI;
}
