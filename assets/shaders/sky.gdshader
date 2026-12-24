shader_type sky;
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
	vec3 c = mix(horizon, mid, smoothstep(0.0, 0.22, y));
	c = mix(c, top, smoothstep(0.12, 0.65, y));
	float s = LIGHT0_ENABLED ? max(dot(d, LIGHT0_DIRECTION), 0.0) : 0.0;
	c += sun_col * (pow(s, 6.0) * 0.16 + pow(s, 90.0) * 0.35);
	if (!AT_CUBEMAP_PASS) c += sun_col * smoothstep(0.9993, 0.9996, s) * 6.0;
	if (d.y > 0.02) {
		vec2 uv = d.xz / (d.y + 0.18) * 0.16;
		float n = texture(noise_tex, uv + TIME * 0.0006).r * 0.6 + texture(noise_tex, uv * 2.7 - TIME * 0.0009).r * 0.4;
		float cl = smoothstep(0.50, 0.72, n) * smoothstep(0.02, 0.22, d.y);
		vec3 cc = mix(mid * 0.9 + 0.08, horizon * 1.15, smoothstep(0.75, 0.45, n) + pow(s, 4.0) * 0.6);
		c = mix(c, cc, cl * 0.75);
		vec3 q = floor(d * 220.0);
		float st = step(0.9975, h3(q)) * smoothstep(0.15, 0.6, d.y) * (1.0 - cl);
		c += st * stars * (0.6 + 0.4 * sin(TIME * 2.0 + h3(q + 3.0) * 40.0));
	}
	COLOR = c;
}
