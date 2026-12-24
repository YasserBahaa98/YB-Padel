shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	ALBEDO = COLOR.rgb * (0.7 + 1.6 * smoothstep(0.7, 0.0, x));
	ALPHA = COLOR.a * smoothstep(1.0, 0.35, x);
}
