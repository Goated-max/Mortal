class_name FighterController
extends Node3D
## Core 2.5D fighter runtime (fixed 60 Hz logic, Z = 0 plane).
## Drives a child FighterRig visually while keeping combat, hitboxes, hurtboxes,
## frame data, dash, specials, super meter, and state transitions decoupled from rendering.

signal health_changed(new_hp: int, max_hp: int)
signal super_meter_changed(new_meter: float, max_meter: float)
signal move_started(move: MoveData)
signal dash_started(is_forward: bool)
signal projectile_requested(owner_idx: int, origin_xy: Vector2, facing: float, move: MoveData)

const MAX_HP: int = 1000
const MAX_METER: float = 100.0
const HIT_FLASH_SEC: float = 3.0 / 60.0  # Crisp 3-frame impact flash at 60 Hz
const GRAVITY: float = 24.0
const JUMP_VELOCITY: float = 9.4
const WALK_FORWARD_SPEED: float = 3.55
const WALK_BACK_SPEED: float = 2.75
const DASH_FORWARD_SPEED: float = 9.2
const DASH_BACK_SPEED: float = 7.8
const DASH_FORWARD_FRAMES: int = 11
const DASH_BACK_FRAMES: int = 13
const DASH_COOLDOWN_FRAMES: int = 8
const KNOCKDOWN_FRAMES: int = 44
const FIXED_DT: float = 1.0 / 60.0

@export var player_index: int = 0
@export var rig: Node3D

var fsm: FighterStateMachine = FighterStateMachine.new()
var buffer: InputBuffer = InputBuffer.new(7)

var health: int = MAX_HP
var super_meter: float = 0.0
var facing: float = 1.0  # +1 faces +X (right), -1 faces -X (left)
var velocity: Vector2 = Vector2.ZERO
var current_move: MoveData = null
var move_connected: bool = false
var move_was_blocked: bool = false
var _projectile_spawned: bool = false
var combo_count: int = 0
var combat_frame: int = 0

var _move_axis: float = 0.0
var _crouch_held: bool = false
var _block_held: bool = false
var _controls_enabled: bool = false
var _dash_cooldown: int = 0
var _hit_flash_color: Color = Color(1.0, 0.85, 0.35, 1.0)
var _block_flash_color: Color = Color(0.55, 0.9, 1.0, 1.0)
var _super_flash_color: Color = Color(1.0, 0.92, 0.45, 1.0)


func reset_for_round(spawn_x: float, start_facing: float, clear_meter: bool = false) -> void:
	position = Vector3(spawn_x, 0.0, 0.0)
	facing = start_facing
	rotation = Vector3(0.0, -PI * 0.5 if facing > 0.0 else PI * 0.5, 0.0)
	velocity = Vector2.ZERO
	health = MAX_HP
	if clear_meter:
		super_meter = 0.0
	current_move = null
	move_connected = false
	move_was_blocked = false
	_projectile_spawned = false
	combo_count = 0
	_dash_cooldown = 0
	buffer.clear()
	_move_axis = 0.0
	_crouch_held = false
	_block_held = false
	fsm.transition_to(FighterStateMachine.State.IDLE, 0, true)
	health_changed.emit(health, MAX_HP)
	super_meter_changed.emit(super_meter, MAX_METER)
	if is_instance_valid(rig) and rig.has_method("play_idle_anim"):
		rig.play_idle_anim()


func add_meter(amount: float) -> void:
	if amount <= 0.0:
		return
	var updated: float = minf(MAX_METER, super_meter + amount)
	if not is_equal_approx(updated, super_meter):
		super_meter = updated
		super_meter_changed.emit(super_meter, MAX_METER)


func spend_meter(amount: float) -> bool:
	if super_meter + 0.01 < amount:
		return false
	super_meter = maxf(0.0, super_meter - amount)
	super_meter_changed.emit(super_meter, MAX_METER)
	return true


