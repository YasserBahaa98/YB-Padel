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

float h(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float ns(vec3 x) {
	vec3 i = floor(x), f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1,0,0)), f.x), mix(h(i + vec3(0,1,0)), h(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h(i + vec3(0,0,1)), h(i + vec3(1,0,1)), f.x), mix(h(i + vec3(0,1,1)), h(i + vec3(1,1,1)), f.x), f.y), f.z);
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
