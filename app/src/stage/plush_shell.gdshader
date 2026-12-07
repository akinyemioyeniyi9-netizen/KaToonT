// One layer of shell fur (KAT-004 plush finish: layered fur shells for a soft
// felt silhouette; 8 shells on Tier A, 4 on Tier B, none on distant views).
// Strands are cells of a grid in UV space, so every shell agrees on where a
// strand is even while the skinned mesh moves; each strand thins towards its tip and droops a little.
shader_type spatial;
render_mode cull_back, depth_draw_opaque, alpha_to_coverage;

uniform vec4 albedo : source_color = vec4(1.0, 0.42, 0.35, 1.0);
uniform sampler2D ao_map : hint_default_white, filter_linear_mipmap;
uniform float ao_strength : hint_range(0.0, 1.0) = 0.0;
uniform float shell_t : hint_range(0.0, 1.0) = 0.5;
uniform float fur_length = 0.014;  // short plush pile, like minky fabric
uniform float density = 1400.0;  // strands per UV unit
uniform float droop = 0.35;
uniform vec4 rim_color : source_color = vec4(0.62, 0.48, 1.0, 1.0);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.22;

#include "res://src/stage/plush.gdshaderinc"

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453123);
}

void vertex() {
	VERTEX += NORMAL * fur_length * shell_t;
	VERTEX.y -= droop * fur_length * shell_t * shell_t;
}

void fragment() {
	vec2 p = UV * density;
	vec2 cell = floor(p);
	vec2 c = hash2(cell) * 0.6 + 0.2;
	float dist = length(fract(p) - c);
	float radius = 0.5 * (1.0 - shell_t * 0.8);
	// Soft strand edge: coverage ramps over about one pixel of the strand's
	// own size, so a fine pile reads as felt instead of aliased speckle, and
	// fades out as strands get smaller than a pixel.
	float px = max(length(fwidth(p)), 0.0001);  // strand-grid cells per pixel
	float edge = clamp(px * 0.75, 0.04, 0.5);
	float cover = 1.0 - smoothstep(radius - edge, radius + edge, dist);
	ALPHA = cover;
	float ao = mix(1.0, texture(ao_map, UV).r, ao_strength);
	ALBEDO = albedo.rgb * mix(0.86, 1.06, shell_t) * mix(0.8, 1.0, ao);
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	EMISSION = rim_color.rgb * rim_strength * fres * shell_t * ao;
}
