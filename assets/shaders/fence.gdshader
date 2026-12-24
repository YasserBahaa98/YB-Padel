shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 color : source_color = vec3(0.10, 0.11, 0.13);
uniform float pitch = 0.05;
uniform float wire = 0.0028;
uniform bool diamond = false;
uniform float far = 0.12;      // coverage once the wires are thinner than a pixel
uniform vec4 hit[4];
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	for (int i = 0; i < 4; i++) {         // the fence rattles
		float d = distance(wp, hit[i].xyz), t = hit[i].w;
		if (t < 1.0) VERTEX += NORMAL * sin(t * 55.0 - d * 6.0) * 0.05 * exp(-t * 5.0) * exp(-d * 1.1);
	}
}
void fragment() {
	vec2 p = diamond ? vec2(UV.x + UV.y, UV.x - UV.y) * 0.7071 : UV;
	p /= pitch;
	vec2 w = fwidth(p);
	vec2 d = abs(fract(p - 0.5) - 0.5);
	float hw = wire / pitch;
	vec2 c = 1.0 - smoothstep(vec2(hw) , vec2(hw) + max(w, vec2(0.0001)), d);
	c = mix(c, vec2(far), smoothstep(0.25, 0.8, w));      // fade to an even veil instead of moire
	float a = 1.0 - (1.0 - c.x) * (1.0 - c.y);
	ALBEDO = color;
	METALLIC = 0.4; ROUGHNESS = 0.45;
	if (diamond) a *= step(wp.y, 0.826 + 0.0016 * wp.x * wp.x);      // the tape is a hair in front: do not draw over it
	ALPHA = clamp(a, 0.0, 1.0);
}