func set_controls_enabled(enabled: bool) -> void:
	_controls_enabled = enabled
	if not enabled:
		_move_axis = 0.0
		_crouch_held = false
		_block_held = false
		buffer.clear()


func set_move_input(axis: float) -> void:
	_move_axis = clampf(axis, -1.0, 1.0)


func set_crouch_held(held: bool) -> void:
	_crouch_held = held


func set_block_held(held: bool) -> void:
	_block_held = held


func queue_attack(move_id: StringName) -> void:
	if not _controls_enabled:
		return
	var move: MoveData = MoveLibrary.get_move(move_id)
	if move == null:
		return
	if move.meter_cost > 0.0 and super_meter + 0.01 < move.meter_cost:
		return
	buffer.push(move_id, combat_frame)


func queue_dash(world_dir: float) -> void:
	if not _controls_enabled or _dash_cooldown > 0 or not is_grounded():
		return
	var is_fwd: bool = (world_dir * facing) >= 0.0
	if fsm.can_act():
		_start_dash(is_fwd)


func queue_jump() -> void:
	if _controls_enabled:
		buffer.push(&"jump", combat_frame)


func set_facing(new_facing: float) -> void:
	if new_facing == facing:
		return
	facing = new_facing
	rotation.y = -PI * 0.5 if facing > 0.0 else PI * 0.5


func get_hurtbox() -> Rect2:
	var h: float = 1.75
	var w: float = 0.68
	if fsm.current_state == FighterStateMachine.State.CROUCH:
		h = 1.18
	elif fsm.current_state == FighterStateMachine.State.KNOCKDOWN or fsm.current_state == FighterStateMachine.State.KO:
		h = 0.45
		w = 1.25
	return CombatBox.make_rect(position.x, position.y, facing, Vector2(0.0, h * 0.5), Vector2(w, h))


func get_active_hitbox() -> Rect2:
	if not fsm.is_attack() or current_move == null or move_connected or current_move.spawns_projectile:
		return Rect2()
	if not current_move.is_active_at(fsm.state_frame):
		return Rect2()
	return CombatBox.make_rect(
		position.x,
		position.y,
		facing,
		current_move.hitbox_offset,
		current_move.hitbox_size
	)


func get_pushbox_half_width() -> float:
	return 0.44


func is_grounded() -> bool:
	return position.y <= 0.001


func can_guard_attack(attack_height: MoveData.AttackHeight) -> bool:
	if fsm.current_state in [
		FighterStateMachine.State.HITSTUN,
		FighterStateMachine.State.KNOCKDOWN,
		FighterStateMachine.State.FINISH_STUN,
		FighterStateMachine.State.KO,
		FighterStateMachine.State.VICTORY,
	]:
		return false
	if fsm.is_attack() or fsm.is_dash() or fsm.current_state == FighterStateMachine.State.JUMP:
		return false

	# Dedicated block button guards high/mid standing and low/mid crouching.
	if _block_held:
		if attack_height == MoveData.AttackHeight.LOW:
			return _crouch_held
		return true

	# Classic auto-guard when walking back (blocks high/mid only).
	var holding_back: bool = (_move_axis * facing) < -0.25
	if holding_back and attack_height != MoveData.AttackHeight.LOW:
		return true

	return false


