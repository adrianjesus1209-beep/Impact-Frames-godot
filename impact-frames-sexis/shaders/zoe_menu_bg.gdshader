shader_type canvas_item;

uniform vec4 col_top : source_color = vec4(0.012, 0.082, 0.098, 1.0);
uniform vec4 col_mid : source_color = vec4(0.030, 0.165, 0.180, 1.0);
uniform vec4 col_edge : source_color = vec4(0.006, 0.036, 0.048, 1.0);
uniform vec4 dot_color : source_color = vec4(0.28, 0.92, 0.96, 1.0);

void fragment() {
	vec2 uv = UV;
	float rad = length((uv - vec2(0.58, 0.48)) * vec2(1.15, 1.0));
	vec3 base = mix(col_mid.rgb, col_top.rgb, smoothstep(0.10, 0.72, rad));
	base = mix(base, col_edge.rgb, smoothstep(0.58, 1.18, rad));

	// Fine horizontal CRT scanlines
	float scan = 0.90 + 0.10 * sin(FRAGCOORD.y * 1.9);
	base *= scan;

	// Subtle slow vertical scan shimmer
	float shimmer = 0.022 * sin(uv.y * 6.0 - TIME * 1.15);
	base += vec3(0.0, shimmer * 0.85, shimmer);

	// Glowing cyan dot-matrix grid points
	vec2 cell = mod(FRAGCOORD.xy, 34.0) - vec2(17.0);
	float dot_dist = length(cell);
	float dot_mask = 1.0 - smoothstep(0.8, 2.2, dot_dist);
	float dot_pulse = 0.55 + 0.45 * sin(TIME * 1.8 + floor(FRAGCOORD.x / 34.0) * 0.4 + floor(FRAGCOORD.y / 34.0) * 0.3);
	base += dot_color.rgb * dot_mask * 0.19 * dot_pulse;

	COLOR = vec4(base, 1.0);
}
