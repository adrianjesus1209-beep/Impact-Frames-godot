shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float spin_dir = 1.0;
uniform float scroll_speed = 6.0;
uniform vec4 wind_color : source_color = vec4(0.82, 0.96, 1.0, 1.0);
uniform vec4 accent_color : source_color = vec4(0.32, 0.88, 1.0, 1.0);

void fragment() {
	if (intensity <= 0.005) {
		ALBEDO = vec3(0.0);
		ALPHA = 0.0;
	} else {
		float u = UV.x;
		float v = UV.y;

		// Helical supersonic air-drill ribbons twisting around the hull and streaming aft
		float angle = u * 6.2831853;
		float t = TIME * scroll_speed;
		float helix_a = sin(angle * 5.0 - spin_dir * t * 1.45 - v * 22.0);
		float helix_b = cos(angle * 9.0 - spin_dir * t * 2.15 - v * 34.0);
		float streaks = smoothstep(0.18, 0.95, helix_a * 0.62 + helix_b * 0.45);

		// Sharp shock condensation wave near the nose/leading rim
		float nose_ring = smoothstep(0.0, 0.16, v) * (1.0 - smoothstep(0.18, 0.56, v));
		float env_fade = smoothstep(0.0, 0.10, v) * (1.0 - smoothstep(0.42, 1.0, v));

		float fresnel = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 1.5);
		float body_glow = (streaks * 0.72 + nose_ring * 0.85 + 0.14) * env_fade;
		float energy = body_glow * (0.45 + 1.15 * fresnel) * intensity;

		vec3 col = mix(accent_color.rgb, wind_color.rgb, clamp(nose_ring * 0.85 + streaks * 0.45, 0.0, 1.0));
		ALBEDO = col * (1.15 + 0.55 * intensity);
		ALPHA = clamp(energy, 0.0, 0.92);
	}
}
