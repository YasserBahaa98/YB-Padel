shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Flat court markers. mode: 0 ball shadow, 1 bounce mark, 2 landing spot, 3 aim reticle, 4 chevrons pointing +x, 5 where to stand, 6 an area of `size` m to aim into
uniform int mode = 0;
uniform float amount = 1.0;
uniform float charge = 0.0;
uniform vec2 size = vec2(1.0);
uniform vec4 col : source_color = vec4(1.0);
float el(vec2 p, vec2 r) { return (length(p / r) - 1.0) * min(r.x, r.y); }
// two shoe soles, toes to -y and a little open; below 0 is inside
float sole(vec2 p) {
	vec2 s = mat2(vec2(0.99, -0.14), vec2(0.14, 0.99)) * vec2(abs(p.x) - 0.25, p.y);
	float a = el(s - vec2(0.0, -0.26), vec2(0.155, 0.36)), b = el(s - vec2(-0.01, 0.34), vec2(0.12, 0.27));
	float h = clamp(0.5 + 0.5 * (b - a) / 0.16, 0.0, 1.0);
	return mix(b, a, h) - 0.16 * h * (1.0 - h);
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p), a = 0.0, w = fwidth(r) * 1.2;
	vec3 c = col.rgb;
	if (mode == 0) { a = smoothstep(1.0, 0.25, r) * 0.55 * amount; c = vec3(0.0); }
	else if (mode == 1) {
		float n = sin(p.x * 14.0 + p.y * 9.0) * 0.08;
		a = smoothstep(0.95, 0.5, r + n) * (0.35 + 0.65 * smoothstep(0.0, 0.7, r)) * col.a * amount;
	} else if (mode == 2) {
		float t = 0.62 + 0.10 * sin(TIME * 9.0);
		a = (1.0 - smoothstep(0.05, 0.05 + w, abs(r - t))) * 0.8 + (1.0 - smoothstep(0.10, 0.10 + w, r)) * 0.9;
		a *= amount;
	} else if (mode == 4) {
		float x = p.x + abs(p.y) * 0.45, s = fract(x * 1.5 - TIME * 1.8);
		a = smoothstep(0.0, 0.08, s) * smoothstep(0.52, 0.44, s) * step(abs(p.y), 0.72) * smoothstep(1.0, 0.7, abs(p.x)) * amount;
	} else if (mode == 5) {              // two soles in a pool of light, thin enough to see the court through
		float d = sole(p), px = fwidth(d) * 0.75 + 0.002, l = smoothstep(1.0, 0.0, r);
		a = max(l * l * 0.17, (1.0 - smoothstep(-px, px, d)) * 0.33) * amount;
	} else if (mode == 6) {              // a thin fill, a clear edge, round corners
		vec2 q = abs(p) * size * 0.5 - size * 0.5 + 0.18;
		float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 0.18, px = fwidth(d) + 0.002;
		a = (1.0 - smoothstep(-px, 0.0, d)) * mix(0.48, 1.0, smoothstep(-0.07 - px, -0.07, d)) * amount;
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
