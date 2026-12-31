class_name HitFxManager
extends Node3D
## Zero-allocation pooled impact VFX tuned for GL Compatibility 60 FPS.
## Uses tiny unshaded burst cores + radial spark streaks instead of GPUParticles3D.

const CORE_POOL_SIZE: int = 5
const SPARK_POOL_SIZE: int = 20
const CORE_DURATION: float = 0.14
const SPARK_DURATION: float = 0.18

var _core_nodes: Array[MeshInstance3D] = []
var _core_mats: Array[StandardMaterial3D] = []
var _core_timers: Array[float] = []
var _core_durations: Array[float] = []
var _core_max_scales: Array[float] = []
var _next_core: int = 0

var _spark_nodes: Array[MeshInstance3D] = []
var _spark_mats: Array[StandardMaterial3D] = []
var _spark_vels: Array[Vector3] = []
var _spark_timers: Array[float] = []
var _spark_durations: Array[float] = []
var _next_spark: int = 0


func _ready() -> void:
	var core_mesh := BoxMesh.new()
	core_mesh.size = Vector3(0.24, 0.24, 0.24)

	for i in CORE_POOL_SIZE:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(1.0, 0.85, 0.35, 0.0)

		var mi := MeshInstance3D.new()
		mi.mesh = core_mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = mat
		mi.visible = false
		add_child(mi)

		_core_nodes.append(mi)
		_core_mats.append(mat)
		_core_timers.append(0.0)
		_core_durations.append(CORE_DURATION)
		_core_max_scales.append(2.2)

	var spark_mesh := BoxMesh.new()
	spark_mesh.size = Vector3(0.32, 0.045, 0.045)

	for i in SPARK_POOL_SIZE:
		var smat := StandardMaterial3D.new()
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.albedo_color = Color(1.0, 0.72, 0.2, 0.0)

		var smi := MeshInstance3D.new()
		smi.mesh = spark_mesh
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		smi.material_override = smat
		smi.visible = false
		add_child(smi)

		_spark_nodes.append(smi)
		_spark_mats.append(smat)
		_spark_vels.append(Vector3.ZERO)
		_spark_timers.append(0.0)
		_spark_durations.append(SPARK_DURATION)


func _process(delta: float) -> void:
	for i in CORE_POOL_SIZE:
		if _core_timers[i] <= 0.0:
			continue
		_core_timers[i] -= delta
		if _core_timers[i] <= 0.0:
			_core_nodes[i].visible = false
			continue
		var dur: float = _core_durations[i]
		var t: float = 1.0 - (_core_timers[i] / dur)
		var s: float = lerpf(0.65, _core_max_scales[i], t)
		_core_nodes[i].scale = Vector3(s, s, s)
		_core_nodes[i].rotation.z += delta * 15.0
		var c: Color = _core_mats[i].albedo_color
		c.a = 1.0 - t
		_core_mats[i].albedo_color = c

	for i in SPARK_POOL_SIZE:
		if _spark_timers[i] <= 0.0:
			continue
		_spark_timers[i] -= delta
		if _spark_timers[i] <= 0.0:
			_spark_nodes[i].visible = false
			continue
		var dur: float = _spark_durations[i]
		var t: float = 1.0 - (_spark_timers[i] / dur)
		_spark_nodes[i].position += _spark_vels[i] * delta
		_spark_vels[i] *= 0.90
		var scale_x: float = lerpf(1.25, 0.25, t)
		_spark_nodes[i].scale = Vector3(scale_x, 1.0 - t * 0.5, 1.0)
		var sc: Color = _spark_mats[i].albedo_color
		sc.a = 1.0 - t
		_spark_mats[i].albedo_color = sc


func spawn_impact(world_pos: Vector3, blocked: bool, heavy: bool = false, is_ko: bool = false) -> void:
	var c_idx: int = _next_core
	_next_core = (_next_core + 1) % CORE_POOL_SIZE

	var core: MeshInstance3D = _core_nodes[c_idx]
	var cmat: StandardMaterial3D = _core_mats[c_idx]
	core.position = world_pos
	core.rotation = Vector3(0.4, 0.5, randf() * TAU)
	core.scale = Vector3.ONE * 0.65
	core.visible = true

	var core_dur: float = 0.28 if is_ko else (0.18 if heavy else CORE_DURATION)
	var max_s: float = 4.2 if is_ko else (2.9 if heavy else (1.9 if blocked else 2.2))
	_core_durations[c_idx] = core_dur
	_core_timers[c_idx] = core_dur
	_core_max_scales[c_idx] = max_s

	if blocked:
		cmat.albedo_color = Color(0.58, 0.94, 1.0, 1.0)
	elif is_ko:
		cmat.albedo_color = Color(1.0, 0.36, 0.14, 1.0)
	elif heavy:
		cmat.albedo_color = Color(1.0, 0.88, 0.36, 1.0)
	else:
		cmat.albedo_color = Color(1.0, 0.72, 0.22, 1.0)

	# Radial spark streaks (4 normal, 6 heavy, 8 KO; 3 tight cool sparks on block).
	var spark_count: int = 8 if is_ko else (3 if blocked else (6 if heavy else 4))
	var spark_speed: float = 8.5 if is_ko else (6.5 if heavy else 4.8)
	var spark_color: Color = Color(0.72, 0.96, 1.0, 1.0) if blocked else (
		Color(1.0, 0.42, 0.16, 1.0) if is_ko else Color(1.0, 0.86, 0.34, 1.0)
	)
	var spark_dur: float = 0.30 if is_ko else (0.20 if heavy else 0.15)

	for i in spark_count:
		var s_idx: int = _next_spark
		_next_spark = (_next_spark + 1) % SPARK_POOL_SIZE
		var angle: float = (TAU / float(spark_count)) * float(i) + randf_range(-0.35, 0.35)
		var spd: float = spark_speed * randf_range(0.72, 1.28)
		var dir := Vector3(cos(angle), sin(angle), 0.0)

		var smi: MeshInstance3D = _spark_nodes[s_idx]
		smi.position = world_pos + dir * 0.10
		smi.rotation = Vector3(0.0, 0.0, angle)
		smi.scale = Vector3(1.25, 1.0, 1.0)
		smi.visible = true
		_spark_mats[s_idx].albedo_color = spark_color
		_spark_vels[s_idx] = dir * spd
		_spark_durations[s_idx] = spark_dur
		_spark_timers[s_idx] = spark_dur
