shader_type spatial;
render_mode alpha_to_coverage;
#include "toon.gdshaderinc"
// The simple face's eye: one dot that looks around and blinks. Shares its uniform names with eye.gdshader.
uniform vec2 look = vec2(0.0);
uniform float blink = 0.0;
uniform float top = 0.0;

void fragment() {
	vec2 q = vec2((UV.x - (UV.x > 1.5 ? 2.0 : 0.0)) * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	vec2 p = (q - look * vec2(0.24, 0.20)) / vec2(0.46, 0.60 * (1.0 - 0.86 * blink) * (1.0 - 0.35 * top));
	float d = length(p), aa = fwidth(d) + 0.002;
	ALBEDO = mix(vec3(0.030, 0.014, 0.022), vec3(1.0), 1.0 - smoothstep(0.24 - aa, 0.24 + aa, length(p - vec2(-0.32, 0.38))));
	ROUGHNESS = 0.5;
	ALPHA = 1.0 - smoothstep(1.0 - aa, 1.0 + aa, d);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * 256.0;
}

void light() {
	toon_light(NORMAL, LIGHT, VIEW, ATTENUATION, LIGHT_COLOR, 0.6, 0.10, LIGHT_IS_DIRECTIONAL, DIFFUSE_LIGHT, SPECULAR_LIGHT);
}
