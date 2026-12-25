shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

// Ultra-light GLES3 stone slab floor shader for locked 60 FPS on Tab S6 Lite.
// Zero noise loops, zero SCREEN_TEXTURE copies, cheap fake sheen band.

uniform vec4 stone_dark : source_color = vec4(0.075, 0.072, 0.088, 1.0);
uniform vec4 stone_light : source_color = vec4(0.115, 0.108, 0.125, 1.0);
uniform vec4 seam_color : source_color = vec4(0.02, 0.018, 0.024, 1.0);
uniform vec4 ember_line : source_color = vec4(0.95, 0.40, 0.14, 1.0);
uniform float tile_scale : hint_range(0.25, 2.5) = 0.65;
uniform float base_roughness : hint_range(0.05, 1.0) = 0.34;
uniform float base_metallic : hint_range(0.0, 1.0) = 0.24;

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Staggered stone masonry grid (pure arithmetic, no noise/textures).
	vec2 row_uv = v_world_pos.xz * tile_scale;
	float row_idx = floor(row_uv.y);
	row_uv.x += mod(row_idx, 2.0) * 0.5;
	vec2 cell = fract(row_uv);
	vec2 id = floor(row_uv);

	float checker = mod(id.x + id.y, 2.0);
	vec3 col = mix(stone_dark.rgb, stone_light.rgb, checker);

	// Crisp low-cost grout seams.
	vec2 edge = min(cell, 1.0 - cell);
	float seam = step(min(edge.x, edge.y), 0.022);
	col = mix(col, seam_color.rgb, seam);

	// Subtle glossy highlight pool along the center fighting lane (fake floor reflection).
	float lane = exp(-abs(v_world_pos.z) * 0.65) * exp(-abs(v_world_pos.x) * 0.10);
	float center_seam = step(abs(v_world_pos.x), 0.045) * step(abs(v_world_pos.z), 2.4);

	ALBEDO = col;
	METALLIC = (base_metallic + lane * 0.18) * (1.0 - seam);
	ROUGHNESS = clamp(mix(base_roughness, 0.18, lane) + seam * 0.55, 0.12, 0.95);
	SPECULAR = 0.6 * (1.0 - seam * 0.7);
	EMISSION = ember_line.rgb * (center_seam * 0.55 + lane * 0.04);
}
