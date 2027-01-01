// The one material for all solid models. Colour comes from the mesh: COLOR.rgb is sRGB albedo,
// COLOR.a is baked ambient occlusion. Soft wrapped light, cool shadows, a thin sky-coloured rim.

uniform vec3 shade_tint : source_color = vec3(0.36, 0.40, 0.72);
uniform float rim = 0.22;
uniform vec3 rim_color : source_color = vec3(0.62, 0.82, 1.0);
uniform vec3 tint : source_color = vec3(1.0);

vec3 albedo_of(vec3 c) {
	return OUTPUT_IS_SRGB ? c : pow(c, vec3(2.2)); // the Compatibility renderer wants sRGB in ALBEDO
}

#ifdef CUT
#include "cut.gdshaderinc"

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
#endif

void fragment() {
#ifdef CUT
	if (!IN_SHADOW_PASS && is_cut(FRAGCOORD.xy)) {
		discard;
	}
#endif
	float ao = mix(0.45, 1.0, COLOR.a);
	ALBEDO = albedo_of(COLOR.rgb) * tint * mix(shade_tint, vec3(1.0), ao);
	ROUGHNESS = 0.9;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	EMISSION = rim_color * f * rim * clamp(dot(NORMAL, up) * 0.5 + 0.5, 0.0, 1.0) * (0.3 + ALBEDO);
	// lamps and lit windows: painted exactly in Look.LAMP and left without occlusion (kit.py glow)
	vec3 off = abs(COLOR.rgb / max(COLOR.r, 0.01) - vec3(1.0, 0.878, 0.541));
	float lamp = step(max(off.g, off.b), 0.03) * step(0.8, COLOR.r) * step(0.995, COLOR.a);
	EMISSION += albedo_of(COLOR.rgb) * lamp * 0.75;
}

void light() {
	float d = clamp((dot(NORMAL, LIGHT) + 0.25) / 1.25, 0.0, 1.0);
	d = smoothstep(0.0, 0.75, d);
	DIFFUSE_LIGHT += d * ATTENUATION * LIGHT_COLOR / PI;
}
