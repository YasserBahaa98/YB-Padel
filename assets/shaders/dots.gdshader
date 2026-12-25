shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;
// Dashes along Y, for the line under a ball that has left the cage and its way over the ground.
uniform float len = 1.0;          // metres
uniform float flow = 0.0;         // dashes per second along the line
uniform vec4 col : source_color = vec4(1.0);
uniform float amount = 1.0;
void fragment() {
	float d = fract((1.0 - UV.y) * len / 0.42 - TIME * flow) - 0.5;
	vec2 p = vec2((UV.x - 0.5) * 2.0, d * 2.6);
	float r = length(max(abs(p) - vec2(0.0, 0.7), 0.0));
	float aa = fwidth(r);
	float body = 1.0 - smoothstep(0.55 - aa, 0.55 + aa, r);
	float edge = 1.0 - smoothstep(0.95 - aa, 0.95 + aa, r);
	ALBEDO = mix(vec3(0.01, 0.004, 0.02), col.rgb, body);
	ALPHA = max(body, edge * 0.55) * amount;
}
