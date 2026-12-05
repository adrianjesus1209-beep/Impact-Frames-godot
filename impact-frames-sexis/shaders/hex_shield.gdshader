shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform float damage_ratio : hint_range(0.0, 1.0) = 0.0;
uniform float dome_scale = 14.0;
uniform float base_alpha : hint_range(0.0, 1.0) = 0.78;

float hex_edge_dist(vec2 p) {
	p *= 1.1547005;
	vec2 r = vec2(1.0, 1.7320508);
	vec2 h = r * 0.5;
	vec2 a = mod(p, r) - h;
	vec2 b = mod(p - h, r) - h;
	vec2 gv = dot(a, a) < dot(b, b) ? a : b;
	float x = abs(gv.x);
	float y = abs(gv.y);
	return 0.5 - max(dot(vec2(x, y), normalize(r)), x);
}

vec2 hex_cell_id(vec2 p) {
	p *= 1.1547005;
	vec2 r = vec2(1.0, 1.7320508);
	vec2 h = r * 0.5;
	vec2 a = mod(p, r) - h;
	vec2 b = mod(p - h, r) - h;
	vec2 gv = dot(a, a) < dot(b, b) ? a : b;
	return floor(p - gv + 0.5);
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}

	vec3 nrm = normalize(NORMAL);
	vec3 view_dir = normalize(VIEW);
	float fresnel = clamp(1.0 - abs(dot(nrm, view_dir)), 0.0, 1.0);

	// Hexagonal honeycomb lattice across the curved cup dish
	vec2 grid_uv = p * (dome_scale * 0.55);
	float edge_d = hex_edge_dist(grid_uv);
	float tile_var = hash21(hex_cell_id(grid_uv));
	float hex_grid_line = 1.0 - smoothstep(0.02, 0.075, edge_d);

	// Concentric holographic energy rings like the reference shield
	float outer_rim = smoothstep(0.84, 0.96, r) * (1.0 - smoothstep(0.96, 1.0, r));
	float mid_ring = exp(-pow((r - 0.76) / 0.022, 2.0));
	float inner_ring = exp(-pow((r - 0.36) / 0.018, 2.0));
	float core_dot = exp(-pow(r / 0.09, 2.0));

	vec3 ice_cyan = vec3(0.68, 0.90, 1.0);
	vec3 bright_white = vec3(0.95, 0.98, 1.0);
	vec3 dark_slate = vec3(0.10, 0.14, 0.18);
	vec3 stress_amber = vec3(1.0, 0.36, 0.14);

	// Hex pattern stronger toward outer curved cup wall, transparent glass interior
	float hex_mask = smoothstep(0.18, 0.85, r);
	vec3 col = mix(dark_slate, ice_cyan, tile_var * 0.28 + fresnel * 0.35);
	col = mix(col, bright_white, hex_grid_line * (0.45 + 0.55 * hex_mask));
	col += ice_cyan * (mid_ring * 0.75 + inner_ring * 0.65);
	col += bright_white * (outer_rim * 1.15 + core_dot * 0.55 + pow(fresnel, 2.0) * 0.55);

	// Cracked/stressed amber-crimson shift as the shield takes damage
	float crack_flicker = 0.82 + 0.18 * sin(TIME * 28.0 + tile_var * 12.0);
	col = mix(col, stress_amber * (1.2 + 0.4 * hex_grid_line) * crack_flicker, damage_ratio * 0.72);
	col = mix(col, vec3(1.0), hit_flash * 0.90);

	float interior_a = 0.16 + 0.18 * tile_var * hex_mask;
	float detail_a = hex_grid_line * (0.28 + 0.42 * hex_mask) + mid_ring * 0.42 + inner_ring * 0.35 + core_dot * 0.32;
	float rim_a = outer_rim * 0.92 + pow(fresnel, 2.0) * 0.38;
	float edge_cut = 1.0 - smoothstep(0.96, 1.0, r);
	float alpha = (interior_a + detail_a + rim_a + hit_flash * 0.48) * base_alpha * edge_cut;

	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 0.96);
}
