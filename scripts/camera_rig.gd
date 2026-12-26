extends Camera3D
## Dynamic 2.5D fighting camera rig with impact micro-shake.
## Tracks the horizontal midpoint between both fighters and zooms smoothly
## based on separation distance.

@export var fighter_a: Node3D
@export var fighter_b: Node3D

@export var stage_half_width: float = 4.2
@export var min_separation: float = 1.6
@export var max_separation: float = 7.5
@export var min_zoom_z: float = 5.2
@export var max_zoom_z: float = 8.6
@export var min_cam_y: float = 1.55
@export var max_cam_y: float = 2.02
@export var look_height: float = 1.05
@export var follow_speed: float = 7.5

var _base_pos: Vector3 = Vector3(0.0, 1.75, 6.8)
var _shake_amount: float = 0.0


func _ready() -> void:
	_base_pos = position
	_snap_to_targets()


func add_shake(amount: float) -> void:
	_shake_amount = minf(0.32, maxf(_shake_amount, amount))


func _process(delta: float) -> void:
	if not is_instance_valid(fighter_a) or not is_instance_valid(fighter_b):
		return

	var target: Vector3 = _compute_target_position()
	var weight: float = 1.0 - exp(-follow_speed * delta)
	_base_pos = _base_pos.lerp(target, weight)

	var shake_offset := Vector3.ZERO
	if _shake_amount > 0.002:
		shake_offset = Vector3(
			randf_range(-_shake_amount, _shake_amount),
			randf_range(-_shake_amount * 0.7, _shake_amount * 0.7),
			0.0
		)
		_shake_amount = move_toward(_shake_amount, 0.0, delta * 1.45)
	else:
		_shake_amount = 0.0

	position = _base_pos + shake_offset
	look_at(Vector3(_base_pos.x, look_height, 0.0), Vector3.UP)


func _snap_to_targets() -> void:
	if not is_instance_valid(fighter_a) or not is_instance_valid(fighter_b):
		return
	_base_pos = _compute_target_position()
	position = _base_pos
	look_at(Vector3(_base_pos.x, look_height, 0.0), Vector3.UP)


func _compute_target_position() -> Vector3:
	var mid_x: float = (fighter_a.global_position.x + fighter_b.global_position.x) * 0.5
	mid_x = clampf(mid_x, -stage_half_width, stage_half_width)

	var separation: float = absf(fighter_a.global_position.x - fighter_b.global_position.x)
	var zoom_t: float = clampf(inverse_lerp(min_separation, max_separation, separation), 0.0, 1.0)

	var target_z: float = lerpf(min_zoom_z, max_zoom_z, zoom_t)
	var target_y: float = lerpf(min_cam_y, max_cam_y, zoom_t)
	return Vector3(mid_x, target_y, target_z)
