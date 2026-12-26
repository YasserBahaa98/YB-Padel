shader_type spatial;
#include "toon.gdshaderinc"
// Court surface: carpet fibres, brushed-in sand, painted lines, wear. Everything is computed from world position.
uniform vec3 base : source_color = vec3(0.02, 0.17, 0.46);
uniform vec3 base2 : source_color = vec3(0.03, 0.23, 0.55);
uniform float half_w = 5.0;
uniform float sandy = 1.0;                           // 0 = freshly laid carpet, no sand and no worn patches
uniform vec3 line_col : source_color = vec3(0.95, 0.96, 0.94);
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wp;

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float seg(float d, float hw) { float a = fwidth(d) * 0.75 + 0.0005; return 1.0 - smoothstep(hw - a, hw + a, abs(d)); }

void fragment() {
	vec2 p = wp.xz;
	float fine = texture(noise_tex, p * 1.9).r;
	float mid = texture(noise_tex, p * mix(vec2(0.31), vec2(0.62, 0.17), sandy)).r;      // sand gets brushed along the court
	float big = texture(noise_tex, p * 0.047).r;
	float fib = texture(noise_tex, p * vec2(9.0, 1.4)).r;
	vec3 c = mix(base, base2, smoothstep(0.35, 0.65, mid) * mix(0.10, 0.5, sandy) + fib * 0.5);
	float sand = smoothstep(0.40, 0.95, big * 0.6 + mid * 0.5) * 0.10;
	// worn, sandier patches where players stand
	vec2 q = vec2(abs(p.x) - half_w * 0.5, abs(p.y) - 7.9);
	sand += exp(-dot(q * vec2(0.6, 0.9), q * vec2(0.6, 0.9))) * 0.16;
	q = vec2(abs(p.x) - half_w * 0.48, abs(p.y) - 2.4);
	sand += exp(-dot(q * 0.8, q * 0.8)) * 0.10;
	c = mix(c, vec3(0.78, 0.66, 0.47), sand * sandy * (0.45 + 0.55 * fine));
	c *= 0.82 + 0.36 * fib;
	float l = seg(abs(p.y) - 6.95, 0.025) + seg(p.x, 0.025) * step(abs(p.y), 7.15);
	l = clamp(l, 0.0, 1.0) * (0.86 + 0.14 * fine) * step(abs(p.x), half_w - 0.01);
	c = mix(c, line_col, l);
	ALBEDO = c;
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
	float e = 0.02;
	float hx = texture(noise_tex, (p + vec2(e, 0.0)) * vec2(9.0, 1.4)).r - fib;
	float hz = texture(noise_tex, (p + vec2(0.0, e)) * vec2(9.0, 1.4)).r - fib;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-hx * 0.8, 1.0, -hz * 0.8)), 0.0)).xyz);
	AO = 1.0 - 0.35 * smoothstep(0.7, 0.0, half_w - abs(p.x)) * 0.8 - 0.25 * smoothstep(0.7, 0.0, 10.0 - abs(p.y));
	AO_LIGHT_AFFECT = 0.4;
}
void light() {
	toon_light(NORMAL, LIGHT, VIEW, ATTENUATION, LIGHT_COLOR, 0.95, 0.15, LIGHT_IS_DIRECTIONAL, DIFFUSE_LIGHT, SPECULAR_LIGHT);
}
