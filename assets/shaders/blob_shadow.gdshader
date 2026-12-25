shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;

// Ultra-cheap soft radial blob shadow for grounding fighters on mobile.

uniform vec4 shadow_color : source_color = vec4(0.0, 0.0, 0.0, 0.58);

void fragment() {
	vec2 centered = UV * 2.0 - 1.0;
	float dist = length(centered);
	float alpha = (1.0 - smoothstep(0.18, 0.98, dist)) * shadow_color.a;
	ALBEDO = shadow_color.rgb;
	ALPHA = alpha;
}
