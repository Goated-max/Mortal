class_name ProjectileManager
extends Node3D
## Zero-allocation pooled projectile manager for GL Compatibility 60 FPS.
## Uses tiny unshaded SphereMesh cores + stretched tail cubes on the Z = 0 plane.

const POOL_SIZE: int = 4
const FIXED_DT: float = 1.0 / 60.0
const MAX_X: float = 7.5

var _active: Array[bool] = []
var _owner_idx: Array[int] = []
var _pos: Array[Vector2] = []
var _dir: Array[float] = []
var _speed: Array[float] = []
var _move: Array[MoveData] = []
var _size: Array[Vector2] = []
var _nodes: Array[Node3D] = []
var _core_mats: Array[StandardMaterial3D] = []
var _tail_mats: Array[StandardMaterial3D] = []


func _ready() -> void:
	var core_mesh := SphereMesh.new()
	core_mesh.radius = 0.22
	core_mesh.height = 0.44
	core_mesh.radial_segments = 8
	core_mesh.rings = 4

	var tail_mesh := BoxMesh.new()
	tail_mesh.size = Vector3(0.55, 0.18, 0.18)

	for i in POOL_SIZE:
		var root := Node3D.new()
		root.visible = false

		var core_mat := StandardMaterial3D.new()
		core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		core_mat.albedo_color = Color(0.45, 0.92, 1.0, 1.0)

		var tail_mat := StandardMaterial3D.new()
		tail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tail_mat.albedo_color = Color(0.28, 0.80, 1.0, 0.65)

		var core := MeshInstance3D.new()
		core.mesh = core_mesh
		core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		core.material_override = core_mat
		root.add_child(core)

		var tail := MeshInstance3D.new()
		tail.mesh = tail_mesh
		tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tail.material_override = tail_mat
		tail.position = Vector3(-0.34, 0.0, 0.0)
		root.add_child(tail)

		add_child(root)
		_active.append(false)
		_owner_idx.append(-1)
		_pos.append(Vector2.ZERO)
		_dir.append(1.0)
		_speed.append(9.2)
		_move.append(null)
		_size.append(Vector2(0.56, 0.44))
		_nodes.append(root)
		_core_mats.append(core_mat)
		_tail_mats.append(tail_mat)


func spawn(owner_index: int, origin_xy: Vector2, facing: float, move: MoveData) -> void:
	var slot: int = -1
	for i in POOL_SIZE:
		if not _active[i]:
			slot = i
			break
	if slot == -1:
		slot = 0

	_active[slot] = true
	_owner_idx[slot] = owner_index
	_pos[slot] = origin_xy
	_dir[slot] = facing
	_speed[slot] = move.projectile_speed
	_move[slot] = move
	_size[slot] = move.hitbox_size

	var is_p1: bool = (owner_index == 0)
	_core_mats[slot].albedo_color = Color(0.68, 0.96, 1.0, 1.0) if is_p1 else Color(1.0, 0.80, 0.30, 1.0)
	_tail_mats[slot].albedo_color = Color(0.24, 0.78, 1.0, 0.65) if is_p1 else Color(1.0, 0.38, 0.12, 0.65)

	var node: Node3D = _nodes[slot]
	node.position = Vector3(origin_xy.x, origin_xy.y, 0.0)
	node.scale = Vector3(facing, 1.0, 1.0)
	node.visible = true


func clear_all() -> void:
	for i in POOL_SIZE:
		_active[i] = false
		_move[i] = null
		_nodes[i].visible = false


func step_and_check(p1: FighterController, p2: FighterController) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	var p1_hurt: Rect2 = p1.get_hurtbox()
	var p2_hurt: Rect2 = p2.get_hurtbox()

	for i in POOL_SIZE:
		if not _active[i]:
			continue
		_pos[i].x += _dir[i] * _speed[i] * FIXED_DT
		_nodes[i].position = Vector3(_pos[i].x, _pos[i].y, 0.0)
		_nodes[i].rotation.x += 0.25

		if absf(_pos[i].x) > MAX_X:
			_deactivate(i)
			continue

		var half: Vector2 = _size[i] * 0.5
		var p_rect := Rect2(_pos[i] - half, _size[i])
		var target_idx: int = 1 if _owner_idx[i] == 0 else 0
		var target_hurt: Rect2 = p2_hurt if target_idx == 1 else p1_hurt

		if CombatBox.overlaps(p_rect, target_hurt):
			var impact_xy: Vector2 = CombatBox.midpoint(p_rect, target_hurt)
			hits.append({
				"attacker_idx": _owner_idx[i],
				"defender_idx": target_idx,
				"move": _move[i],
				"facing": _dir[i],
				"impact_xy": impact_xy,
			})
			_deactivate(i)

	return hits


func _deactivate(idx: int) -> void:
	_active[idx] = false
	_move[idx] = null
	_nodes[idx].visible = false
