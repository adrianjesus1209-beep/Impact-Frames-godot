shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;

uniform vec4 core_color : source_color = vec4(0.95, 0.99, 1.0, 1.0);
uniform vec4 outer_color : source_color = vec4(0.10, 0.85, 1.0, 1.0);
uniform float energy_intensity = 5.5;
uniform float scroll_speed = 9.0;
uniform float pulse_freq = 18.0;
uniform float alpha_scale = 1.0;
uniform float edge_softness = 2.6;
uniform float smoothness : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float v_scroll = UV.y * 8.0 - TIME * scroll_speed;
	float u_spiral = UV.x * 6.283185 * 3.0 + UV.y * 16.0 - TIME * scroll_speed * 1.4;
	float plasma = 0.55 + 0.45 * sin(v_scroll + sin(u_spiral) * 1.2);
	float ripple = 0.75 + 0.25 * sin(TIME * pulse_freq + UV.y * 12.0);
	float plasma_calm = mix(plasma, 1.0, smoothness);
	float ripple_calm = mix(ripple, 1.0, smoothness);

	float view_dot = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float fresnel = 1.0 - view_dot;
	float center_mask = pow(clamp(1.0 - fresnel, 0.0, 1.0), mix(1.4, 1.05, smoothness));
	float edge_fade = pow(clamp(view_dot, 0.0, 1.0), mix(edge_softness, max(edge_softness * 0.55, 0.85), smoothness));

	vec3 col = mix(outer_color.rgb, core_color.rgb, clamp(center_mask * 0.85 + plasma_calm * 0.25, 0.0, 1.0));
	float alpha = clamp((0.35 + 0.65 * plasma_calm) * ripple_calm * alpha_scale * edge_fade, 0.0, 1.0);

	ALBEDO = col * energy_intensity;
	ALPHA = alpha;
}
