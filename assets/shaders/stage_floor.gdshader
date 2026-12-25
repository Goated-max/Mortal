shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Lightweight procedural obsidian slab shader tuned for mobile TBDR GPUs.
// Avoids SCREEN_TEXTURE copies and pairs with a baked ReflectionProbe (UPDATE_ONCE).

uniform vec4 base_color : source_color = vec4(0.055, 0.06, 0.075, 1.0);
uniform vec4 alt_slab_color : source_color = vec4(0.085, 0.09, 0.11, 1.0);
uniform vec4 seam_color : source_color = vec4(0.018, 0.02, 0.026, 1.0);
uniform vec4 center_line_color : source_color = vec4(0.95, 0.42, 0.14, 1.0);

uniform float tile_scale : hint_range(0.25, 4.0) = 0.65;
uniform float base_roughness : hint_range(0.05, 1.0) = 0.28;
uniform float wet_roughness : hint_range(0.02, 0.6) = 0.09;
uniform float sheen_strength : hint_range(0.0, 1.0) = 0.45;
uniform float seam_width : hint_range(0.005, 0.08) = 0.022;
uniform float center_line_width : hint_range(0.01, 0.25) = 0.055;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv_world = world_pos.xz * tile_scale;
	vec2 cell_id = floor(uv_world);

	// Stagger alternate rows for carved stone arena masonry.
	float row_offset = mod(cell_id.y, 2.0) * 0.5;
	vec2 staggered_uv = vec2(world_pos.x * tile_scale + row_offset, world_pos.z * tile_scale);
	vec2 brick_id = floor(staggered_uv);
	vec2 brick_uv = fract(staggered_uv);

	float slab_rand = hash21(brick_id);
	vec3 stone_color = mix(base_color.rgb, alt_slab_color.rgb, slab_rand);

	// Broad damp/polished specular patches across the floor.
	float macro_noise = value_noise(world_pos.xz * 0.32);
	float fine_noise = value_noise(world_pos.xz * 1.85);
	float puddle_mask = smoothstep(0.46, 0.72, macro_noise * 0.8 + fine_noise * 0.2);

	// Crisp tile grout borders.
	vec2 edge_dist = min(brick_uv, 1.0 - brick_uv);
	float seam_mask = 1.0 - smoothstep(seam_width * 0.5, seam_width, min(edge_dist.x, edge_dist.y));

	// Subtle arena depth vignette so the fighting lane pops.
	float dist_from_lane = length(vec2(world_pos.x * 0.065, world_pos.z * 0.12));
	float vignette = 1.0 - smoothstep(0.45, 1.35, dist_from_lane);

	// Subtle glowing ember centerline marking neutral spacing (X = 0, Z around 0).
	float lane_fade = 1.0 - smoothstep(1.8, 3.6, abs(world_pos.z));
	float center_mask = (1.0 - smoothstep(center_line_width * 0.35, center_line_width, abs(world_pos.x))) * lane_fade;

	vec3 final_albedo = mix(stone_color, seam_color.rgb, seam_mask);
	final_albedo *= mix(0.45, 1.0, vignette);
	final_albedo = mix(final_albedo, center_line_color.rgb * 0.35, center_mask * 0.65);

	float ndotv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 3.0);

	float rough = mix(base_roughness, wet_roughness, puddle_mask);
	rough = mix(rough, 0.88, seam_mask);
	rough = clamp(rough - fresnel * 0.06 * sheen_strength, 0.05, 1.0);

	ALBEDO = final_albedo;
	METALLIC = mix(0.18, 0.34, puddle_mask) * (1.0 - seam_mask);
	ROUGHNESS = rough;
	SPECULAR = clamp(0.55 + fresnel * 0.35 * sheen_strength, 0.0, 1.0) * (1.0 - seam_mask * 0.7);
	EMISSION = center_line_color.rgb * center_mask * 0.55;
}
