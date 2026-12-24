shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 hit[4];              // xyz = impact, w = seconds since
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	float f = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 4.0);
	vec2 e = min(UV, 1.0 - UV);
	float edge = 1.0 - smoothstep(0.004, 0.012, min(e.x, e.y));
	vec3 vw = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	float sl = fract(UV.x * 0.9 + UV.y * 0.6 + (vw.x + vw.z) * 0.7);      // slides as the camera moves
	float streak = (smoothstep(0.30, 0.34, sl) * smoothstep(0.52, 0.48, sl) + smoothstep(0.58, 0.60, sl) * smoothstep(0.66, 0.64, sl)) * (0.004 + 0.018 * f);
	float r = 0.0;
	for (int i = 0; i < 4; i++) {
		float d = distance(wp, hit[i].xyz), t = hit[i].w;
		if (t < 0.7) {
			r += (1.0 - smoothstep(0.0, 0.10, abs(d - t * 5.0))) * (1.0 - t / 0.7) * 0.55;
			r += (1.0 - smoothstep(0.0, 0.28, d)) * (1.0 - t / 0.7) * 0.5;
		}
	}
	ALBEDO = mix(vec3(0.10, 0.17, 0.19), vec3(0.55, 0.75, 0.80), clamp(streak * 8.0, 0.0, 1.0));
	EMISSION = vec3(0.55, 0.9, 1.0) * r;
	ROUGHNESS = 0.04;
	SPECULAR = 0.5;
	EMISSION += vec3(0.25, 0.5, 0.5) * edge;
	ALPHA = clamp(0.04 + f * 0.34 + edge * 0.45 + streak + r * 0.5, 0.0, 0.85);
}
