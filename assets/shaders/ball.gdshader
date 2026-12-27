shader_type spatial;
// Felt with a real seam, so spin shows. Partly self-lit: the ball has to win against every court, sky and shadow.
// `tint` takes the place of the felt while the ball means something to you. Never brighter than the glow threshold, so nothing smears around it.
uniform vec3 felt : source_color = vec3(0.80, 0.98, 0.13);
uniform vec3 seam : source_color = vec3(0.98, 1.0, 0.90);
uniform vec3 tint : source_color = vec3(1.0, 0.40, 0.02);
uniform vec3 now : source_color = vec3(0.0, 0.92, 0.22);
uniform float tone = 0.0;
uniform float fill = 0.0;           // how high `now` stands in it: no in-between colours, they would look like the plain felt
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
	float up = NORMAL.y;
	float edge = fwidth(up) + 0.02;
	vec3 sign_ = mix(tint, now, smoothstep(-edge, edge, mix(-1.1, 1.1, fill) - up));
	vec3 c = mix(mix(felt, sign_, tone) * (1.0 - 0.16 * fuzz * (1.0 - tone)) * (1.0 - 0.28 * groove), seam, line * (1.0 - 0.55 * tone));
	ALBEDO = c * (1.0 - 0.92 * tone);
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	EMISSION = c * mix(0.42 + 0.35 * rim, 0.62 + 0.12 * rim, tone);      // coloured, it is lit from inside: the same colour in sun and shade
}
