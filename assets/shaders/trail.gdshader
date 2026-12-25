shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;      // fog would tint the whole quad, not just the drawn part
// UV.y runs from the ball to the tail: white-hot core first, then the colour of the spin, then nothing.
void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	float core = smoothstep(0.4, 0.0, x) * smoothstep(0.25, 0.0, UV.y);
	float a = COLOR.a * smoothstep(1.0, 0.45, x);
	ALBEDO = mix(COLOR.rgb * 1.4, vec3(1.6), core * 0.4) * a;
	ALPHA = a * 0.95;
}