func receive_attack(move: MoveData, attacker_facing: float, allow_finish_stun: bool = false) -> bool:
	var was_finishing: bool = (fsm.current_state == FighterStateMachine.State.FINISH_STUN)
	var blocked: bool = false if was_finishing else can_guard_attack(move.attack_height)
	current_move = null
	move_connected = false
	_projectile_spawned = false

	if blocked:
		var chip: int = move.chip_damage
		health = maxi(1, health - chip)
		velocity.x = attacker_facing * move.block_pushback_x
		fsm.transition_to(FighterStateMachine.State.BLOCKSTUN, move.blockstun_frames, true)
		add_meter(move.meter_gain_block * 1.15)
		if is_instance_valid(rig) and rig.has_method("trigger_flash"):
			rig.trigger_flash(_block_flash_color, HIT_FLASH_SEC)
	else:
		combo_count += 1
		health = maxi(0, health - move.damage)
		velocity.x = attacker_facing * move.knockback_x
		if move.launch_y > 0.0:
			velocity.y = move.launch_y
		if health <= 0:
			if allow_finish_stun and not was_finishing:
				velocity.y = 0.0
				velocity.x = attacker_facing * 1.6
				fsm.transition_to(FighterStateMachine.State.FINISH_STUN, 0, true)
			else:
				velocity.y = maxf(velocity.y, 3.4)
				velocity.x = attacker_facing * maxf(move.knockback_x, 4.2)
				fsm.transition_to(FighterStateMachine.State.KO, 0, true)
		elif move.causes_knockdown:
			fsm.transition_to(FighterStateMachine.State.KNOCKDOWN, KNOCKDOWN_FRAMES, true)
		else:
			fsm.transition_to(FighterStateMachine.State.HITSTUN, move.hitstun_frames, true)
		add_meter(move.meter_gain_hit * 0.72)
		if is_instance_valid(rig) and rig.has_method("trigger_flash"):
			rig.trigger_flash(_hit_flash_color, HIT_FLASH_SEC)

	health_changed.emit(health, MAX_HP)
	return blocked


func set_finish_stun() -> void:
	_controls_enabled = false
	current_move = null
	velocity = Vector2.ZERO
	fsm.transition_to(FighterStateMachine.State.FINISH_STUN, 0, true)


func set_victory() -> void:
	_controls_enabled = false
	current_move = null
	velocity = Vector2.ZERO
	fsm.transition_to(FighterStateMachine.State.VICTORY, 0, true)


func set_ko() -> void:
	_controls_enabled = false
	current_move = null
	fsm.transition_to(FighterStateMachine.State.KO, 0, true)


