shader_type sky;
// No TIME in here on purpose: it would make Godot rebuild the reflection cubemap every frame (0.4 ms on every preset).
uniform vec3 top : source_color = vec3(0.13, 0.14, 0.38);
uniform vec3 mid : source_color = vec3(0.72, 0.34, 0.46);
uniform vec3 horizon : source_color = vec3(1.0, 0.62, 0.36);
uniform vec3 sun_col : source_color = vec3(1.0, 0.82, 0.55);
uniform float stars = 0.2;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
float h3(vec3 p) { p = fract(p * vec3(443.897, 441.423, 437.195)); p += dot(p, p.yzx + 19.19); return fract((p.x + p.y) * p.z); }
void sky() {
	vec3 d = EYEDIR;
	float y = max(d.y, 0.0);
	vec3 c = mix(horizon, mid, smoothstep(0.0, 0.17, y));
	c = mix(c, top, smoothstep(0.12, 0.65, y));
	float s = LIGHT0_ENABLED ? max(dot(d, LIGHT0_DIRECTION), 0.0) : 0.0;
	c += sun_col * (pow(s, 6.0) * 0.16 + pow(s, 90.0) * 0.35);
	if (!AT_CUBEMAP_PASS) c += sun_col * smoothstep(0.9993, 0.9996, s) * 6.0;
	if (d.y > 0.0) {
		// long thin bands low down, where the match camera looks
		float bn = textureLod(noise_tex, vec2((d.x + d.z * 0.4) * 0.42, d.y * 3.6), 0.0).r;
		float band = smoothstep(0.50, 0.66, bn) * smoothstep(0.015, 0.07, d.y) * smoothstep(0.34, 0.16, d.y);
		c = mix(c, mix(mid * 0.86, horizon * 1.12, smoothstep(0.70, 0.52, bn)), band * 0.55);
		vec2 uv = d.xz / (d.y + 0.18) * 0.16;
		float n = texture(noise_tex, uv).r * 0.6 + texture(noise_tex, uv * 2.7).r * 0.4;
		float cl = smoothstep(0.50, 0.72, n) * smoothstep(0.06, 0.26, d.y);
		vec3 cc = mix(mid * 0.9 + 0.08, horizon * 1.15, smoothstep(0.75, 0.45, n) + pow(s, 4.0) * 0.6);
		c = mix(c, cc, cl * 0.75);
		// one round star per lucky cell; cells whose centre is off the sphere would be cut in half, so they stay empty
		vec3 q = floor(d * 120.0), o = (q + 0.5) / 120.0;
		float r = length(o), pick = h3(q);
		if (stars > 0.0 && pick > 0.965 && abs(r - 1.0) < 0.0025) {
			float size = mix(0.0009, 0.0021, h3(q + 3.0));
			c += smoothstep(size, size * 0.25, distance(d, o / r)) * stars * mix(0.5, 1.4, h3(q + 7.0)) * smoothstep(0.10, 0.45, d.y) * (1.0 - cl);
		}
	}
	COLOR = c;
}
