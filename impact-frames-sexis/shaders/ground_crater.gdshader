shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never;

uniform sampler2D crater_atlas : filter_linear_mipmap;

instance uniform float progress : hint_range(0.0, 1.0) = 0.0;
instance uniform float seed = 0.0;
instance uniform float heat_strength = 1.0;
instance uniform float style_id = 0.0;

void fragment() {
	float s = clamp(floor(style_id + 0.5), 0.0, 3.0);
	vec2 tile = vec2(mod(s, 2.0), floor(s * 0.5));
	vec4 tex = texture(crater_atlas, (UV * 0.90 + vec2(0.05) + tile) * 0.5);

	float h = clamp(1.0 - progress * 1.12, 0.0, 1.0);
	float heat = h * h * heat_strength;
	vec3 base_col = vec3(tex.r * 0.36, tex.r * 0.34, tex.r * (0.32 + 0.10 * tex.b));
	vec3 hot_magma = vec3(2.15, 0.72, 0.12);
	vec3 deep_ember = vec3(0.85, 0.14, 0.02);
	vec3 ember_col = mix(deep_ember, hot_magma, clamp(heat * (0.42 + 0.68 * tex.g), 0.0, 1.0));

	float life_fade = 1.0 - smoothstep(0.75, 1.0, progress);
	ALBEDO = base_col + ember_col * (tex.g * heat * 0.88);
	ALPHA = clamp((tex.a + tex.g * heat * 0.25) * life_fade, 0.0, 0.98);
}
