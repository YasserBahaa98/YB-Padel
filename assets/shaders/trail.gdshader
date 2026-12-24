shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;      // fog would tint the whole quad, not just the drawn part
// UV.y runs from the ball to the tail: white-hot core first, then the colour of the spin, then nothing.
void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	float core = smoothstep(0.5, 0.0, x) * smoothstep(0.6, 0.0, UV.y);
	float a = COLOR.a * smoothstep(1.0, 0.1, x);
	ALBEDO = mix(COLOR.rgb * 1.5, vec3(2.0), core * 0.65) * a;
	ALPHA = a * 0.55;
}
