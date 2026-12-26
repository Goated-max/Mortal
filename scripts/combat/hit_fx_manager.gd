class_name HitFxManager
extends Node3D
## Zero-allocation pooled impact burst FX for GL Compatibility 60 FPS.
## Uses tiny unshaded diamond flashes instead of GPUParticles3D.

const POOL_SIZE: int = 6
const FX_DURATION: float = 0.14

var _nodes: Array[MeshInstance3D] = []
var _materials: Array[StandardMaterial3D] = []
var _timers: Array[float] = []
var _next_idx: int = 0


func _ready() -> void:
	var burst_mesh := BoxMesh.new()
	burst_mesh.size = Vector3(0.22, 0.22, 0.22)

	for i in POOL_SIZE:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(1.0, 0.78, 0.25, 0.0)

		var mi := MeshInstance3D.new()
		mi.mesh = burst_mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = mat
		mi.visible = false
		add_child(mi)

		_nodes.append(mi)
		_materials.append(mat)
		_timers.append(0.0)


func _process(delta: float) -> void:
	for i in POOL_SIZE:
		if _timers[i] <= 0.0:
			continue
		_timers[i] -= delta
		if _timers[i] <= 0.0:
			_nodes[i].visible = false
			continue
		var t: float = 1.0 - (_timers[i] / FX_DURATION)
		var s: float = lerpf(0.65, 2.35, t)
		_nodes[i].scale = Vector3(s, s, s)
		_nodes[i].rotation.z += delta * 14.0
		var col: Color = _materials[i].albedo_color
		col.a = 1.0 - t
		_materials[i].albedo_color = col


func spawn_impact(world_pos: Vector3, blocked: bool) -> void:
	var idx: int = _next_idx
	_next_idx = (_next_idx + 1) % POOL_SIZE

	var mi: MeshInstance3D = _nodes[idx]
	var mat: StandardMaterial3D = _materials[idx]
	mi.position = world_pos
	mi.rotation = Vector3(0.4, 0.5, randf() * TAU)
	mi.scale = Vector3.ONE * 0.65
	mi.visible = true

	if blocked:
		mat.albedo_color = Color(0.55, 0.92, 1.0, 1.0)
	else:
		mat.albedo_color = Color(1.0, 0.72, 0.18, 1.0)

	_timers[idx] = FX_DURATION
