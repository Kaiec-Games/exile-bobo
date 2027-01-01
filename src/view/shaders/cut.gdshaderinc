// what stands between the camera and the dodo dissolves, see SeeThrough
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
	float gone = open * (1.0 - smoothstep(radius - 0.35, radius, off)) * (1.0 - smoothstep(len - 0.45, len - 0.2, along));
	int x = int(pixel.x) & 3;
	int y = int(pixel.y) & 3;
	int a = x ^ y;
	float grid = (float(((a & 1) << 3) | ((y & 1) << 2) | (a & 2) | ((y & 2) >> 1)) + 0.5) / 16.0;
	return gone > grid;
}
