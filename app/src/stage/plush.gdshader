// Kato plush body (KAT-004 plush finish, KAT-003 s5.1). The colour is the
// child's choice; baked AO from the Blender pipeline grounds the folds; a
// procedural fuzz normal and sheen read as felt. Shell fur is added by
// plush_shell.gdshader passes chained after this one.
shader_type spatial;
render_mode cull_back;

uniform vec4 albedo : source_color = vec4(1.0, 0.42, 0.35, 1.0);
uniform sampler2D ao_map : hint_default_white, filter_linear_mipmap;
uniform float ao_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec4 rim_color : source_color = vec4(0.62, 0.48, 1.0, 1.0);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.22;
uniform float fuzz_scale = 700.0;  // cells per UV unit
uniform float fuzz_strength : hint_range(0.0, 1.0) = 0.35;

#include "res://src/stage/plush.gdshaderinc"

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void fragment() {
	float ao = mix(1.0, texture(ao_map, UV).r, ao_strength);
	// UV space, so the pattern stays put while the skinned mesh moves.
	vec3 p = vec3(UV * fuzz_scale, 0.5);
	float n1 = vnoise(p);
	float n2 = vnoise(p + vec3(31.4, 7.1, 3.3));
	ALBEDO = albedo.rgb * mix(0.94, 1.03, n1) * mix(0.8, 1.0, ao);
	NORMAL_MAP = normalize(vec3((n1 - 0.5) * fuzz_strength, (n2 - 0.5) * fuzz_strength, 1.0)) * 0.5 + 0.5;
	ROUGHNESS = 0.85;
	SPECULAR = 0.15;
	AO = ao;
	AO_LIGHT_AFFECT = 0.4;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = rim_color.rgb * rim_strength * fres * ao + sheen_color.rgb * albedo.rgb * 0.06 * fres;
}
