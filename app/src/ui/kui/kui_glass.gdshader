shader_type canvas_item;
// KUI V2 frosted glass (Studios V2 / Creative Hub V2): the blurred scene behind
// the panel, a violet tint, rounded corners, a hairline edge and a soft top sheen.
// Colours are set from design tokens by KuiGlass; the defaults here are neutral.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec2 size = vec2(300.0, 200.0);
uniform float radius = 24.0;
uniform vec4 tint : source_color = vec4(0.0, 0.0, 0.0, 0.78);
uniform vec4 edge : source_color = vec4(1.0, 1.0, 1.0, 0.3);
uniform float blur = 3.5;
uniform float sheen = 0.06;

float sd_round(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 p = (UV - 0.5) * size;
	float d = sd_round(p, size * 0.5, radius);
	float inside = 1.0 - smoothstep(-1.0, 0.5, d);
	vec3 bg = textureLod(screen_tex, SCREEN_UV, blur).rgb;
	vec3 c = mix(bg, tint.rgb, tint.a);
	c += vec3(sheen) * (1.0 - UV.y);
	float rim = 1.0 - smoothstep(0.0, 1.5, abs(d + 0.75));
	c = mix(c, edge.rgb, rim * edge.a);
	COLOR = vec4(c, inside);
}