func step_combat(arena_half_width: float) -> void:
	combat_frame += 1
	fsm.tick()
	buffer.prune(combat_frame)
	if _dash_cooldown > 0:
		_dash_cooldown -= 1

	if fsm.current_state in [FighterStateMachine.State.KO, FighterStateMachine.State.VICTORY]:
		_integrate_physics(arena_half_width, 10.0)
		_update_visual_pose()
		return

	if fsm.current_state == FighterStateMachine.State.FINISH_STUN:
		_integrate_physics(arena_half_width, 14.0)
		_update_visual_pose()
		return

	# Timed stun / recovery state exits.
	if fsm.current_state == FighterStateMachine.State.HITSTUN:
		if fsm.is_duration_complete():
			combo_count = 0
			fsm.transition_to(FighterStateMachine.State.IDLE)
	elif fsm.current_state == FighterStateMachine.State.BLOCKSTUN:
		if fsm.is_duration_complete():
			fsm.transition_to(FighterStateMachine.State.IDLE)
	elif fsm.current_state == FighterStateMachine.State.KNOCKDOWN:
		if fsm.is_duration_complete() and is_grounded():
			combo_count = 0
			fsm.transition_to(FighterStateMachine.State.IDLE)
	elif fsm.is_dash():
		if _controls_enabled:
			var dash_atk: StringName = buffer.consume_any_attack(combat_frame)
			if dash_atk != &"" and _try_start_move(dash_atk):
				_integrate_physics(arena_half_width, 0.0)
				_update_visual_pose()
				return
		if fsm.is_duration_complete():
			velocity.x = 0.0
			fsm.transition_to(FighterStateMachine.State.IDLE)

	# Attack progression, projectile spawn & combo-cancel windows.
	if fsm.is_attack() and current_move != null:
		if current_move.spawns_projectile and not _projectile_spawned and fsm.state_frame >= current_move.startup_frames:
			_projectile_spawned = true
			var origin_xy := Vector2(
				position.x + facing * current_move.hitbox_offset.x,
				position.y + current_move.hitbox_offset.y
			)
			projectile_requested.emit(player_index, origin_xy, facing, current_move)

		if fsm.state_frame < current_move.startup_frames + current_move.active_frames:
			velocity.x = facing * current_move.forward_lunge_speed
		else:
			velocity.x = move_toward(velocity.x, 0.0, 14.0 * FIXED_DT)

		if move_connected and current_move.can_cancel_at(fsm.state_frame):
			var next_move: StringName = buffer.consume_allowed(current_move.cancel_into, combat_frame)
			if next_move != &"" and _try_start_move(next_move):
				_integrate_physics(arena_half_width, 0.0)
				_update_visual_pose()
				return

		if fsm.is_duration_complete():
			current_move = null
			move_connected = false
			move_was_blocked = false
			_projectile_spawned = false
			fsm.transition_to(FighterStateMachine.State.IDLE)

	# Actionable grounded states.
	if _controls_enabled and fsm.can_act() and is_grounded():
		var buffered_attack: StringName = buffer.consume_any_attack(combat_frame)
		if buffered_attack != &"" and _try_start_move(buffered_attack):
			pass
		elif buffer.consume_jump(combat_frame):
			velocity.y = JUMP_VELOCITY
			velocity.x = _move_axis * WALK_FORWARD_SPEED * 0.9
			fsm.transition_to(FighterStateMachine.State.JUMP)
		elif _block_held:
			velocity.x = 0.0
			fsm.transition_to(FighterStateMachine.State.BLOCK)
		elif _crouch_held:
			velocity.x = 0.0
			fsm.transition_to(FighterStateMachine.State.CROUCH)
		elif absf(_move_axis) > 0.15:
			var rel: float = _move_axis * facing
			if rel > 0.0:
				velocity.x = _move_axis * WALK_FORWARD_SPEED
				fsm.transition_to(FighterStateMachine.State.WALK_FORWARD)
			else:
				velocity.x = _move_axis * WALK_BACK_SPEED
				fsm.transition_to(FighterStateMachine.State.WALK_BACK)
		else:
			velocity.x = 0.0
			fsm.transition_to(FighterStateMachine.State.IDLE)

	var friction: float = 0.0
	if fsm.current_state in [FighterStateMachine.State.HITSTUN, FighterStateMachine.State.BLOCKSTUN, FighterStateMachine.State.KNOCKDOWN]:
		friction = 12.0
	_integrate_physics(arena_half_width, friction)

	if fsm.current_state == FighterStateMachine.State.JUMP and is_grounded() and velocity.y <= 0.0:
		fsm.transition_to(FighterStateMachine.State.IDLE)

	_update_visual_pose()


func _start_dash(is_forward: bool) -> void:
	_dash_cooldown = DASH_COOLDOWN_FRAMES + (DASH_FORWARD_FRAMES if is_forward else DASH_BACK_FRAMES)
	current_move = null
	move_connected = false
	_projectile_spawned = false
	if is_forward:
		velocity.x = facing * DASH_FORWARD_SPEED
		fsm.transition_to(FighterStateMachine.State.DASH_FORWARD, DASH_FORWARD_FRAMES, true)
	else:
		velocity.x = -facing * DASH_BACK_SPEED
		fsm.transition_to(FighterStateMachine.State.DASH_BACK, DASH_BACK_FRAMES, true)
	dash_started.emit(is_forward)


func _try_start_move(move_id: StringName) -> bool:
	var move: MoveData = MoveLibrary.get_move(move_id)
	if move == null:
		return false
	if move.meter_cost > 0.0 and not spend_meter(move.meter_cost):
		return false
	current_move = move
	move_connected = false
	move_was_blocked = false
	_projectile_spawned = false
	fsm.transition_to(FighterStateMachine.state_for_move(move_id), move.total_frames(), true)
	if move.move_id == &"super_attack" and is_instance_valid(rig) and rig.has_method("trigger_flash"):
		rig.trigger_flash(_super_flash_color, 0.14)
	move_started.emit(move)
	return true


