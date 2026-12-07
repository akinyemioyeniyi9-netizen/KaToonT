// Shared plush lighting (KAT-004 plush finish): wrapped diffuse for a soft
// terminator, a Charlie-style sheen for fuzz highlights and a mode-tinted rim.
uniform vec4 sheen_color : source_color = vec4(1.0, 0.9, 0.86, 1.0);
uniform float sheen_strength : hint_range(0.0, 2.0) = 0.9;
uniform float sheen_roughness : hint_range(0.1, 1.0) = 0.4;
uniform float wrap : hint_range(0.0, 1.0) = 0.5;

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float w = clamp((ndl + wrap) / (1.0 + wrap), 0.0, 1.0);
	DIFFUSE_LIGHT += w * w * ATTENUATION * LIGHT_COLOR / PI * 1.15;
	vec3 h = normalize(VIEW + LIGHT);
	float ndh = max(dot(NORMAL, h), 0.0);
	float inv_r = 1.0 / sheen_roughness;
	float sin2 = max(1.0 - ndh * ndh, 0.0078125);
	float d = (2.0 + inv_r) * pow(sin2, inv_r * 0.5) / (2.0 * PI);
	float ndv = max(dot(NORMAL, VIEW), 0.001);
	float nl = clamp(ndl, 0.0, 1.0);
	float vis = 1.0 / (4.0 * (nl + ndv - nl * ndv) + 0.001);
	SPECULAR_LIGHT += sheen_color.rgb * sheen_strength * d * vis * nl * ATTENUATION * LIGHT_COLOR;
}
