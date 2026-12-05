shader_type spatial;
render_mode unshaded, cull_back;

instance uniform float progress : hint_range(0.0, 1.0) = 0.0;
instance uniform float seed = 0.0;
instance uniform float is_smoke = 0.0;
instance uniform float heat_boost = 1.0;

varying vec3 v_local_pos;
varying vec3 v_world_nrm;

float trig_noise(vec3 p) {
	float n1 = sin(p.x * 2.1 + p.y * 1.7 + seed) * cos(p.z * 2.3 - p.x * 1.4 + seed * 0.7);
	float n2 = sin(p.y * 4.3 - p.z * 3.9 + seed * 1.9) * cos(p.x * 4.1 + p.y * 3.2 - seed * 1.3);
	float n3 = sin((p.x + p.z) * 7.5 - p.y * 6.8 + seed * 2.7);
	return clamp(0.5 + 0.28 * n1 + 0.15 * n2 + 0.07 * n3, 0.0, 1.0);
}

void vertex() {
	vec3 p = VERTEX;
	float boil = sin(p.x * 2.6 + seed + progress * 4.5) * cos(p.y * 2.9 - seed * 0.8 + progress * 3.8)
		+ 0.45 * sin(p.z * 4.8 + progress * 6.0 + seed * 1.7);
	float disp = boil * (0.08 + 0.16 * progress) * (is_smoke > 0.5 ? 1.25 : 1.0);
	VERTEX += NORMAL * disp;
	v_local_pos = VERTEX;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 view_dir = normalize(VIEW);
	vec3 nrm = normalize(NORMAL);
	float rim = pow(clamp(1.0 - abs(dot(nrm, view_dir)), 0.0, 1.0), 1.6);

	vec3 sample_p = v_local_pos * (is_smoke > 0.5 ? 1.35 : 1.65) + vec3(0.0, -progress * 1.8, 0.0);
	float n = trig_noise(sample_p);
	float detail = trig_noise(sample_p * 2.2 + vec3(3.7, -2.1, 1.4));
	float pattern = mix(n, detail, 0.42);

	if (is_smoke < 0.5) {
		// Organic volumetric fireball: white-gold core -> vivid orange -> crimson -> dark char wisps
		float cool = clamp(progress * 1.12 + (1.0 - pattern) * 0.26 - (1.0 - rim) * 0.16, 0.0, 1.0);
		vec3 white_core = vec3(1.85, 1.55, 1.00) * heat_boost;
		vec3 amber = vec3(1.55, 0.58, 0.08) * heat_boost;
		vec3 crimson = vec3(0.95, 0.16, 0.02) * heat_boost;
		vec3 char_edge = vec3(0.12, 0.035, 0.025);

		vec3 col = mix(white_core, amber, smoothstep(0.05, 0.32, cool));
		col = mix(col, crimson, smoothstep(0.30, 0.65, cool));
		col = mix(col, char_edge, smoothstep(0.64, 0.95, cool));

		float erode = smoothstep(progress * 1.12 - 0.16, progress * 1.12 + 0.26, pattern + (1.0 - rim) * 0.35);
		float tail_fade = 1.0 - smoothstep(0.66, 1.0, progress);
		ALBEDO = col;
		ALPHA = clamp(erode * tail_fade * 1.20, 0.0, 1.0);
	} else {
		// Dense dark charcoal billowing smoke with warm internal ember bounce early on
		float fade_in = smoothstep(0.02, 0.14, progress);
		float fade_out = 1.0 - smoothstep(0.50, 1.0, progress);
		float heat_glow = pow(max(1.0 - progress * 1.75, 0.0), 2.0) * smoothstep(0.35, 0.85, pattern);

		vec3 dark_ash = vec3(0.035, 0.032, 0.036);
		vec3 mid_smoke = vec3(0.13, 0.12, 0.125);
		vec3 ember_bounce = vec3(1.25, 0.38, 0.05);

		float top_shade = clamp(v_world_nrm.y * 0.5 + 0.5, 0.0, 1.0);
		vec3 smoke_col = mix(dark_ash, mid_smoke, mix(pattern, top_shade, 0.42));
		smoke_col = mix(smoke_col, ember_bounce, clamp(heat_glow * 0.78, 0.0, 0.85));

		float edge_soft = 1.0 - rim * 0.48;
		float wisp_erode = smoothstep(progress * 0.90 - 0.12, progress * 0.90 + 0.30, pattern + 0.18);
		ALBEDO = smoke_col;
		ALPHA = clamp(fade_in * fade_out * wisp_erode * edge_soft * 0.90, 0.0, 0.92);
	}
}
