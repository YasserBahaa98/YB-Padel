shader_type spatial;
#include "toon.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float spec_amt = 1.0;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec3 flash_col : source_color = vec3(1.0, 0.85, 0.4);

void fragment() {
	vec3 orm = texture(orm_tex, UV).rgb;
	ALBEDO = texture(albedo_tex, UV).rgb;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 0.9;
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = orm.g;
	SPECULAR = 0.45;
	float fr = 1.0 - max(dot(NORMAL, VIEW), 0.0);
	fr = fr * fr * fr;
	EMISSION = ALBEDO * fr * 0.10 + flash_col * flash * (0.25 + fr);
}

void light() {
	toon_light(NORMAL, LIGHT, VIEW, ATTENUATION, LIGHT_COLOR, ROUGHNESS, spec_amt, LIGHT_IS_DIRECTIONAL, DIFFUSE_LIGHT, SPECULAR_LIGHT);
}
