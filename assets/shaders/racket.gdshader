shader_type spatial;
#include "toon.gdshaderinc"
uniform vec3 col_a : source_color = vec3(0.1);
uniform vec3 col_b : source_color = vec3(1.0, 0.5, 0.1);
uniform int style = 0;

void fragment() {
	vec2 p = UV - vec2(0.5, 0.45);
	float k;
	int s = style % 4;
	if (s == 0) k = step(0.5, fract((p.x + p.y) * 3.2)) * step(p.y, 0.12);
	else if (s == 1) k = step(abs(length(p) - 0.30), 0.045) + step(length(p), 0.10);
	else if (s == 2) k = step(0.0, sin(p.y * 26.0 + sin(p.x * 14.0) * 1.4));
	else k = step(abs(p.x), 0.07 + 0.25 * max(0.0, 0.18 - abs(p.y + 0.05)));
	float weave = (step(0.5, fract(UV.x * 90.0)) + step(0.5, fract(UV.y * 90.0))) * 0.02;
	ALBEDO = mix(col_a, col_b, clamp(k, 0.0, 1.0)) + weave;
	ROUGHNESS = 0.32;
	SPECULAR = 0.5;
}
void light() {
	toon_light(NORMAL, LIGHT, VIEW, ATTENUATION, LIGHT_COLOR, ROUGHNESS, 1.0, LIGHT_IS_DIRECTIONAL, DIFFUSE_LIGHT, SPECULAR_LIGHT);
}
