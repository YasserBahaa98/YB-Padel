shader_type spatial;
// Rooftop tiles: herringbone terracotta with polished patches that catch the lights.
uniform vec3 a : source_color = vec3(0.36, 0.27, 0.26);
uniform vec3 b : source_color = vec3(0.52, 0.40, 0.35);
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 p = wp.xz * 1.35;
	vec2 g = floor(p);
	float k = mod(g.x - g.y, 4.0);
	// herringbone: each cell belongs to a 1x2 brick
	vec2 id = g; vec2 f = fract(p);
	float ex = min(f.x, 1.0 - f.x), ey = min(f.y, 1.0 - f.y);
	if (k < 0.5) { id = g; ex = f.x; }
	else if (k < 1.5) { id = g - vec2(1.0, 0.0); ex = 1.0 - f.x; }
	else if (k < 2.5) { id = g; ey = 1.0 - f.y; }
	else { id = g + vec2(0.0, 1.0); ey = f.y; }
	float e = min(ex, ey);
	float aa = fwidth(p.x) + fwidth(p.y);
	float grout = 1.0 - smoothstep(0.02, 0.035 + aa, e);
	float n = texture(noise_tex, wp.xz * 0.4).r, n2 = texture(noise_tex, wp.xz * 0.06).r;
	vec3 c = mix(a, b, h2(id) * 0.7 + n * 0.3);
	c = mix(c, vec3(0.30, 0.25, 0.22), grout * 0.75 * (1.0 - smoothstep(0.3, 1.2, aa)));
	ALBEDO = c * (0.75 + 0.4 * n2);
	ROUGHNESS = mix(0.28, 0.62, smoothstep(0.35, 0.65, n2 * 0.6 + n * 0.4)) + grout * 0.25;
	SPECULAR = 0.5;
}
