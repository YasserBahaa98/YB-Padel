shader_type spatial;
#include "toon.gdshaderinc"
uniform vec2 look = vec2(0.0);
uniform vec3 iris : source_color = vec3(0.30, 0.17, 0.07);
uniform float pupil = 0.17;

void fragment() {
	vec2 p = UV - 0.5 - look * 0.17;
	p.x *= 1.0;
	float d = length(p);
	float aa = fwidth(d) * 1.2 + 0.001;
	vec3 c = mix(vec3(0.96, 0.95, 0.92), vec3(0.80, 0.70, 0.68), smoothstep(0.30, 0.52, length(UV - 0.5)));
	float ir = 1.0 - smoothstep(0.215 - aa, 0.215 + aa, d);
	float a = atan(p.y, p.x);
	vec3 ic = iris * (0.75 + 0.45 * sin(a * 22.0) * smoothstep(0.08, 0.2, d) * 0.5 + 0.9 * smoothstep(0.10, -0.16, p.y));
	ic = mix(ic, iris * 0.25, smoothstep(0.175, 0.212, d));
	c = mix(c, ic, ir);
	c = mix(c, vec3(0.012), 1.0 - smoothstep(pupil * 0.72 - aa, pupil * 0.72 + aa, d));
	float g = 1.0 - smoothstep(0.045 - aa, 0.045 + aa, length(p - vec2(-0.075, 0.085)));
	float g2 = 1.0 - smoothstep(0.02 - aa, 0.02 + aa, length(p - vec2(0.07, -0.07)));
	ALBEDO = c;
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
	EMISSION = vec3(g * 0.9 + g2 * 0.4) + c * 0.06;
}

void light() {
	toon_light(NORMAL, LIGHT, VIEW, ATTENUATION, LIGHT_COLOR, 0.25, 0.6, LIGHT_IS_DIRECTIONAL, DIFFUSE_LIGHT, SPECULAR_LIGHT);
}
