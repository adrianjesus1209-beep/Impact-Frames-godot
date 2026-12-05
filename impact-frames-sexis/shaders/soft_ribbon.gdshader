shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;

uniform float hdr_boost = 1.28;
uniform float core_sharpness = 6.5;
uniform float halo_softness = 2.3;
uniform float halo_alpha = 0.42;
uniform vec3 core_tint : source_color = vec3(0.72, 0.90, 1.0);
uniform float pulse_speed = 22.0;
uniform float pulse_freq = 18.0;

void fragment() {
	float across = clamp(sin(UV.x * 3.14159265), 0.0, 1.0);
	float flow = 0.86 + 0.14 * sin(UV.y * pulse_freq - TIME * pulse_speed);
	float head_boost = smoothstep(0.76, 1.0, UV.y);

	float core = pow(across, core_sharpness) * (flow + 0.25 * head_boost);
	float halo = pow(across, halo_softness) * halo_alpha * (0.90 + 0.10 * flow);
	vec3 col = mix(COLOR.rgb, core_tint, clamp(core * 1.05, 0.0, 1.0));
	ALBEDO = col * hdr_boost;
	ALPHA = COLOR.a * clamp(core + halo, 0.0, 1.0);
}
