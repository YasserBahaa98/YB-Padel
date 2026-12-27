shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
// The disc of light behind the ball: let go now. A clean green disc with a sharp edge and a thin bloom, seen through everything and never over the ball itself.
uniform vec3 col : source_color = vec3(0.0, 1.0, 0.16);
uniform float size = 0.30;       // m
uniform float px_min = 16.0;     // never smaller than this on the screen
uniform float ball = 0.085;
const float EDGE = 0.55;
varying float inner;
void vertex() {
	vec4 c = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	float px = -c.z * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float outer = max(size, px_min * px);
	inner = ball / outer;
	MODELVIEW_MATRIX = mat4(vec4(1.0, 0.0, 0.0, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), c);
	VERTEX = vec3((UV * 2.0 - 1.0) * outer, 0.0);
}
void fragment() {
	float r = length(UV * 2.0 - 1.0), w = fwidth(r);
	float a = max((1.0 - smoothstep(EDGE - w, EDGE + w, r)) * 0.85, pow(clamp((1.0 - r) / (1.0 - EDGE), 0.0, 1.0), 2.0) * 0.35);
	a *= smoothstep(inner - w * 1.5, inner, r);
	ALBEDO = col * a;
	ALPHA = a * 0.95;
}
