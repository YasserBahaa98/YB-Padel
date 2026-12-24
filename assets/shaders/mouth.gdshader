shader_type spatial;
render_mode alpha_to_coverage;
#include "toon.gdshaderinc"
// The whole mouth is a drawing on a patch that follows the body: one bold line that can open and show a tongue.
uniform float curve = 0.5;                           // + smile, - frown
uniform float open = 0.0;
uniform float wide = 0.5;
uniform float tongue = 0.0;                          // tip out of the corner, for concentration

float line(vec2 p, float y, float slope, float over) {
	return length(vec2(over, (p.y - y) / sqrt(1.0 + slope * slope)));
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	float aa = fwidth(p.x) + 0.002;
	float a = clamp(p.x / wide, -1.0, 1.0);
	float over = max(abs(p.x) - wide, 0.0);
	float mid = curve * 0.62 * wide * (a * a - 0.45) + open * 0.22;
	float dm = curve * 1.24 * a;
	float up = mid + open * 0.10 * (1.0 - a * a);
	float drop = open * (0.42 + 0.55 * wide);
	float lo = mid - drop * (1.0 - a * a * a * a);
	float d = min(line(p, up, dm - open * 0.2 * a / wide, over), line(p, lo, dm + drop * 4.0 * a * a * a / wide, over));
	float in_mouth = step(over, 0.0) * step(p.y, up) * step(lo, p.y);
	vec3 ink = vec3(0.045, 0.014, 0.024);
	vec3 c = mix(ink, vec3(0.30, 0.025, 0.055), in_mouth);
	float tg = 1.0 - smoothstep(-aa, aa, length((p - vec2(0.0, mid - drop * 1.02)) / vec2(wide * 0.72, drop * 0.52 + 0.001)) - 1.0);
	c = mix(c, vec3(0.90, 0.24, 0.27), tg * in_mouth);
	float line_w = 0.060;
	float ink_a = 1.0 - smoothstep(line_w - aa, line_w + aa, d);
	c = mix(c, ink, ink_a);
	float alpha = max(ink_a, in_mouth);
	// tongue tip hanging over the line
	vec2 tp = p - vec2(wide * 0.45, mid - 0.09);
	float td = length(tp / vec2(0.115, 0.15)) - 1.0;
	float tip = (1.0 - smoothstep(-aa * 6.0, aa * 6.0, td)) * step(p.y, mid + 0.02) * tongue;
	float tip_in = (1.0 - smoothstep(-aa * 6.0, aa * 6.0, td + 0.36)) * tongue;
	c = mix(c, mix(ink, vec3(0.90, 0.24, 0.27), tip_in), tip * (1.0 - ink_a));
	alpha = max(alpha, tip);
	ALBEDO = c;
	ROUGHNESS = 0.6;
	EMISSION = c * 0.10;
	ALPHA = alpha;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * 256.0;
}

void light() {
	toon_light(NORMAL, LIGHT, VIEW, ATTENUATION, LIGHT_COLOR, 0.7, 0.05, LIGHT_IS_DIRECTIONAL, DIFFUSE_LIGHT, SPECULAR_LIGHT);
}
