shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;      // fog would tint the whole quad, not just the drawn part
// Shock ring that opens fast and thins out as it goes. star > 0 adds a short flash of rays for a perfect hit.
uniform float age = 0.0;
uniform float star = 0.0;
uniform vec4 col : source_color = vec4(1.0);
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p), k = 1.0 - age, R = (1.0 - k * k * k) * 0.88, th = 0.015 + 0.10 * k * k;
	float ring = smoothstep(th, 0.0, abs(r - R)) * k * k;
	float early = max(0.0, 1.0 - age * 2.2);
	float rays = smoothstep(0.14 + 0.84 * pow(abs(cos(atan(p.y, p.x) * 2.0)), 14.0), 0.0, r) + smoothstep(0.20, 0.04, r);
	float a = clamp(ring * (1.0 - 0.5 * star) + rays * early * early * star, 0.0, 1.0) * col.a;
	ALBEDO = mix(col.rgb, vec3(1.0), 0.12 + 0.6 * early * early) * a * 1.7;
	ALPHA = a * 0.5;
}
