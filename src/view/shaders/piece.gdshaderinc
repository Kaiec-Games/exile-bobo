// stylized.gdshader for built parts: INSTANCE_CUSTOM.x is the damage (0..1), .y a seed for where it tears.
uniform vec3 shade_tint : source_color = vec3(0.36, 0.40, 0.72);
uniform float rim = 0.22;
uniform vec3 rim_color : source_color = vec3(0.62, 0.82, 1.0);

#ifdef CUT
// what stands between the camera and the dodo dissolves, see BuildView.see_through
uniform vec3 eye;
uniform vec3 focus;
uniform float open = 0.0;
varying vec3 spot;

bool is_cut(vec2 pixel) {
	vec3 line = focus - eye;
	float len = max(length(line), 0.01);
	float along = dot(spot - eye, line) / len;
	float off = length(spot - eye - line / len * along);
	float radius = mix(1.25, 0.8, clamp(along / len, 0.0, 1.0));
	float gone = open * (1.0 - smoothstep(radius - 0.35, radius, off)) * (1.0 - smoothstep(len - 0.8, len - 0.45, along));
	int x = int(pixel.x) & 3;
	int y = int(pixel.y) & 3;
	int a = x ^ y;
	float grid = (float(((a & 1) << 3) | ((y & 1) << 2) | (a & 2) | ((y & 2) >> 1)) + 0.5) / 16.0;
	return gone > grid;
}
#endif

varying vec3 at;
varying float damage;

vec3 albedo_of(vec3 c) {
	return OUTPUT_IS_SRGB ? c : pow(c, vec3(2.2));
}

void vertex() {
	damage = INSTANCE_CUSTOM.x;
	at = VERTEX + INSTANCE_CUSTOM.y * 7.0;
	// equal positions move equally, so nothing splits open
	VERTEX += sin(VERTEX.yzx * 17.0 + INSTANCE_CUSTOM.y * 30.0) * damage * damage * 0.05;
#ifdef CUT
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
#endif
}

void fragment() {
#ifdef CUT
	if (!IN_SHADOW_PASS && is_cut(FRAGCOORD.xy)) {
		discard;
	}
#endif
	float ao = mix(0.45, 1.0, COLOR.a);
	vec3 c = COLOR.rgb;
	// long thin splits, only where there is damage
	float n = sin(at.x * 6.5 + sin(at.y * 4.0 + at.z * 3.0) * 1.7) * sin(at.y * 2.6 - at.x * 2.3 + sin(at.z * 5.0 + at.x * 4.0));
	float hurt = step(0.001, damage);
	float tear = smoothstep(0.0, 0.05, n - (1.02 - damage * 0.48)) * hurt;
	float edge = smoothstep(0.0, 0.05, n - (0.91 - damage * 0.48)) * hurt - tear;
	c *= 1.0 - damage * 0.4;
	c = mix(c, vec3(1.0, 0.86, 0.6), edge * 0.35);
	c = mix(c, vec3(0.2, 0.12, 0.14), tear);
	ALBEDO = albedo_of(c) * mix(shade_tint, vec3(1.0), ao);
	ROUGHNESS = 0.9;
	float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	f *= f * f * f;
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	EMISSION = rim_color * f * rim * clamp(dot(NORMAL, up) * 0.5 + 0.5, 0.0, 1.0) * (0.3 + ALBEDO);
}

void light() {
	float d = clamp((dot(NORMAL, LIGHT) + 0.25) / 1.25, 0.0, 1.0);
	d = smoothstep(0.0, 0.75, d);
	DIFFUSE_LIGHT += d * ATTENUATION * LIGHT_COLOR / PI;
}
