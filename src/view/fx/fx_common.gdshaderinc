// Shared by all effect shaders. The instance matrix is pure data, in full float precision:
// column 0 = velocity, column 1 = (birth, life, gravity), column 2 = size, column 3 = position.
uniform float clock;
uniform vec3 sun_dir = vec3(0.45, 0.73, 0.5);

vec3 albedo_of(vec3 c, bool srgb) {
	return srgb ? c : pow(c, vec3(2.2));
}

// same two tones as the world material: warm in the sun, blue-violet away from it
vec3 toon(vec3 c, vec3 n) {
	float d = smoothstep(-0.35, 0.65, dot(n, sun_dir));
	return c * mix(vec3(0.60, 0.62, 0.88), vec3(1.08, 1.04, 0.96), d);
}

// position after t seconds with horizontal and vertical air drag
vec3 flight(vec3 p, vec3 v, float g, float drag, float t) {
	float k = max(drag, 0.001);
	float f = (1.0 - exp(-k * t)) / k;
	return p + v * f + vec3(0.0, -0.5 * g * t * t, 0.0);
}

mat3 aim(vec3 dir) {
	vec3 z = normalize(dir + vec3(0.0, 0.00001, 0.0));
	vec3 x = normalize(cross(abs(z.y) > 0.98 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0), z));
	return mat3(x, cross(z, x), z);
}