func _integrate_physics(arena_half_width: float, ground_friction: float) -> void:
	if ground_friction > 0.0 and is_grounded():
		velocity.x = move_toward(velocity.x, 0.0, ground_friction * FIXED_DT)

	position.x += velocity.x * FIXED_DT
	position.y += velocity.y * FIXED_DT

	if position.y > 0.0 or velocity.y > 0.0:
		velocity.y -= GRAVITY * FIXED_DT
	if position.y <= 0.0:
		position.y = 0.0
		if velocity.y < 0.0:
			velocity.y = 0.0

	position.x = clampf(position.x, -arena_half_width, arena_half_width)
	position.z = 0.0


func _update_visual_pose() -> void:
	if not is_instance_valid(rig):
		return

	var st: FighterStateMachine.State = fsm.current_state
	if rig.has_method("is_using_external_glb") and rig.is_using_external_glb():
		rig.play_state_clip(_clip_key_for_state(st), 0.10)
		return

	if not rig.has_method("apply_pose"):
		return
	if st == FighterStateMachine.State.IDLE:
		rig.play_idle_anim()
		return

	var t: float = float(fsm.state_frame) * FIXED_DT
	match st:
		FighterStateMachine.State.WALK_FORWARD:
			var s: float = sin(t * 11.0)
			rig.apply_pose(
				Vector3(0, 0.87 + absf(s) * 0.03, 0),
				Vector3(-0.14, 0, 0),
				Vector3(0.10, 0, 0),
				Vector3(0.65, 0, 0), Vector3(1.55, 0, 0),
				Vector3(0.90, 0, 0), Vector3(1.38, 0, 0),
				Vector3(0.15 + s * 0.42, 0, 0), Vector3(-0.28 - maxf(0.0, s) * 0.35, 0, 0),
				Vector3(0.15 - s * 0.42, 0, 0), Vector3(-0.28 - maxf(0.0, -s) * 0.35, 0, 0),
				0.35
			)
		FighterStateMachine.State.WALK_BACK:
			var s: float = sin(t * 9.5)
			rig.apply_pose(
				Vector3(0, 0.88 + absf(s) * 0.025, 0),
				Vector3(0.05, 0, 0),
				Vector3(-0.04, 0, 0),
				Vector3(0.75, 0, 0), Vector3(1.65, 0, 0),
				Vector3(0.92, 0, 0), Vector3(1.50, 0, 0),
				Vector3(0.12 - s * 0.34, 0, 0), Vector3(-0.22, 0, 0),
				Vector3(0.12 + s * 0.34, 0, 0), Vector3(-0.22, 0, 0),
				0.35
			)
		FighterStateMachine.State.DASH_FORWARD:
			rig.apply_pose(
				Vector3(0, 0.78, -0.06),
				Vector3(-0.46, 0, 0),
				Vector3(0.32, 0, 0),
				Vector3(-0.35, 0, 0), Vector3(0.85, 0, 0),
				Vector3(0.85, 0, 0), Vector3(1.35, 0, 0),
				Vector3(0.72, 0, 0), Vector3(-0.68, 0, 0),
				Vector3(-0.42, 0, 0), Vector3(-0.32, 0, 0),
				0.65
			)
		FighterStateMachine.State.DASH_BACK:
			rig.apply_pose(
				Vector3(0, 0.82, 0.08),
				Vector3(0.28, 0, 0),
				Vector3(-0.22, 0, 0),
				Vector3(0.95, 0, 0), Vector3(1.45, 0, 0),
				Vector3(0.75, 0, 0), Vector3(1.55, 0, 0),
				Vector3(0.45, 0, 0), Vector3(-0.75, 0, 0),
				Vector3(-0.22, 0, 0), Vector3(-0.38, 0, 0),
				0.65
			)
		FighterStateMachine.State.CROUCH:
			rig.apply_pose(
				Vector3(0, 0.56, 0),
				Vector3(-0.24, 0, 0),
				Vector3(0.22, 0, 0),
				Vector3(0.65, 0, 0), Vector3(1.65, 0, 0),
				Vector3(0.85, 0, 0), Vector3(1.45, 0, 0),
				Vector3(0.95, 0, 0), Vector3(-1.65, 0, 0),
				Vector3(0.78, 0, 0), Vector3(-1.45, 0, 0),
				0.42
			)
		FighterStateMachine.State.JUMP:
			rig.apply_pose(
				Vector3(0, 0.94, 0),
				Vector3(-0.18, 0, 0),
				Vector3(0.10, 0, 0),
				Vector3(0.45, 0, 0), Vector3(1.30, 0, 0),
				Vector3(1.05, 0, 0), Vector3(1.20, 0, 0),
				Vector3(0.85, 0, 0), Vector3(-1.15, 0, 0),
				Vector3(0.32, 0, 0), Vector3(-0.55, 0, 0),
				0.38
			)
		FighterStateMachine.State.BLOCK, FighterStateMachine.State.BLOCKSTUN:
			var push: float = 0.14 if st == FighterStateMachine.State.BLOCKSTUN else 0.0
			rig.apply_pose(
				Vector3(0, 0.80, push),
				Vector3(0.08, 0, 0),
				Vector3(-0.08, 0, 0),
				Vector3(1.25, 0.25, 0), Vector3(1.80, 0, 0),
				Vector3(1.25, -0.25, 0), Vector3(1.80, 0, 0),
				Vector3(0.28, 0, 0), Vector3(-0.46, 0, 0),
				Vector3(0.18, 0, 0), Vector3(-0.34, 0, 0),
				0.58
			)
		FighterStateMachine.State.LIGHT_PUNCH:
			var ext: bool = current_move != null and fsm.state_frame >= current_move.startup_frames and fsm.state_frame < current_move.startup_frames + current_move.active_frames + 2
			rig.apply_pose(
				Vector3(0, 0.86, 0),
				Vector3(-0.14, 0.35 if ext else -0.15, 0),
				Vector3(0.08, -0.25 if ext else 0.1, 0),
				Vector3(1.65 if ext else 0.52, 0, 0), Vector3(0.08 if ext else 1.75, 0, 0),
				Vector3(0.75, 0, 0), Vector3(1.55, 0, 0),
				Vector3(0.22, 0, 0), Vector3(-0.32, 0, 0),
				Vector3(0.12, 0, 0), Vector3(-0.22, 0, 0),
				0.65
			)
		FighterStateMachine.State.HEAVY_PUNCH:
			var ext: bool = current_move != null and fsm.state_frame >= current_move.startup_frames and fsm.state_frame < current_move.startup_frames + current_move.active_frames + 3
			rig.apply_pose(
				Vector3(0, 0.84, -0.06 if ext else 0.05),
				Vector3(-0.26 if ext else -0.08, -0.45 if ext else 0.38, 0),
				Vector3(0.15, 0.30 if ext else -0.22, 0),
				Vector3(0.68, 0, 0), Vector3(1.60, 0, 0),
				Vector3(1.75 if ext else 0.25, 0, 0), Vector3(0.06 if ext else 1.75, 0, 0),
				Vector3(0.38, 0, 0), Vector3(-0.42, 0, 0),
				Vector3(-0.08, 0, 0), Vector3(-0.18, 0, 0),
				0.55
			)
		FighterStateMachine.State.LIGHT_KICK:
			var ext: bool = current_move != null and fsm.state_frame >= current_move.startup_frames and fsm.state_frame < current_move.startup_frames + current_move.active_frames + 2
			rig.apply_pose(
				Vector3(0, 0.82, 0),
				Vector3(0.10 if ext else -0.08, -0.22, 0),
				Vector3(-0.06, 0.14, 0),
				Vector3(0.68, 0, 0), Vector3(1.50, 0, 0),
				Vector3(0.82, 0, 0), Vector3(1.42, 0, 0),
				Vector3(1.38 if ext else 0.45, 0, 0), Vector3(-0.08 if ext else -0.85, 0, 0),
				Vector3(0.10, 0, 0), Vector3(-0.22, 0, 0),
				0.62
			)
		FighterStateMachine.State.HEAVY_KICK:
			var ext: bool = current_move != null and fsm.state_frame >= current_move.startup_frames and fsm.state_frame < current_move.startup_frames + current_move.active_frames + 4
			rig.apply_pose(
				Vector3(0, 0.86, 0),
				Vector3(0.36 if ext else -0.10, 0.35 if ext else -0.28, 0),
				Vector3(-0.22, -0.20, 0),
				Vector3(0.35, 0, 0), Vector3(1.20, 0, 0),
				Vector3(0.95, 0, 0), Vector3(1.25, 0, 0),
				Vector3(0.08, 0, 0), Vector3(-0.18, 0, 0),
				Vector3(1.78 if ext else 0.58, 0, 0), Vector3(-0.05 if ext else -1.15, 0, 0),
				0.55
			)
		FighterStateMachine.State.SPECIAL_1:
			var cast: bool = current_move != null and fsm.state_frame >= current_move.startup_frames - 2 and fsm.state_frame < current_move.startup_frames + 8
			rig.apply_pose(
				Vector3(0, 0.84, -0.05 if cast else 0.06),
				Vector3(-0.24 if cast else 0.08, 0, 0),
				Vector3(0.18 if cast else -0.06, 0, 0),
				Vector3(1.62 if cast else 0.30, 0.14, 0), Vector3(0.08 if cast else 1.55, 0, 0),
				Vector3(1.62 if cast else 0.30, -0.14, 0), Vector3(0.08 if cast else 1.55, 0, 0),
				Vector3(0.36, 0, 0), Vector3(-0.52, 0, 0),
				Vector3(-0.12, 0, 0), Vector3(-0.26, 0, 0),
				0.58
			)
		FighterStateMachine.State.SPECIAL_2:
			var ext: bool = current_move != null and fsm.state_frame >= current_move.startup_frames and fsm.state_frame < current_move.startup_frames + current_move.active_frames + 3
			rig.apply_pose(
				Vector3(0, 0.80, -0.08 if ext else 0.04),
				Vector3(-0.38 if ext else -0.10, -0.52 if ext else 0.32, 0),
				Vector3(0.26, 0.34, 0),
				Vector3(-0.30, 0, 0), Vector3(0.90, 0, 0),
				Vector3(1.82 if ext else 0.45, 0, 0), Vector3(0.12 if ext else 1.70, 0, 0),
				Vector3(0.75, 0, 0), Vector3(-0.85, 0, 0),
				Vector3(-0.25, 0, 0), Vector3(-0.28, 0, 0),
				0.62
			)
		FighterStateMachine.State.SUPER_ATTACK:
			var ext: bool = current_move != null and fsm.state_frame >= current_move.startup_frames and fsm.state_frame < current_move.startup_frames + current_move.active_frames + 4
			rig.apply_pose(
				Vector3(0, 0.94 if ext else 0.72, -0.06 if ext else 0.04),
				Vector3(-0.18 if ext else -0.35, 0.42 if ext else -0.45, 0),
				Vector3(-0.08, -0.25, 0),
				Vector3(2.35 if ext else 0.45, 0, -0.22), Vector3(0.14 if ext else 1.75, 0, 0),
				Vector3(2.35 if ext else 0.45, 0, 0.22), Vector3(0.14 if ext else 1.75, 0, 0),
				Vector3(0.65 if ext else 0.55, 0, 0), Vector3(-0.95 if ext else -0.95, 0, 0),
				Vector3(-0.25, 0, 0), Vector3(-0.22, 0, 0),
				0.62
			)
		FighterStateMachine.State.HITSTUN:
			rig.apply_pose(
				Vector3(0, 0.82, 0.12),
				Vector3(0.42, 0.10, 0),
				Vector3(0.28, -0.08, 0),
				Vector3(0.18, 0, -0.35), Vector3(0.55, 0, 0),
				Vector3(0.18, 0, 0.35), Vector3(0.55, 0, 0),
				Vector3(0.22, 0, 0), Vector3(-0.42, 0, 0),
				Vector3(-0.08, 0, 0), Vector3(-0.26, 0, 0),
				0.55
			)
		FighterStateMachine.State.FINISH_STUN:
			var sway: float = sin(t * 4.2)
			rig.apply_pose(
				Vector3(0, 0.74, 0.05),
				Vector3(0.18 + sway * 0.10, sway * 0.22, sway * 0.14),
				Vector3(0.32, -sway * 0.18, 0),
				Vector3(0.12, 0, -0.28), Vector3(0.42, 0, 0),
				Vector3(0.12, 0, 0.28), Vector3(0.42, 0, 0),
				Vector3(0.38, 0, 0), Vector3(-0.62, 0, 0),
				Vector3(0.28, 0, 0), Vector3(-0.50, 0, 0),
				0.24
			)
		FighterStateMachine.State.KNOCKDOWN, FighterStateMachine.State.KO:
			rig.apply_pose(
				Vector3(0, 0.22, 0.12),
				Vector3(1.48, 0, 0),
				Vector3(0.22, 0, 0),
				Vector3(-0.2, 0, -0.55), Vector3(0.3, 0, 0),
				Vector3(-0.2, 0, 0.55), Vector3(0.3, 0, 0),
				Vector3(0.12, 0, 0), Vector3(-0.18, 0, 0),
				Vector3(0.05, 0, 0), Vector3(-0.12, 0, 0),
				0.28
			)
		FighterStateMachine.State.VICTORY:
			rig.apply_pose(
				Vector3(0, 0.92, 0),
				Vector3(0.06, 0, 0),
				Vector3(-0.06, 0, 0),
				Vector3(2.85, 0, -0.25), Vector3(0.22, 0, 0),
				Vector3(2.85, 0, 0.25), Vector3(0.22, 0, 0),
				Vector3(0.08, 0, 0), Vector3(-0.14, 0, 0),
				Vector3(0.08, 0, 0), Vector3(-0.14, 0, 0),
				0.25
			)


