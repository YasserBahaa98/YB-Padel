shader_type spatial;
#include "toon.gdshaderinc"
// Spectators. COLOR.r tint mask, COLOR.g arm; INSTANCE_CUSTOM = phase, hue pick, team, energy
uniform float hype = 0.15;
uniform float clock = 0.0;
uniform vec3 own : source_color = vec3(0.04);
varying vec3 tint;
varying float part;
vec3 pal(float t) {
	vec3 c[7] = vec3[](vec3(0.95,0.45,0.10), vec3(0.90,0.08,0.12), vec3(0.98,0.78,0.12), vec3(0.42,0.65,0.14), vec3(0.62,0.14,0.42), vec3(0.98,0.60,0.45), vec3(0.20,0.42,0.16));
	return c[int(clamp(t * 7.0, 0.0, 6.0))];
}
void vertex() {
	float ph = INSTANCE_CUSTOM.x * 6.283, en = INSTANCE_CUSTOM.w;
	float h = clamp(hype * (0.55 + en), 0.0, 1.3);
	float sp = 5.0 + 5.0 * en;
	float j = abs(sin(clock * sp + ph));
	VERTEX.y += j * 0.30 * h * h;
	VERTEX.xz += vec2(sin(clock * (1.1 + en) + ph), 0.0) * 0.03 * VERTEX.y;
	float sq = 1.0 + (j - 0.5) * 0.10 * h;
	VERTEX.y *= sq;
	// arms swing up around the shoulder
	float arm = COLOR.g;
	if (arm > 0.5) {
		float side = COLOR.b > 0.75 ? 1.0 : -1.0;
		vec3 s = vec3(side * 0.24, 0.62, 0.0);
		vec3 q = VERTEX - s;
		float a = h * (1.9 + 0.5 * sin(clock * 11.0 + ph + side));
		q.xy = mat2(vec2(cos(a), sin(a) * side), vec2(-sin(a) * side, cos(a))) * q.xy;
		VERTEX = s + q;
	}
	tint = pal(INSTANCE_CUSTOM.y);
	part = COLOR.r;
}
void fragment() {
	ALBEDO = mix(part < 0.05 ? own : vec3(1.0), tint * (0.55 + 0.45 * part), step(0.05, part));
	ROUGHNESS = 0.6;
}
void light() {
	toon_light(NORMAL, LIGHT, VIEW, ATTENUATION, LIGHT_COLOR, 0.6, 0.4, LIGHT_IS_DIRECTIONAL, DIFFUSE_LIGHT, SPECULAR_LIGHT);
}
