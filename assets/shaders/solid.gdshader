shader_type spatial;
#include "toon.gdshaderinc"
uniform vec3 color : source_color = vec3(0.8);
uniform float rough = 0.5;
uniform float metal = 0.0;
uniform float spec_amt = 1.0;
uniform float grain = 0.05;       // fine procedural variation so nothing looks like plain plastic
uniform float emit = 0.0;
uniform float weave = 0.0;        // cloth ribs
varying vec3 op;

void vertex() { op = VERTEX; }

vec4 h4(float x, float y, vec2 z, float x1) { vec4 a = vec4(x, x1, x, x1), b = vec4(z.xx, z.yy); return fract(a * y * b * (a + y + b)); }      // the four corners of a cell at one height
float ns(vec3 x) {
	vec3 i = floor(x), f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	vec3 p = fract(i * 0.3183099 + 0.1) * 17.0, q = fract((i + 1.0) * 0.3183099 + 0.1) * 17.0;      // shared by all eight corners
	vec4 lo = h4(p.x, p.y, vec2(p.z, q.z), q.x), up = h4(p.x, q.y, vec2(p.z, q.z), q.x);
	vec2 a = mix(vec2(lo.x, lo.z), vec2(lo.y, lo.w), f.x), b = mix(vec2(up.x, up.z), vec2(up.y, up.w), f.x);
	vec2 c = mix(a, b, f.y);
	return mix(c.x, c.y, f.z);
}

void fragment() {
	float n = ns(op * 26.0) * 0.6 + ns(op * 90.0) * 0.4;
	float rib = weave > 0.0 ? 0.5 + 0.5 * sin(op.y * 900.0) * smoothstep(2.2, 0.8, fwidth(op.y) * 900.0) : 0.0;      // even tone once the ribs are too fine to draw
	ALBEDO = color * (1.0 + (n - 0.5) * grain * 2.0) * (1.0 - rib * weave * 0.25);
	ROUGHNESS = clamp(rough + (n - 0.5) * 0.12, 0.03, 1.0);
	METALLIC = metal;
	SPECULAR = 0.45;
	EMISSION = color * emit;
}

void light() {
	toon_light(NORMAL, LIGHT, VIEW, ATTENUATION, LIGHT_COLOR, ROUGHNESS, spec_amt, LIGHT_IS_DIRECTIONAL, DIFFUSE_LIGHT, SPECULAR_LIGHT);
	SPECULAR_LIGHT *= mix(vec3(1.0), color * 2.2, metal);
}
