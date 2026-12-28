// Shared by ground, grass and sea, so that they agree on colours and shore.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D height_tex : filter_linear, repeat_disable;
uniform sampler2D mask_tex : filter_linear, repeat_disable;
uniform float tide = 0.0;

const float HALF = 104.0;

vec2 data_uv(vec2 p) {
	return (p + HALF + 0.5) / 209.0;
}
