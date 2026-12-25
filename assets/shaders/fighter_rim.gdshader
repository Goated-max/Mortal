shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

// Cheap GLES3 rim-lighting shader giving crisp MK-style silhouettes
// without needing extra SpotLight3D passes per fighter.

uniform vec4 albedo_color : source_color = vec4(0.2, 0.35, 0.65, 1.0);
uniform vec4 rim_color : source_color = vec4(0.35, 0.85, 1.0, 1.0);
uniform float rim_power : hint_range(1.0, 6.0) = 2.6;
uniform float rim_strength : hint_range(0.0, 2.0) = 0.95;
uniform float roughness_val : hint_range(0.05, 1.0) = 0.42;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.28;

void fragment() {
	float ndotv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - ndotv, rim_power) * rim_strength;

	ALBEDO = albedo_color.rgb;
	ROUGHNESS = roughness_val;
	METALLIC = metallic_val;
	EMISSION = rim_color.rgb * rim;
}
