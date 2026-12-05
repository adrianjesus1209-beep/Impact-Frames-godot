shader_type spatial;
render_mode cull_back;

uniform vec3 base_color : source_color = vec3(0.11, 0.14, 0.22);
uniform vec3 top_color : source_color = vec3(0.24, 0.31, 0.46);
uniform vec3 edge_color : source_color = vec3(0.22, 0.78, 0.96);
uniform float grid_scale = 24.0;
uniform float edge_emission = 0.38;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = abs(v_world_normal);
	vec2 plane_uv;
	if (n.y >= n.x && n.y >= n.z) {
		plane_uv = v_world_pos.xz / grid_scale;
	} else if (n.x >= n.z) {
		plane_uv = v_world_pos.zy / grid_scale;
	} else {
		plane_uv = v_world_pos.xy / grid_scale;
	}

	vec2 df = max(fwidth(plane_uv), vec2(0.0008));
	vec2 g = abs(fract(plane_uv - 0.5) - 0.5) / df;
	float grid_line = 1.0 - clamp(min(g.x, g.y), 0.0, 1.0);

	float cam_dist = length(VERTEX);
	float grid_fade = 1.0 - smoothstep(700.0, 2200.0, cam_dist);

	float height_t = clamp(v_world_pos.y / 380.0, 0.0, 1.0);
	float top_mask = smoothstep(0.65, 0.95, v_world_normal.y);
	vec3 col = mix(base_color, top_color, clamp(height_t * 0.65 + top_mask * 0.55, 0.0, 1.0));
	col = mix(col, edge_color, grid_line * 0.30 * grid_fade);

	ALBEDO = col;
	ROUGHNESS = 0.78;
	METALLIC = 0.18;
	EMISSION = edge_color * (grid_line * edge_emission * grid_fade + top_mask * 0.06);
}
