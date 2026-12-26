shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
// Light around the ball (time to let go) or the racket (how loaded). Never thinner than a few pixels, so it reads from the far baseline.
uniform float r = 0.08;           // m, what it surrounds stays clear; 0 is a plain soft glow, for the racket
uniform vec4 col : source_color = vec4(1.0);
uniform float amount = 1.0;
varying float inner;
void vertex() {
	vec4 c = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	float px = -c.z * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float core = max(r, 5.0 * px);
	float outer = r > 0.0 ? core * 1.9 + 9.0 * px : 0.42;
	inner = core / outer;
	MODELVIEW_MATRIX = mat4(vec4(1.0, 0.0, 0.0, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), c);
	VERTEX = vec3((UV * 2.0 - 1.0) * outer, 0.0);
}
void fragment() {
	if (r <= 0.0) {
		ALBEDO = col.rgb;
		ALPHA = pow(max(1.0 - length(UV * 2.0 - 1.0), 0.0), 1.6) * amount;
	} else {
	float d = length(UV * 2.0 - 1.0), aa = fwidth(d);
	float u = clamp((d - inner) / (1.0 - inner), 0.0, 1.0);
	float soft = pow(1.0 - u, 2.0) * 0.75;
	float rim = 1.0 - smoothstep(0.10, 0.10 + aa * 2.0 + 0.10, abs(u - 0.14));
	ALBEDO = col.rgb * (1.0 + 0.4 * rim);
	ALPHA = clamp(max(soft, rim) * smoothstep(inner - aa * 2.0 - 0.02, inner, d) * amount * col.a, 0.0, 1.0);
	}
}
