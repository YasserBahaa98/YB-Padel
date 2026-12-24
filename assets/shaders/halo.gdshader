shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Soft dark edge around the ball, never thinner than a few pixels: keeps it readable on a bright sky, lines and windows.
const float R = 0.075;
varying float edge;
void vertex() {
	vec4 c = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	float px = -c.z * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float outer = max(R * 1.7, R + 5.0 * px);
	edge = R / outer;
	MODELVIEW_MATRIX = mat4(vec4(1.0, 0.0, 0.0, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), c);
	VERTEX = vec3((UV * 2.0 - 1.0) * outer, 0.0);
}
void fragment() {
	ALBEDO = vec3(0.03, 0.01, 0.05);
	ALPHA = smoothstep(1.0, edge * 0.9, length(UV * 2.0 - 1.0)) * 0.62;
}
