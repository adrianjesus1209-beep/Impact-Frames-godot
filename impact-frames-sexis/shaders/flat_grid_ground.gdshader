shader_type spatial;
render_mode cull_back;

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Anti-aliased dual-scale world grid on flat plane
	vec2 minor_uv = v_world_pos.xz / 50.0;
	vec2 minor_df = max(fwidth(minor_uv), vec2(0.0005));
	vec2 minor_g = abs(fract(minor_uv - 0.5) - 0.5) / minor_df;
	float minor_line = 1.0 - clamp(min(minor_g.x, minor_g.y), 0.0, 1.0);

	vec2 major_uv = v_world_pos.xz / 250.0;
	vec2 major_df = max(fwidth(major_uv), vec2(0.0005));
	vec2 major_g = abs(fract(major_uv - 0.5) - 0.5) / major_df;
	float major_line = 1.0 - clamp(min(major_g.x, major_g.y), 0.0, 1.0);

	// Subtle sector checkerboard for fast ground-rush cue
	vec2 cell = floor(v_world_pos.xz / 250.0);
	float checker = mod(cell.x + cell.y, 2.0);
	vec3 ground_dark = vec3(0.045, 0.058, 0.088);
	vec3 ground_alt = vec3(0.058, 0.075, 0.112);
	vec3 base = mix(ground_dark, ground_alt, checker);

	// Distance attenuation to prevent horizon moire
	float cam_dist = length(VERTEX);
	float minor_fade = 1.0 - smoothstep(450.0, 1500.0, cam_dist);
	float major_fade = 1.0 - smoothstep(1400.0, 3400.0, cam_dist);

	vec3 minor_col = vec3(0.08, 0.42, 0.56);
	vec3 major_col = vec3(0.18, 0.82, 0.98);

	float arena_r = length(v_world_pos.xz);
	float border_warn = smoothstep(2400.0, 2650.0, arena_r);
	major_col = mix(major_col, vec3(1.0, 0.30, 0.18), border_warn);

	vec3 col = base;
	col = mix(col, minor_col, minor_line * 0.42 * minor_fade);
	col = mix(col, major_col, major_line * 0.85 * major_fade);

	ALBEDO = col;
	ROUGHNESS = 0.85;
	METALLIC = 0.12;
	EMISSION = major_col * major_line * 0.45 * major_fade + vec3(0.55, 0.12, 0.08) * border_warn * 0.35;
}
