// Toon-PBR lighting shared by everything that should read as "cartoon": a soft two-step diffuse ramp with a warm
// terminator, a crisp highlight, and a rim that only appears on the lit side.
uniform float band_soft = 0.10;
uniform float wrap_amt = 0.28;
uniform float rim_amt = 0.55;
uniform vec3 sss_tint : source_color = vec3(1.0, 0.45, 0.30);
uniform float sss_amt = 0.25;

void toon_light(vec3 n, vec3 l, vec3 v, float att, vec3 col, float rough, float spec_amt, bool dirl, inout vec3 diff, inout vec3 spec) {
	if (att <= 0.0) return;                    // out of its cone or in the shade: nothing to add
	float ndl = dot(n, l);
	float wrap = dirl ? 0.05 : wrap_amt;       // the sun's own shadow starts at the terminator, so the ramp has to end before it
	float s = clamp((ndl + wrap) / (1.0 + wrap), 0.0, 1.0);
	float hi = smoothstep(0.34 - band_soft, 0.34 + band_soft, s);
	float mid = smoothstep(0.06, 0.06 + band_soft * 1.6, s);
	float ramp = mid * 0.42 + hi * 0.40 + s * 0.18;
	float fall = att;
	vec3 edge = sss_tint * sss_amt * mid * (1.0 - hi);
	diff += (vec3(ramp) + edge) * fall * col / PI;
	vec3 h = normalize(l + v);
	float ndh = max(dot(n, h), 0.0);
	float a = mix(0.02, 0.9, rough * rough);
	float g = exp2(log2(ndh + 1e-5) * 2.0 / (a * a + 0.001));
	float crisp = mix(smoothstep(0.35, 0.65, g), g, clamp(rough * 1.3, 0.0, 1.0));
	spec += crisp * spec_amt * (1.0 - rough * 0.92) * hi * fall * col * 0.34;
	float fr = 1.0 - max(dot(n, v), 0.0);
	fr = fr * fr * fr * sqrt(fr);
	spec += smoothstep(0.35, 0.75, fr) * rim_amt * clamp(ndl * 0.6 + 0.4, 0.0, 1.0) * att * col * 0.16;
}
