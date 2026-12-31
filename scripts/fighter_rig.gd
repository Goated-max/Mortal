extends Node3D
## Articulated humanoid fighter rig wrapper (StandardMaterial3D for GLES3 speed).
## Visual meshes live under `ModelRoot`, making it straightforward to swap
## `SkeletonProxy` for a rigged Mixamo `.glb` model later without rewriting combat code.

@export var primary_color: Color = Color(0.14, 0.36, 0.72, 1.0)
@export var secondary_color: Color = Color(0.08, 0.10, 0.16, 1.0)
@export var accent_color: Color = Color(0.32, 0.88, 1.0, 1.0)
@export var rim_color: Color = Color(0.35, 0.85, 1.0, 1.0)
@export var idle_speed_scale: float = 1.0
@export var idle_start_offset: float = 0.0
@export_file("*.glb", "*.gltf") var model_glb_path: String = ""

@onready var model_root: Node3D = $ModelRoot
@onready var skeleton_proxy: Node3D = $ModelRoot.get_node_or_null("SkeletonProxy")
@onready var animation_player: AnimationPlayer = $ModelRoot.get_node_or_null("AnimationPlayer")

var animator: FighterAnimator = null

# Cached joint references for snappy procedural combat poses (Mixamo-safe: null-checked).
var pelvis: Node3D
var torso: Node3D
var head: Node3D
var left_upper_arm: Node3D
var left_lower_arm: Node3D
var right_upper_arm: Node3D
var right_lower_arm: Node3D
var left_upper_leg: Node3D
var left_lower_leg: Node3D
var right_upper_leg: Node3D
var right_lower_leg: Node3D

var _primary_mat: StandardMaterial3D
var _secondary_mat: StandardMaterial3D
var _base_primary_color: Color
var _base_secondary_color: Color
var _flash_timer: float = 0.0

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
	animator = FighterAnimator.new()
	animator.name = "FighterAnimator"
	add_child(animator)

	var used_glb: bool = animator.setup(model_root, model_glb_path, skeleton_proxy)
	if not used_glb:
		_cache_joints()
		_apply_fighter_palette()
		play_idle_anim()


func is_using_external_glb() -> bool:
	return animator != null and animator.using_external_glb


func play_state_clip(state_key: StringName, blend_sec: float = 0.12) -> void:
	if animator != null and animator.using_external_glb:
		animator.play_state(state_key, blend_sec)


func _process(delta: float) -> void:
	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0 and _primary_mat != null and _secondary_mat != null:
			_primary_mat.albedo_color = _base_primary_color
			_primary_mat.emission_enabled = false
			_secondary_mat.albedo_color = _base_secondary_color
			_secondary_mat.emission_enabled = false


func _cache_joints() -> void:
	pelvis = model_root.get_node_or_null("SkeletonProxy/Pelvis")
	torso = model_root.get_node_or_null("SkeletonProxy/Pelvis/Torso")
	head = model_root.get_node_or_null("SkeletonProxy/Pelvis/Torso/Head")
	left_upper_arm = model_root.get_node_or_null("SkeletonProxy/Pelvis/Torso/LeftUpperArm")
	left_lower_arm = model_root.get_node_or_null("SkeletonProxy/Pelvis/Torso/LeftUpperArm/LeftLowerArm")
	right_upper_arm = model_root.get_node_or_null("SkeletonProxy/Pelvis/Torso/RightUpperArm")
	right_lower_arm = model_root.get_node_or_null("SkeletonProxy/Pelvis/Torso/RightUpperArm/RightLowerArm")
	left_upper_leg = model_root.get_node_or_null("SkeletonProxy/Pelvis/LeftUpperLeg")
	left_lower_leg = model_root.get_node_or_null("SkeletonProxy/Pelvis/LeftUpperLeg/LeftLowerLeg")
	right_upper_leg = model_root.get_node_or_null("SkeletonProxy/Pelvis/RightUpperLeg")
	right_lower_leg = model_root.get_node_or_null("SkeletonProxy/Pelvis/RightUpperLeg/RightLowerLeg")


