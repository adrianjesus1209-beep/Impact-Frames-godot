shader_type canvas_item;
render_mode unshaded;

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float boost_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 line_color : source_color = vec4(0.75, 0.96, 1.0, 1.0);

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

void fragment() {
	if (intensity <= 0.01) {
		COLOR = vec4(0.0);
	} else {
		vec2 p = UV - vec2(0.5);
		p.x *= 1.7777;
		float r = length(p);
		float a = atan(p.y, p.x);

		// Clear central combat reticle zone
		float outer_mask = smoothstep(0.62 - boost_amount * 0.04, 0.98, r);

		float sector_count = 64.0;
		float sector = floor((a + 3.14159265) / 6.2831853 * sector_count);
		float sector_frac = fract((a + 3.14159265) / 6.2831853 * sector_count);
		float h = hash11(sector + 17.3);
		float h2 = hash11(sector * 3.1 + 5.7);

		// Angular sharpness of each line
		float thin = smoothstep(0.43, 0.50, sector_frac) * (1.0 - smoothstep(0.50, 0.57, sector_frac));
		// Radial streaks flying outward
		float streak_speed = 3.2 + h * 4.5 + boost_amount * 4.5;
		float streak_wave = fract(r * (2.0 + h2 * 2.5) - TIME * streak_speed + h * 10.0);
		float streak = smoothstep(0.25, 0.85, streak_wave) * (1.0 - smoothstep(0.85, 0.98, streak_wave));

		// Secondary lighter layer
		float sector2 = floor((a + 3.14159265) / 6.2831853 * 96.0);
		float sf2 = fract((a + 3.14159265) / 6.2831853 * 96.0);
		float h3 = hash11(sector2 + 91.1);
		float thin2 = smoothstep(0.44, 0.50, sf2) * (1.0 - smoothstep(0.50, 0.56, sf2));
		float streak2 = smoothstep(0.45, 0.92, fract(r * 3.2 - TIME * (5.0 + h3 * 5.0) + h3 * 7.0));

		float alpha = (thin * streak * 0.34 + thin2 * streak2 * 0.12) * outer_mask * intensity;
		vec3 col = mix(line_color.rgb, vec3(1.0), boost_amount * 0.45);
		COLOR = vec4(col, clamp(alpha, 0.0, 0.18));
	}
}
