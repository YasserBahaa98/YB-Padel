shader_type canvas_item;
render_mode blend_mix;
// Full-screen punch on big hits: radial speed lines and a brief vignette. No screen read, so it is nearly free.
uniform float amount = 0.0;
uniform vec2 centre = vec2(0.5);
uniform vec4 col : source_color = vec4(1.0, 0.95, 0.8, 1.0);
uniform float dark = 0.0;
float h(float n) { return fract(sin(n * 91.17) * 43758.5453); }
void fragment() {
	vec2 d = (UV - centre) * vec2(1.78, 1.0);
	float r = length(d), a = atan(d.y, d.x);
	float k = floor(a * 28.0), seed = floor(TIME * 24.0);
	float w = abs(fract(a * 28.0) - 0.5) * 2.0;
	float on = step(0.55, h(k + seed * 7.0));
	float inner = 0.42 + 0.35 * h(k * 3.1 + seed);
	float line = on * smoothstep(inner, inner + 0.5, r) * smoothstep(1.0, 0.3, w) * amount;
	float v = smoothstep(0.55, 1.15, r) * dark;
	COLOR = vec4(mix(vec3(0.03, 0.0, 0.06), col.rgb, step(0.02, line)), clamp(max(line * 0.42, v * step(line, 0.02)), 0.0, 0.9));
}
