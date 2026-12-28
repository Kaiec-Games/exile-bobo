uniform vec3 grass_a : source_color;
uniform vec3 grass_b : source_color;

// Large soft patches in three tones; patch is noise r, wob noise g.
vec3 meadow(float patch, float wob) {
	vec3 c = mix(grass_a, mix(grass_a, grass_b, 0.55), smoothstep(0.47, 0.53, patch + (wob - 0.5) * 0.12));
	// sunlit yellowish clearings
	return mix(c, vec3(0.66, 0.82, 0.27), smoothstep(0.34, 0.28, patch + (wob - 0.5) * 0.12));
}
