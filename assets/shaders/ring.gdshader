shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;
// Timing dial at the contact point: three blades turn and close onto the thin ring; let go when they lock together.
uniform float t = 1.0;            // 1 far, 0 = release now, <0 late
uniform float amount = 1.0;
const float SIZE = 0.125;         // of the screen height, whatever the camera or the distance
const float HOME = 0.30;
void vertex() {
	vec3 at = (VIEW_MATRIX * MODEL_MATRIX[3]).xyz;
	VERTEX.xy *= SIZE * 2.0 * -at.z / abs(PROJECTION_MATRIX[1][1]);
	MODELVIEW_MATRIX = mat4(vec4(1, 0, 0, 0), vec4(0, 1, 0, 0), vec4(0, 0, 1, 0), vec4(at, 1.0));
}
float band(float r, float at, float half_w, float aa) {
	return 1.0 - smoothstep(half_w - aa, half_w + aa, abs(r - at));
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p), aa = fwidth(r);
	float far = clamp(t, 0.0, 1.0), late = smoothstep(0.03, 0.12, -t);
	float hot = smoothstep(0.13, 0.04, abs(t));
	// blades: 3 arcs with pointed ends that grow into a full circle as they arrive
	float turn = far * 1.9 + 0.52;
	float a = abs(mod(atan(p.y, p.x) + turn, TAU / 3.0) - TAU / 6.0) / (TAU / 6.0);     // 0 mid-blade, 1 between blades
	float fill = mix(1.25, 0.60, smoothstep(0.0, 0.30, far));
	float taper = clamp((fill - a) * 3.0, 0.0, 1.0);
	float R = HOME + 0.60 * pow(far, 0.9) - 0.09 * late;
	float w = mix(0.046, 0.034, far) * taper;
	float blade = band(r, R, w, aa) * step(0.001, taper) * (1.0 - smoothstep(0.75, 1.0, far));
	float edge = band(r, R, w + 0.028, aa * 1.5) * step(0.001, taper) * (1.0 - smoothstep(0.75, 1.0, far));
	float home = band(r, HOME, 0.012 + 0.016 * hot, aa);
	float home_edge = band(r, HOME, 0.040, aa * 1.5);
	float dot_ = 1.0 - smoothstep(0.030 - aa, 0.030 + aa, r);
	float glow = hot * exp(-pow((r - HOME) / 0.13, 2.0)) * 0.55;
	vec3 cream = vec3(1.0, 0.93, 0.80), mint = vec3(0.10, 0.92, 0.50), coral = vec3(1.0, 0.17, 0.11), ink = vec3(0.010, 0.004, 0.020);
	vec3 c = mix(mix(mix(cream, vec3(1.0, 0.66, 0.06), smoothstep(0.42, 0.16, far)), mint, hot), coral, late);
	float light = max(max(blade, home * (0.65 + 0.35 * hot)), dot_ * 0.8);
	float dark = max(max(edge, home_edge) * 0.62, (1.0 - smoothstep(HOME - 0.04, HOME, r)) * 0.20);
	float al = max(light, dark * (1.0 - light));
	al = max(al, glow);
	ALBEDO = mix(ink, c * (1.0 + 0.35 * hot), clamp(max(light, glow * 1.6), 0.0, 1.0));
	ALPHA = clamp(al * amount, 0.0, 1.0);
}
