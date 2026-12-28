shader_type spatial;
render_mode diffuse_burley, specular_disabled;

#include "terrain.gdshaderinc"
#include "meadow.gdshaderinc"

uniform vec3 sand_color : source_color;
uniform vec3 rock_color : source_color;
uniform vec3 dirt_color : source_color;
uniform float blob = 0.5;

varying vec3 world;
varying float up;

void vertex() {
	world = VERTEX; // the chunks are not moved
	up = NORMAL.y;
}

void fragment() {
	vec2 p = world.xz;
	vec4 big = texture(noise_tex, p / 90.0);
	vec4 fine = texture(noise_tex, p / 23.0);
	vec4 mask = texture(mask_tex, data_uv(p));
	float wob = fine.g - 0.5;
	float h = world.y;

	vec3 col = meadow(big.r, fine.g);
	// short strokes so the ground is never a flat sheet, fading out before they could shimmer
	float dabs = texture(noise_tex, p / 13.0).a;
	col *= 1.0 + smoothstep(0.69, 0.74, dabs) * 0.055 - smoothstep(0.29, 0.24, dabs) * 0.035;

	float dirt = smoothstep(0.47, 0.50, mask.r + wob * 0.55);
	vec3 soil = dirt_color * (1.0 + smoothstep(0.55, 0.62, fine.b) * 0.1);
	col = mix(col, dirt_color * 0.82, smoothstep(0.36, 0.39, mask.r + wob * 0.55));
	col = mix(col, soil, dirt);

	float steep = up + wob * 0.12;
	float rock = smoothstep(0.790, 0.778, steep) * smoothstep(0.9, 1.0, h + wob);
	// strata follow the height, warped a little
	float band = fract(h * 0.55 + big.g * 1.7);
	vec3 stone = rock_color * vec3(0.87, 0.86, 0.77) * mix(0.86, 1.14, smoothstep(0.42, 0.5, band)) * mix(1.0, 1.1, smoothstep(0.55, 0.6, fine.r));
	stone = mix(stone, stone * vec3(1.18, 1.05, 0.9), smoothstep(0.45, 0.65, big.b));
	col = mix(col, col * 0.78, smoothstep(0.825, 0.815, steep) * (1.0 - rock));
	// rounded slabs: dark creases between them, a light upper lip
	float slab = texture(noise_tex, vec2(p.x + p.y, h * 2.2) / 17.0).b;
	stone *= 1.0 - smoothstep(0.47, 0.43, slab) * 0.22 + smoothstep(0.66, 0.69, slab) * 0.1;
	col = mix(col, stone, rock);
	// a pale lip where the grass breaks off
	col = mix(col, col * 1.16, rock * smoothstep(0.766, 0.774, steep));

	float shore = h + wob * 0.7;
	float beach = max(1.25, tide + 0.8);
	float sandy = smoothstep(beach + 0.03, beach - 0.01, shore) * (1.0 - rock * 0.8);
	vec3 sand = sand_color * (1.0 + (smoothstep(0.55, 0.65, fine.r) - 0.5) * 0.07);
	// a darker lip where the grass ends
	col = mix(col, col * 0.8, smoothstep(beach + 0.32, beach + 0.05, shore) * (1.0 - sandy) * (1.0 - rock));
	col = mix(col, sand, sandy);
	float wet = smoothstep(tide + 0.5, tide + 0.38, h + wob * 0.3);
	col = mix(col, col * vec3(0.72, 0.68, 0.7), wet);

	float shade = mask.g * blob;
	col = mix(col, col * vec3(0.3, 0.36, 0.62), shade);
	ALBEDO = OUTPUT_IS_SRGB ? col : pow(col, vec3(2.2));
	ROUGHNESS = 0.95;
}

void light() {
	float d = clamp((dot(NORMAL, LIGHT) + 0.25) / 1.25, 0.0, 1.0);
	d = smoothstep(0.0, 0.75, d);
	DIFFUSE_LIGHT += d * ATTENUATION * LIGHT_COLOR / PI;
}
