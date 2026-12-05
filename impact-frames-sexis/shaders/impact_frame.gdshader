shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear;
uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform float invert_mix : hint_range(0.0, 1.0) = 0.0;
uniform vec2 epicentre = vec2(0.5, 0.5);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;
uniform float smear_strength : hint_range(0.0, 0.08) = 0.016;
uniform float zoom_punch : hint_range(0.0, 0.15) = 0.0;
uniform vec2 shake = vec2(0.0);

void fragment() {
	if (strength <= 0.001) {
		COLOR = vec4(0.0);
	} else {
		vec3 luma_w = vec3(0.299, 0.587, 0.114);
		vec2 aspect = vec2(SCREEN_PIXEL_SIZE.y / max(SCREEN_PIXEL_SIZE.x, 0.0001), 1.0);

		vec2 base_uv = epicentre + (UV - epicentre) * (1.0 - zoom_punch) + shake;
		vec2 uv_delta = UV - epicentre;
		vec2 delta = uv_delta * aspect;
		float dist = length(delta);
		float ang = atan(delta.y, delta.x);
		float uv_len = length(uv_delta);
		vec2 rad_dir = uv_len > 0.0005 ? (uv_delta / uv_len) : vec2(1.0, 0.0);

		// 3-tap directional radial smear from actual 3D impact epicentre
		float smear_amt = smear_strength * smoothstep(0.04, 0.55, dist) * (1.0 - 0.30 * progress);
		vec3 s0 = texture(screen_texture, clamp(base_uv, vec2(0.001), vec2(0.999))).rgb;
		vec3 s1 = texture(screen_texture, clamp(base_uv - rad_dir * (smear_amt * 0.5), vec2(0.001), vec2(0.999))).rgb;
		vec3 s2 = texture(screen_texture, clamp(base_uv - rad_dir * smear_amt, vec2(0.001), vec2(0.999))).rgb;
		float smear_lum = (dot(s0, luma_w) + dot(s1, luma_w) * 0.70 + dot(s2, luma_w) * 0.45) / 2.15;
		float peak_bright = max(max(s0.r, max(s0.g, s0.b)), max(s1.r, max(s1.g, s1.b)));

		// 4-tap cross ink outline detector + local luma threshold (no mipmap build)
		vec2 px = SCREEN_PIXEL_SIZE * 1.75;
		vec2 c = clamp(base_uv, vec2(0.002), vec2(0.998));
		float ml = dot(texture(screen_texture, c - vec2(px.x, 0.0)).rgb, luma_w);
		float mr = dot(texture(screen_texture, c + vec2(px.x, 0.0)).rgb, luma_w);
		float tc = dot(texture(screen_texture, c - vec2(0.0, px.y)).rgb, luma_w);
		float bc = dot(texture(screen_texture, c + vec2(0.0, px.y)).rgb, luma_w);
		float edge = length(vec2(mr - ml, bc - tc)) * 1.65;
		float local_lum = (ml + mr + tc + bc) * 0.25;
		float thresh = clamp(mix(0.40, local_lum, 0.42), 0.27, 0.55);

		float bw = smoothstep(thresh - 0.015, thresh + 0.015, smear_lum);
		bw = max(bw, step(0.67, peak_bright));
		bw = min(bw, 1.0 - smoothstep(0.26, 0.50, edge));

		// Subtle thin speed needles strictly along the far outer screen rim
		float needle_wave = sin(ang * 26.0 + seed * 1.7) * 0.5 + cos(ang * 57.0 - seed * 2.9) * 0.5;
		float rim_needles = step(0.70, needle_wave) * smoothstep(0.66, 0.96, dist);
		bw = min(bw, 1.0 - rim_needles);

		float final_bw = mix(bw, 1.0 - bw, invert_mix);
		COLOR = vec4(vec3(final_bw), clamp(strength, 0.0, 1.0));
	}
}