func _clip_key_for_state(st: FighterStateMachine.State) -> StringName:
	match st:
		FighterStateMachine.State.IDLE:
			return &"IDLE"
		FighterStateMachine.State.WALK_FORWARD:
			return &"WALK_FORWARD"
		FighterStateMachine.State.WALK_BACK:
			return &"WALK_BACK"
		FighterStateMachine.State.DASH_FORWARD:
			return &"DASH_FORWARD"
		FighterStateMachine.State.DASH_BACK:
			return &"DASH_BACK"
		FighterStateMachine.State.CROUCH:
			return &"CROUCH"
		FighterStateMachine.State.JUMP:
			return &"JUMP"
		FighterStateMachine.State.LIGHT_PUNCH:
			return &"LP"
		FighterStateMachine.State.HEAVY_PUNCH:
			return &"HP"
		FighterStateMachine.State.LIGHT_KICK:
			return &"LK"
		FighterStateMachine.State.HEAVY_KICK:
			return &"HK"
		FighterStateMachine.State.SPECIAL_1:
			return &"SP1"
		FighterStateMachine.State.SPECIAL_2:
			return &"SP2"
		FighterStateMachine.State.SUPER_ATTACK:
			return &"SUPER"
		FighterStateMachine.State.BLOCK, FighterStateMachine.State.BLOCKSTUN:
			return &"BLOCK"
		FighterStateMachine.State.HITSTUN, FighterStateMachine.State.KNOCKDOWN:
			return &"HITSTUN"
		FighterStateMachine.State.FINISH_STUN:
			return &"FINISH_STUN"
		FighterStateMachine.State.KO:
			return &"KO"
		FighterStateMachine.State.VICTORY:
			return &"VICTORY"
		_:
			return &"IDLE"
