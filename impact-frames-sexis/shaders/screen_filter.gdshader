shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear;

// Filter tuning uniforms
uniform float vignette_intensity : hint_range(0.0, 1.0) = 0.22;
uniform float vignette_roundness : hint_range(0.5, 2.0) = 0.90;
uniform float chromatic_aberration : hint_range(0.0, 0.015) = 0.0032;
uniform float scanline_density : hint_range(200.0, 1200.0) = 540.0;
uniform float scanline_strength : hint_range(0.0, 0.15) = 0.038;
uniform float contrast : hint_range(0.8, 1.4) = 1.09;
uniform float saturation : hint_range(0.8, 1.5) = 1.12;
uniform float brightness : hint_range(0.8, 1.2) = 1.01;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 centered = uv - vec2(0.5);
	vec2 aspect = vec2(SCREEN_PIXEL_SIZE.y / max(SCREEN_PIXEL_SIZE.x, 0.0001), 1.0);
	vec2 dist_vec = centered * aspect;
	float dist_sq = dot(dist_vec, dist_vec);
	float dist = sqrt(dist_sq);

	// 1. Subtle optical chromatic aberration (1-tap fast path when disabled)
	vec3 color;
	if (chromatic_aberration <= 0.0005) {
		color = texture(screen_texture, uv).rgb;
	} else {
		vec2 ca_dir = dist > 0.001 ? (dist_vec / dist) : vec2(0.0);
		vec2 ca_offset = ca_dir * (dist_sq * chromatic_aberration);
		vec2 uv_r = clamp(uv + ca_offset, vec2(0.001), vec2(0.999));
		vec2 uv_b = clamp(uv - ca_offset, vec2(0.001), vec2(0.999));
		float r = texture(screen_texture, uv_r).r;
		float g = texture(screen_texture, uv).g;
		float b = texture(screen_texture, uv_b).b;
		color = vec3(r, g, b);
	}

	// 2. Tactical cockpit scanlines
	float scanline = sin(uv.y * scanline_density * 3.14159265);
	float sl_factor = 1.0 - (scanline * scanline_strength * (0.6 + 0.4 * dist));
	color *= sl_factor;

	// 3. Cinematic vignette (softened & pushed to far edges)
	float vig = smoothstep(0.92, 0.35, dist * vignette_roundness);
	color = mix(color * vig, color, 1.0 - vignette_intensity);

	// 4. Color grading: Contrast
	color = (color - vec3(0.5)) * contrast + vec3(0.5);

	// 5. Saturation boost
	float luma = dot(color, vec3(0.299, 0.587, 0.114));
	color = mix(vec3(luma), color, saturation);

	// 6. Brightness
	color *= brightness;

	COLOR = vec4(clamp(color, 0.0, 1.0), 1.0);
}
