shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;
// Timing ring at the contact point: the outer ring closes on the inner one at the perfect moment to release.
uniform float t = 1.0;            // 1 far, 0 = release now, <0 late
uniform float amount = 1.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	float r = length(UV - 0.5) * 2.0, w = fwidth(r) * 1.3;
	float inner = 1.0 - smoothstep(0.030, 0.030 + w, abs(r - 0.26));
	float R = 0.26 + clamp(t, 0.0, 1.0) * 0.70;
	float outer = 1.0 - smoothstep(0.022, 0.022 + w, abs(r - R));
	float hot = smoothstep(0.16, 0.05, abs(t));
	vec3 c = mix(vec3(1.0, 1.0, 1.0), vec3(0.35, 1.0, 0.45), hot);
	if (t < -0.12) c = vec3(1.0, 0.35, 0.25);
	ALBEDO = c * (1.0 + hot);
	ALPHA = clamp((inner * 0.75 + outer + hot * (1.0 - smoothstep(0.0, 0.26, r)) * 0.5) * amount, 0.0, 1.0);
}
