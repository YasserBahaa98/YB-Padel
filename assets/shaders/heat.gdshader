shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Tutorial and shot lab: where to land a kick smash. The colour is the quality a perfect hit keeps, dark is where even that one wins nothing.
// The same sums as MatchSim.kick_keeps(); the drill_kick picture test compares the two.
uniform vec2 from;             // m from the net, m to the right of the middle
uniform vec4 home;             // MatchSim.kick_zone, straight ...
uniform vec4 over;             // ... and for the side
uniform vec2 edges[6];         // MatchSim.kick_edges
uniform vec2 need;             // quality for home over everybody, and for over the side
uniform vec2 reach;            // the shortest and the deepest it can be aimed
uniform vec2 loss;             // T.ZONE_LOSS, T.ZONE_DEEP
uniform vec2 wide;             // T.ZONE_WIDE
vec3 ramp(float q) {
	vec3 c = mix(vec3(0.70, 0.04, 0.06), vec3(1.0, 0.22, 0.04), smoothstep(0.70, 0.80, q));
	c = mix(c, vec3(1.0, 0.62, 0.04), smoothstep(0.80, 0.88, q));
	c = mix(c, vec3(0.95, 0.95, 0.08), smoothstep(0.88, 0.93, q));
	c = mix(c, vec3(0.35, 0.95, 0.15), smoothstep(0.93, 0.97, q));
	return mix(c, vec3(0.02, 0.85, 0.28), smoothstep(0.97, 1.0, q));
}
// 1 between the two edges, soft over a few centimetres
float lane(int i, float x, float d) {
	float a = edges[i].x + edges[i].y * d, b = edges[i + 1].x + edges[i + 1].y * d;
	return smoothstep(-0.06, 0.06, x - a) * smoothstep(-0.06, 0.06, b - x);
}
void fragment() {
	float x = UV.x * 10.0 - 5.0, deep = (1.0 - UV.y) * 10.0, d = min(deep, reach.y);
	float line = abs(mix(from.y, x, (from.x + 10.0) / (from.x + d)));
	float h = d > home.z ? loss.y * min(1.0, (d - home.z) / (home.w - home.z)) : loss.x * max(0.0, (home.y - d) / (home.y - home.x));
	float s = loss.x * max(0.0, max((over.y - d) / (over.y - over.x), (d - over.z) / (over.w - over.z)));
	float q = 1.0 - mix(h, s, smoothstep(wide.x, wide.y, line));
	float win = lane(2, x, d - 7.0) * smoothstep(-0.004, 0.004, q - need.x);
	win = max(win, max(lane(0, x, d - 7.0), lane(4, x, d - 7.0)) * smoothstep(-0.004, 0.004, q - need.y));
	win *= smoothstep(-0.05, 0.05, deep - reach.x) * smoothstep(0.05, -0.05, deep - reach.y - 0.15);
	vec3 c = mix(mix(ramp(q), vec3(0.10, 0.08, 0.22), 0.8), ramp(q), win);
	ALBEDO = pow(c, vec3(2.2));      // picked as seen on the screen
	ALPHA = 0.74;
}
