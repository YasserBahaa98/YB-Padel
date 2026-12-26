shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;
// Timing dial at the contact point: three blades close in at a steady pace. On the thin ring = let go now.
// Outside it = early, inside it = late, always by the same distance per tick, so what you see is what the shot gets.
uniform float t = 20.0;           // ticks until the moment to let go; negative = late
uniform float amount = 1.0;
const float SIZE = 0.125;         // of the screen height, whatever the camera or the distance
const float HOME = 0.36;
const float STEP = 0.028;         // radius per tick
const float FAR = 21.0;           // ticks at which the blades reach the edge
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
	float k = clamp(t, -11.0, FAR), far = max(k, 0.0) / FAR;
	float late = smoothstep(1.6, 3.2, -k);
	float hot = smoothstep(2.4, 1.2, abs(k));                        // perfect is within one tick
	float show = 1.0 - smoothstep(0.80, 1.0, far);
	// blades: 3 arcs with pointed ends that grow into a full circle as they arrive
	float turn = far * 1.9 + 0.52;
	float a = abs(mod(atan(p.y, p.x) + turn, TAU / 3.0) - TAU / 6.0) / (TAU / 6.0);     // 0 mid-blade, 1 between blades
	float fill = mix(1.25, 0.60, smoothstep(0.0, 0.40, far));
	float taper = clamp((fill - a) * 3.0, 0.0, 1.0);
	float R = HOME + STEP * k;
	float w = 0.030 * taper;
	float blade = band(r, R, w, aa) * step(0.001, taper) * show;
	float edge = band(r, R, w + 0.026, aa * 1.5) * step(0.001, taper) * show;
	float home = band(r, HOME, 0.011 + 0.014 * hot, aa);
	float home_edge = band(r, HOME, 0.036, aa * 1.5);
	float glow = hot * exp(-pow((r - HOME) / 0.13, 2.0)) * 0.55;
	vec3 cream = vec3(1.0, 0.93, 0.80), mint = vec3(0.10, 0.92, 0.50), coral = vec3(1.0, 0.17, 0.11), ink = vec3(0.010, 0.004, 0.020);
	vec3 c = mix(mix(mix(cream, vec3(1.0, 0.66, 0.06), smoothstep(10.0, 4.0, k)), mint, hot), coral, late);
	vec3 hc = mix(cream, mint, hot);                                  // the ring itself stays put and pale: the blades have gone past it
	float light = max(blade, home * (0.65 + 0.35 * hot));
	float dark = max(max(edge, home_edge) * 0.62, (1.0 - smoothstep(HOME - 0.04, HOME, r)) * 0.20);
	float al = max(light, dark * (1.0 - light));
	al = max(al, glow);
	ALBEDO = mix(ink, mix(hc, c, max(blade, hot)) * (1.0 + 0.35 * hot), clamp(max(light, glow * 1.6), 0.0, 1.0));
	ALPHA = clamp(al * amount * show, 0.0, 1.0);                      // no dial at all until the blades are on their way
}
