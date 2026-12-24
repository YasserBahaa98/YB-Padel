shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Flat court markers. mode: 0 ball shadow, 1 bounce mark, 2 landing spot, 3 aim reticle, 4 chevrons pointing +x
uniform int mode = 0;
uniform float amount = 1.0;
uniform float charge = 0.0;
uniform vec4 col : source_color = vec4(1.0);
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p), a = 0.0, w = fwidth(r) * 1.2;
	vec3 c = col.rgb;
	if (mode == 0) { a = smoothstep(1.0, 0.25, r) * 0.55 * amount; c = vec3(0.0); }
	else if (mode == 1) {
		float n = sin(p.x * 14.0 + p.y * 9.0) * 0.08;
		a = smoothstep(0.95, 0.5, r * vec2(1.0, 0.8).x + n) * 0.55 * amount; c = vec3(0.92, 0.85, 0.62);
	} else if (mode == 2) {
		float t = 0.62 + 0.10 * sin(TIME * 9.0);
		a = (1.0 - smoothstep(0.05, 0.05 + w, abs(r - t))) * 0.8 + (1.0 - smoothstep(0.10, 0.10 + w, r)) * 0.9;
		a *= amount;
	} else if (mode == 4) {
		float x = p.x + abs(p.y) * 0.45, s = fract(x * 1.5 - TIME * 1.8);
		a = smoothstep(0.0, 0.08, s) * smoothstep(0.52, 0.44, s) * step(abs(p.y), 0.72) * smoothstep(1.0, 0.7, abs(p.x)) * amount;
	} else {
		float an = atan(p.y, p.x);
		float seg = step(0.35, abs(sin(an * 2.0 + 0.785)));
		float t = mix(0.86, 0.46, charge);
		a = (1.0 - smoothstep(0.045, 0.045 + w, abs(r - t))) * seg;
		a += 1.0 - smoothstep(0.07, 0.07 + w, r);
		a += (1.0 - smoothstep(0.03, 0.03 + w, abs(r - 0.97))) * step(an / 6.2832 + 0.5, charge) * 0.9;
		a *= amount;
	}
	ALBEDO = c * (mode >= 3 ? 1.5 : 1.0);
	ALPHA = clamp(a, 0.0, 1.0);
}
