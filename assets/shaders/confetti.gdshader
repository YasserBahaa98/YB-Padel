shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Paper chips that tumble, each around its own axis, and flash as they turn.
varying vec3 tint;
float h(float n) { return fract(sin(n * 78.233) * 43758.5453); }
void vertex() {
	float id = float(INSTANCE_ID);
	vec3 c[5] = vec3[](vec3(1.0, 0.08, 0.16), vec3(1.0, 0.58, 0.03), vec3(0.08, 0.72, 0.26), vec3(0.05, 0.36, 1.0), vec3(0.72, 0.10, 1.0));
	float a = TIME * mix(5.0, 13.0, h(id)) + id;
	vec3 u = normalize(vec3(h(id + 0.3), h(id + 0.6), h(id + 0.9)) - 0.5 + 0.001);
	mat3 r = mat3(u * u.x, u * u.y, u * u.z) * (1.0 - cos(a)) + mat3(vec3(cos(a), sin(a) * u.z, -sin(a) * u.y), vec3(-sin(a) * u.z, cos(a), sin(a) * u.x), vec3(sin(a) * u.y, -sin(a) * u.x, cos(a)));
	VERTEX = r * VERTEX;
	tint = c[INSTANCE_ID % 5] * mix(0.55, 1.35, abs((r * vec3(0.0, 0.0, 1.0)).y));
}
void fragment() { ALBEDO = tint; }
