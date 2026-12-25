extends Node3D
## Articulated humanoid fighter rig wrapper.
## Visual meshes live under `ModelRoot`, making it straightforward to swap
## the placeholder `SkeletonProxy` for a rigged Mixamo `.glb` model later
## without rewriting combat, physics, or camera code.

@export var primary_color: Color = Color(0.14, 0.34, 0.64, 1.0)
@export var secondary_color: Color = Color(0.09, 0.11, 0.15, 1.0)
@export var accent_color: Color = Color(0.32, 0.85, 1.0, 1.0)
@export var rim_color: Color = Color(0.35, 0.85, 1.0, 1.0)
@export var idle_speed_scale: float = 1.0
@export var idle_start_offset: float = 0.0

@onready var model_root: Node3D = $ModelRoot
@onready var animation_player: AnimationPlayer = $ModelRoot/AnimationPlayer

const PRIMARY_PARTS: PackedStringArray = [
	"SkeletonProxy/Pelvis/Torso/TorsoMesh",
	"SkeletonProxy/Pelvis/Torso/LeftUpperArm/ShoulderMesh",
	"SkeletonProxy/Pelvis/Torso/RightUpperArm/ShoulderMesh",
	"SkeletonProxy/Pelvis/Torso/Head/HeadMesh",
	"SkeletonProxy/Pelvis/LeftUpperLeg/LeftLowerLeg/LowerLegMesh",
	"SkeletonProxy/Pelvis/RightUpperLeg/RightLowerLeg/LowerLegMesh",
]

const SECONDARY_PARTS: PackedStringArray = [
	"SkeletonProxy/Pelvis/PelvisMesh",
	"SkeletonProxy/Pelvis/Torso/LeftUpperArm/UpperArmMesh",
	"SkeletonProxy/Pelvis/Torso/LeftUpperArm/LeftLowerArm/LowerArmMesh",
	"SkeletonProxy/Pelvis/Torso/LeftUpperArm/LeftLowerArm/HandMesh",
	"SkeletonProxy/Pelvis/Torso/RightUpperArm/UpperArmMesh",
	"SkeletonProxy/Pelvis/Torso/RightUpperArm/RightLowerArm/LowerArmMesh",
	"SkeletonProxy/Pelvis/Torso/RightUpperArm/RightLowerArm/HandMesh",
	"SkeletonProxy/Pelvis/LeftUpperLeg/UpperLegMesh",
	"SkeletonProxy/Pelvis/LeftUpperLeg/LeftLowerLeg/FootMesh",
	"SkeletonProxy/Pelvis/RightUpperLeg/UpperLegMesh",
	"SkeletonProxy/Pelvis/RightUpperLeg/RightLowerLeg/FootMesh",
]


func _ready() -> void:
	_apply_fighter_palette()
	if animation_player.has_animation("idle"):
		animation_player.speed_scale = idle_speed_scale
		animation_player.play("idle")
		if idle_start_offset > 0.0:
			animation_player.seek(idle_start_offset, true)


func _apply_fighter_palette() -> void:
	var primary_mat: ShaderMaterial = _duplicate_rim_material(primary_color, rim_color, 0.95)
	var secondary_mat: ShaderMaterial = _duplicate_rim_material(secondary_color, rim_color, 0.55)

	for rel_path in PRIMARY_PARTS:
		var mesh_node: MeshInstance3D = model_root.get_node_or_null(rel_path)
		if mesh_node != null:
			mesh_node.set_surface_override_material(0, primary_mat)

	for rel_path in SECONDARY_PARTS:
		var mesh_node: MeshInstance3D = model_root.get_node_or_null(rel_path)
		if mesh_node != null:
			mesh_node.set_surface_override_material(0, secondary_mat)

	var visor_node: MeshInstance3D = model_root.get_node_or_null("SkeletonProxy/Pelvis/Torso/Head/VisorMesh")
	if visor_node != null:
		var visor_mat := StandardMaterial3D.new()
		visor_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		visor_mat.albedo_color = accent_color
		visor_node.set_surface_override_material(0, visor_mat)


func _duplicate_rim_material(base_col: Color, rim_col: Color, strength: float) -> ShaderMaterial:
	var shader: Shader = preload("res://assets/shaders/fighter_rim.gdshader")
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("albedo_color", base_col)
	mat.set_shader_parameter("rim_color", rim_col)
	mat.set_shader_parameter("rim_strength", strength)
	mat.set_shader_parameter("roughness_val", 0.42)
	mat.set_shader_parameter("metallic_val", 0.28)
	return mat
