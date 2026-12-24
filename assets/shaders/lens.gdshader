shader_type spatial;
render_mode unshaded;
// Mirrored aviators: a fake sunset in the lens that slides with the view.
void fragment() {
	vec3 r = reflect(-VIEW, NORMAL);
	float y = r.y * 0.9 + 0.35 + VERTEX.y * 0.0;
	vec3 c = mix(vec3(0.10, 0.02, 0.16), vec3(0.95, 0.30, 0.25), smoothstep(-0.2, 0.45, y));
	c = mix(c, vec3(1.0, 0.78, 0.35), smoothstep(0.45, 0.60, y));
	c = mix(c, vec3(0.16, 0.12, 0.38), smoothstep(0.62, 0.95, y));
	float g = smoothstep(0.03, 0.0, abs(r.x * 0.8 + r.y * 0.6 - 0.55)) + smoothstep(0.012, 0.0, abs(r.x * 0.8 + r.y * 0.6 - 0.47));
	ALBEDO = c * 0.75 + g * 0.5;
}
