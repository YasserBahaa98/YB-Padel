shader_type spatial;
#include "toon.gdshaderinc"
// Plain cartoon eye: white, one big glossy pupil, a dark outline. Lids are drawn, not modelled.
uniform vec2 look = vec2(0.0);                       // -1..1, y up
uniform vec3 tint : source_color = vec3(0.30, 0.17, 0.07);
uniform vec3 lid : source_color = vec3(0.8, 0.4, 0.1);
uniform float pupil = 1.0;
uniform float top = 0.0;                             // upper lid, 0 open .. 1 half shut
uniform float slant = 0.0;                           // + angry, - worried
uniform float joy = 0.0;                             // lower lid pushed up by a grin
uniform float blink = 0.0;

float disc(vec2 p, float r, float aa) {
	return 1.0 - smoothstep(r - aa, r + aa, length(p));
}

void fragment() {
	float side = UV.x > 1.5 ? -1.0 : 1.0;            // the right eye's UVs sit two units along
	vec2 q = vec2((UV.x - (side < 0.0 ? 2.0 : 0.0)) * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	float aa = fwidth(q.y) + 0.004;
	vec2 pc = look * vec2(0.26, 0.24) - vec2(side * 0.10, 0.0);
	vec2 p = (q - pc) / (vec2(0.54, 0.58) * pupil);
	vec3 c = mix(vec3(0.98), vec3(0.80, 0.83, 0.92), smoothstep(0.1, 1.0, q.y));
	vec3 ink = vec3(0.022, 0.012, 0.022);
	vec3 pu = mix(ink, tint, smoothstep(0.05, -1.0, p.y) * 0.75);
	c = mix(c, pu, disc(p, 1.0, aa * 1.8));
	float g = max(disc(q - pc - vec2(-0.17, 0.25), 0.18, aa), disc(q - pc - vec2(0.18, -0.24), 0.08, aa) * 0.7);
	c = mix(c, vec3(1.0), g);
	c = mix(c, ink, smoothstep(0.90 - aa, 0.90 + aa, length(q)));
	float t = mix(mix(1.25, -0.30, top) + slant * 0.42 * q.x * side, -0.28, blink) - 0.10 * q.x * q.x;
	float b = mix(mix(-1.30, -0.36, joy), -0.32, blink) - 0.30 * q.x * q.x * joy - 0.10 * q.x * q.x;
	float shut = max(smoothstep(-aa, aa, q.y - t), smoothstep(-aa, aa, b - q.y));
	c = mix(c, lid, shut);
	float edge = min(abs(q.y - t), abs(q.y - b));
	c = mix(c, ink, 1.0 - smoothstep(0.055 - aa, 0.055 + aa, edge));
	ALBEDO = c;
	ROUGHNESS = 0.5;
	EMISSION = c * 0.10 + vec3(g * (1.0 - shut) * 0.7);
}

void light() {
	toon_light(NORMAL, LIGHT, VIEW, ATTENUATION, LIGHT_COLOR, 0.6, 0.15, LIGHT_IS_DIRECTIONAL, DIFFUSE_LIGHT, SPECULAR_LIGHT);
}
