shader_type spatial;
// Felt with a real seam, so spin shows. Partly self-lit: the ball has to win against every court, sky and shadow.
uniform vec3 felt : source_color = vec3(0.80, 0.98, 0.13);
uniform vec3 seam : source_color = vec3(0.98, 1.0, 0.90);
varying vec3 op;
void vertex() { op = VERTEX; }
void fragment() {
	vec3 p = normalize(op);
	float f = p.x * p.x - p.y * p.y - p.z;
	float d = abs(f) / length(vec3(2.0 * p.x, 2.0 * p.y, 1.0));
	float w = fwidth(d) * 0.8 + 0.003;
	float line = 1.0 - smoothstep(0.055 - w, 0.055 + w, d);
	float groove = smoothstep(0.17, 0.05, d) * (1.0 - line);
	float fuzz = 0.5 + 0.5 * sin(p.x * 61.0 + sin(p.y * 47.0) * 2.0) * sin(p.y * 53.0 + sin(p.z * 59.0) * 2.0);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 c = mix(felt * (1.0 - 0.16 * fuzz) * (1.0 - 0.28 * groove), seam, line);
	ALBEDO = c;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	EMISSION = c * (0.42 + 0.35 * rim);
}