func play_idle_anim() -> void:
	if is_using_external_glb():
		animator.play_state(&"IDLE", 0.14)
		return
	if animation_player != null and animation_player.has_animation("idle"):
		if animation_player.current_animation != "idle" or not animation_player.is_playing():
			animation_player.speed_scale = idle_speed_scale
			animation_player.play("idle")
			if idle_start_offset > 0.0 and animation_player.current_animation_position < 0.01:
				animation_player.seek(idle_start_offset, true)


func stop_anim_for_pose() -> void:
	if animation_player != null and animation_player.is_playing():
		animation_player.pause()


func trigger_flash(flash_color: Color, duration: float = 0.08) -> void:
	if _primary_mat == null or _secondary_mat == null:
		return
	_flash_timer = duration
	_primary_mat.albedo_color = flash_color
	_primary_mat.emission_enabled = true
	_primary_mat.emission = flash_color
	_primary_mat.emission_energy_multiplier = 0.9
	_secondary_mat.albedo_color = flash_color.darkened(0.15)
	_secondary_mat.emission_enabled = true
	_secondary_mat.emission = flash_color
	_secondary_mat.emission_energy_multiplier = 0.55


func apply_pose(
	pelvis_pos: Vector3,
	torso_rot: Vector3,
	head_rot: Vector3,
	l_uarm_rot: Vector3,
	l_larm_rot: Vector3,
	r_uarm_rot: Vector3,
	r_larm_rot: Vector3,
	l_uleg_rot: Vector3,
	l_lleg_rot: Vector3,
	r_uleg_rot: Vector3,
	r_lleg_rot: Vector3,
	blend: float = 0.45
) -> void:
	if pelvis == null:
		return
	stop_anim_for_pose()
	pelvis.position = pelvis.position.lerp(pelvis_pos, blend)
	torso.rotation = torso.rotation.lerp(torso_rot, blend)
	head.rotation = head.rotation.lerp(head_rot, blend)
	left_upper_arm.rotation = left_upper_arm.rotation.lerp(l_uarm_rot, blend)
	left_lower_arm.rotation = left_lower_arm.rotation.lerp(l_larm_rot, blend)
	right_upper_arm.rotation = right_upper_arm.rotation.lerp(r_uarm_rot, blend)
	right_lower_arm.rotation = right_lower_arm.rotation.lerp(r_larm_rot, blend)
	left_upper_leg.rotation = left_upper_leg.rotation.lerp(l_uleg_rot, blend)
	left_lower_leg.rotation = left_lower_leg.rotation.lerp(l_lleg_rot, blend)
	right_upper_leg.rotation = right_upper_leg.rotation.lerp(r_uleg_rot, blend)
	right_lower_leg.rotation = right_lower_leg.rotation.lerp(r_lleg_rot, blend)


func _apply_fighter_palette() -> void:
	_base_primary_color = primary_color
	_base_secondary_color = secondary_color

	_primary_mat = _make_standard_material(primary_color, 0.42, 0.25, 0.72)
	_secondary_mat = _make_standard_material(secondary_color, 0.50, 0.18, 0.42)

	for rel_path in PRIMARY_PARTS:
		var mesh_node: MeshInstance3D = model_root.get_node_or_null(rel_path)
		if mesh_node != null:
			mesh_node.set_surface_override_material(0, _primary_mat)

	for rel_path in SECONDARY_PARTS:
		var mesh_node: MeshInstance3D = model_root.get_node_or_null(rel_path)
		if mesh_node != null:
			mesh_node.set_surface_override_material(0, _secondary_mat)

	var visor_node: MeshInstance3D = model_root.get_node_or_null("SkeletonProxy/Pelvis/Torso/Head/VisorMesh")
	if visor_node != null:
		var visor_mat := StandardMaterial3D.new()
		visor_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		visor_mat.albedo_color = accent_color
		visor_node.set_surface_override_material(0, visor_mat)


func _make_standard_material(base_col: Color, rough: float, metal: float, rim_amt: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = base_col
	mat.roughness = rough
	mat.metallic = metal
	mat.rim_enabled = true
	mat.rim = rim_amt
	mat.rim_tint = 0.25
	return mat
