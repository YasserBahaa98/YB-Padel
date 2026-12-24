shader_type spatial;
render_mode unshaded, world_vertex_coords, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Contact shadow: hangs on a bone, always lies flat on the floor below it, and spreads and fades as the bone lifts.
varying float lift;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float r = length(MODEL_MATRIX[0].xyz);
	lift = clamp((o.y - length(MODEL_MATRIX[1].xyz)) * 1.3, 0.0, 1.0);      // the node's y scale is the bone's height at rest
	vec2 q = (UV * 2.0 - 1.0) * r * (1.0 + lift * 0.6);
	VERTEX = vec3(o.x + q.x, 0.006, o.z + q.y);
}
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	ALBEDO = vec3(0.0);
	ALPHA = smoothstep(1.0, 0.1, r) * 0.78 * (1.0 - lift) * (1.0 - lift);
}
