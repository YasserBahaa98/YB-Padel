shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform vec3 haze : source_color = vec3(0.90, 0.52, 0.42);
uniform vec3 wall : source_color = vec3(0.36, 0.22, 0.25);
uniform float night = 0.4;
uniform bool pyramid = false;
varying vec3 wp; varying vec3 wn; varying float sd; varying vec2 luv;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	vec3 lp = VERTEX * vec3(length(MODEL_MATRIX[0]), length(MODEL_MATRIX[1]), length(MODEL_MATRIX[2]));
	luv = abs(NORMAL.x) > 0.5 ? lp.zy : lp.xy;
	luv.y = -(length(MODEL_MATRIX[1]) * 0.5 - lp.y);
	sd = INSTANCE_CUSTOM.x;
}
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	float d = distance(wp, CAMERA_POSITION_WORLD);
	if (pyramid) {
		vec3 n = normalize(cross(dFdx(wp), dFdy(wp)));
		n *= sign(dot(n, CAMERA_POSITION_WORLD - wp));
		float sun = smoothstep(-0.5, 0.5, dot(n, normalize(vec3(0.85, 0.2, 0.3))));
		float course = 0.5 + 0.5 * sin(wp.y * 1.3);
		vec3 c = mix(mix(wall, haze, 0.40), mix(wall, haze, 0.76), sun) * (1.0 - 0.04 * course);
		ALBEDO = mix(c, haze, smoothstep(70.0, -40.0, wp.y) * 0.6);
	} else {
		vec2 uv = luv;
		vec2 g = uv / vec2(3.0, 3.4);
		vec2 f = fract(g);
		vec2 w = min(fwidth(g), vec2(0.4)), e = smoothstep(vec2(0.25, 0.30) - w, vec2(0.25, 0.30) + w, f) * smoothstep(vec2(0.72, 0.75) + w, vec2(0.72, 0.75) - w, f);
		float win = e.x * e.y;
		float r = h2(floor(g) + sd * 91.0);
		float lit = step(1.0 - 0.45 * night - 0.08, r);
		vec3 c = wall * (0.55 + 0.5 * sd) * (0.75 + 0.45 * max(0.0, dot(wn, normalize(vec3(0.6, 0.3, 0.5)))));
		if (wn.y > 0.5) { c *= 1.25; win = 0.0; }
		float fadew = 1.0 - smoothstep(160.0, 420.0, d);
		c = mix(c, c * 0.55, win * fadew);
		c += win * lit * mix(vec3(1.0, 0.62, 0.25), vec3(1.0, 0.85, 0.6), h2(floor(g) + 7.0)) * (0.5 + 0.45 * night) * (0.45 + 0.55 * h2(floor(g) + sd * 37.0)) * (0.35 + 0.65 * fadew);
		c = mix(c, haze, clamp(1.0 - exp(-d * 0.0042), 0.0, 0.93) * (0.75 + 0.25 * smoothstep(40.0, -60.0, wp.y)));
		ALBEDO = c;
	}
}
