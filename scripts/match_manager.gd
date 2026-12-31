class_name MatchManager
extends Node
## Orchestrates the 2.5D fighting match loop at a fixed 60 Hz physics tick.
## Handles auto-facing, corner-safe X/Y pushboxes, double-tap dashes, projectiles,
## Super Meter, and the match-point "FINISH HIM!" window.

signal move_input(player_index: int, axis: float)
signal attack_pressed(player_index: int, move_id: StringName)
signal block_held(player_index: int, held: bool)
signal health_changed(player_index: int, current_hp: int, max_hp: int)
signal super_meter_changed(player_index: int, current_meter: float, max_meter: float)
signal round_state_changed(state_name: String, round_number: int, p1_rounds: int, p2_rounds: int, timer_sec: int, winner: int)
signal combo_updated(attacker_index: int, hit_count: int)

enum MatchState {
	TITLE,
	PRE_ROUND,
	FIGHTING,
	FINISH_HIM,
	ROUND_OVER,
	MATCH_OVER,
}

const ARENA_HALF_WIDTH: float = 5.0
const SPAWN_OFFSET_X: float = 1.95
const ROUND_TIME_SEC: int = 99
const ROUNDS_TO_WIN: int = 2
const PRE_ROUND_FRAMES: int = 60
const FINISH_HIM_FRAMES: int = 180
const ROUND_OVER_FRAMES: int = 120
const KO_HITSTOP_FRAMES: int = 8
const KO_SHAKE_AMOUNT: float = 0.28
const DOUBLE_TAP_WINDOW_FRAMES: int = 16
const FIXED_DT: float = 1.0 / 60.0

@export var player_1: FighterController
@export var player_2: FighterController
@export var camera_rig: Camera3D
@export var hit_fx: HitFxManager
@export var projectiles: ProjectileManager
@export var audio: AudioManager
@export var p2_ai_enabled: bool = true

var match_state: MatchState = MatchState.TITLE
var round_number: int = 1
var p1_rounds: int = 0
var p2_rounds: int = 0
var timer_sec: int = ROUND_TIME_SEC
var last_winner: int = -1  # 0 = P1, 1 = P2, -1 = draw / none

var _state_frames: int = 0
var _global_frame: int = 0
var _timer_accum: float = 0.0
var _hitstop_frames: int = 0
var _finish_winner: int = -1
var _ai: AIController = AIController.new()
var _last_p1_axis: float = 0.0
var _last_p1_block: bool = false
var _last_p1_combo_taken: int = 0
var _last_p2_combo_taken: int = 0
var _touch_p1_axis: float = 0.0
var _touch_p1_crouch: bool = false
var _touch_p1_block: bool = false
var _last_kb_tap_dir: int = 0
var _last_kb_tap_frame: int = -999


func _ready() -> void:
	_ensure_input_actions()
	if is_instance_valid(player_1):
		player_1.health_changed.connect(_on_p1_health_changed)
		player_1.super_meter_changed.connect(_on_p1_meter_changed)
		player_1.move_started.connect(_on_move_started)
		player_1.dash_started.connect(_on_dash_started)
		player_1.projectile_requested.connect(_on_projectile_requested)
	if is_instance_valid(player_2):
		player_2.health_changed.connect(_on_p2_health_changed)
		player_2.super_meter_changed.connect(_on_p2_meter_changed)
		player_2.move_started.connect(_on_move_started)
		player_2.dash_started.connect(_on_dash_started)
		player_2.projectile_requested.connect(_on_projectile_requested)
	if is_instance_valid(player_1) and is_instance_valid(player_2):
		return_to_title()


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(player_1) or not is_instance_valid(player_2):
		return

	_global_frame += 1

	if match_state != MatchState.TITLE:
		_poll_keyboard_p1()

	if _hitstop_frames > 0:
		_hitstop_frames -= 1
		return

	_state_frames += 1

	match match_state:
		MatchState.TITLE:
			player_1.step_combat(ARENA_HALF_WIDTH)
			player_2.step_combat(ARENA_HALF_WIDTH)
			_update_facing()

		MatchState.PRE_ROUND:
			player_1.step_combat(ARENA_HALF_WIDTH)
			player_2.step_combat(ARENA_HALF_WIDTH)
			_update_facing()
			if _state_frames >= PRE_ROUND_FRAMES:
				match_state = MatchState.FIGHTING
				_state_frames = 0
				player_1.set_controls_enabled(true)
				player_2.set_controls_enabled(true)
				if is_instance_valid(audio):
					audio.play_fight()
				_emit_round_state()

		MatchState.FIGHTING:
			if p2_ai_enabled:
				_ai.update(player_2, player_1)

			player_1.step_combat(ARENA_HALF_WIDTH)
			player_2.step_combat(ARENA_HALF_WIDTH)
			_resolve_pushboxes()
			_update_facing()
			_resolve_hitboxes(true)
			_resolve_projectiles(true)
			_sync_combo_signals()

			_timer_accum += FIXED_DT
			if _timer_accum >= 1.0:
				_timer_accum -= 1.0
				timer_sec = maxi(0, timer_sec - 1)
				_emit_round_state()

			if player_1.health <= 0 or player_2.health <= 0:
				var winner: int = _determine_ko_winner()
				if winner != -1 and _is_match_point(winner):
					_enter_finish_him(winner)
				else:
					_finish_round(winner)
			elif timer_sec <= 0:
				_finish_round(_determine_time_winner())

		MatchState.FINISH_HIM:
			var attacker: FighterController = player_1 if _finish_winner == 0 else player_2
			var loser: FighterController = player_2 if _finish_winner == 0 else player_1
			if _finish_winner == 1 and p2_ai_enabled:
				_ai.update(player_2, player_1)

			player_1.step_combat(ARENA_HALF_WIDTH)
			player_2.step_combat(ARENA_HALF_WIDTH)
			_resolve_pushboxes()
			_update_facing()
			_resolve_hitboxes(false)
			_resolve_projectiles(false)

			if loser.fsm.current_state == FighterStateMachine.State.KO or _state_frames >= FINISH_HIM_FRAMES:
				if loser.fsm.current_state != FighterStateMachine.State.KO:
					loser.set_ko()
				_finish_round(_finish_winner)
			else:
				attacker.set_controls_enabled(true)

		MatchState.ROUND_OVER:
			player_1.step_combat(ARENA_HALF_WIDTH)
			player_2.step_combat(ARENA_HALF_WIDTH)
			if _state_frames >= ROUND_OVER_FRAMES:
				if p1_rounds >= ROUNDS_TO_WIN or p2_rounds >= ROUNDS_TO_WIN:
					match_state = MatchState.MATCH_OVER
					_state_frames = 0
					_emit_round_state()
				else:
					round_number += 1
					_start_round(false)

		MatchState.MATCH_OVER:
			player_1.step_combat(ARENA_HALF_WIDTH)
			player_2.step_combat(ARENA_HALF_WIDTH)


# --- Clean external input & flow hooks ---

func start_match(ai_enabled: bool) -> void:
	p2_ai_enabled = ai_enabled
	_play_click()
	_start_new_match()


func return_to_title() -> void:
	match_state = MatchState.TITLE
	_state_frames = 0
	_hitstop_frames = 0
	_timer_accum = 0.0
	round_number = 1
	p1_rounds = 0
	p2_rounds = 0
	last_winner = -1
	_finish_winner = -1
	timer_sec = ROUND_TIME_SEC
	_last_p1_combo_taken = 0
	_last_p2_combo_taken = 0
	_touch_p1_axis = 0.0
	_touch_p1_crouch = false
	_touch_p1_block = false
	_ai.reset()
	if is_instance_valid(projectiles):
		projectiles.clear_all()
	if is_instance_valid(player_1) and is_instance_valid(player_2):
		player_1.set_controls_enabled(false)
		player_2.set_controls_enabled(false)
		player_1.reset_for_round(-SPAWN_OFFSET_X, 1.0, true)
		player_2.reset_for_round(SPAWN_OFFSET_X, -1.0, true)
	combo_updated.emit(0, 0)
	combo_updated.emit(1, 0)
	_emit_round_state()


func restart_match() -> void:
	_play_click()
	_start_new_match()


func set_ai_enabled(enabled: bool) -> void:
	p2_ai_enabled = enabled
	_play_click()
	if not enabled and is_instance_valid(player_2):
		player_2.set_move_input(0.0)
		player_2.set_block_held(false)
		player_2.set_crouch_held(false)


func submit_move_input(player_idx: int, axis: float) -> void:
	if player_idx == 0:
		_touch_p1_axis = clampf(axis, -1.0, 1.0)
	var f: FighterController = _get_fighter(player_idx)
	if f == null:
		return
	f.set_move_input(axis)
	move_input.emit(player_idx, axis)


func submit_dash(player_idx: int, world_dir: float) -> void:
	var f: FighterController = _get_fighter(player_idx)
	if f != null:
		f.queue_dash(world_dir)


func submit_crouch(player_idx: int, held: bool) -> void:
	if player_idx == 0:
		_touch_p1_crouch = held
	var f: FighterController = _get_fighter(player_idx)
	if f != null:
		f.set_crouch_held(held)


func submit_block(player_idx: int, held: bool) -> void:
	if player_idx == 0:
		_touch_p1_block = held
	var f: FighterController = _get_fighter(player_idx)
	if f == null:
		return
	f.set_block_held(held)
	block_held.emit(player_idx, held)


func submit_jump(player_idx: int) -> void:
	var f: FighterController = _get_fighter(player_idx)
	if f != null:
		f.queue_jump()


func submit_attack(player_idx: int, move_id: StringName) -> void:
	var f: FighterController = _get_fighter(player_idx)
	if f == null:
		return
	f.queue_attack(move_id)
	attack_pressed.emit(player_idx, move_id)


func play_ui_click() -> void:
	_play_click()


func get_state_label() -> String:
	match match_state:
		MatchState.TITLE:
			return "TITLE"
		MatchState.PRE_ROUND:
			return "READY"
		MatchState.FIGHTING:
			return "FIGHT"
		MatchState.FINISH_HIM:
			return "FINISH_HIM"
		MatchState.ROUND_OVER:
			var ko: bool = is_instance_valid(player_1) and is_instance_valid(player_2) and (player_1.health <= 0 or player_2.health <= 0)
			return "KO" if ko else "TIME"
		MatchState.MATCH_OVER:
			return "MATCH_OVER"
		_:
			return ""


# --- Internal match & combat resolution ---

func _start_new_match() -> void:
	round_number = 1
	p1_rounds = 0
	p2_rounds = 0
	last_winner = -1
	_finish_winner = -1
	_start_round(true)


func _start_round(clear_meter: bool) -> void:
	match_state = MatchState.PRE_ROUND
	_state_frames = 0
	_timer_accum = 0.0
	_hitstop_frames = 0
	_finish_winner = -1
	timer_sec = ROUND_TIME_SEC
	_last_p1_combo_taken = 0
	_last_p2_combo_taken = 0
	_ai.reset()
	if is_instance_valid(projectiles):
		projectiles.clear_all()
	player_1.set_controls_enabled(false)
	player_2.set_controls_enabled(false)
	player_1.reset_for_round(-SPAWN_OFFSET_X, 1.0, clear_meter)
	player_2.reset_for_round(SPAWN_OFFSET_X, -1.0, clear_meter)
	combo_updated.emit(0, 0)
	combo_updated.emit(1, 0)
	if is_instance_valid(audio):
		audio.play_round_start()
	_emit_round_state()


func _enter_finish_him(winner: int) -> void:
	match_state = MatchState.FINISH_HIM
	_state_frames = 0
	_finish_winner = winner
	last_winner = winner
	if is_instance_valid(projectiles):
		projectiles.clear_all()

	var loser: FighterController = player_2 if winner == 0 else player_1
	var attacker: FighterController = player_1 if winner == 0 else player_2
	loser.set_finish_stun()
	attacker.set_controls_enabled(true)

	if is_instance_valid(audio):
		audio.play_finish_him()
	if is_instance_valid(camera_rig) and camera_rig.has_method("add_shake"):
		camera_rig.add_shake(0.18)
	_emit_round_state()


func _finish_round(winner: int) -> void:
	match_state = MatchState.ROUND_OVER
	_state_frames = 0
	last_winner = winner
	if is_instance_valid(projectiles):
		projectiles.clear_all()
	player_1.set_controls_enabled(false)
	player_2.set_controls_enabled(false)

	var was_ko: bool = player_1.health <= 0 or player_2.health <= 0
	if winner == 0:
		p1_rounds += 1
		player_1.set_victory()
		if player_2.health <= 0:
			player_2.set_ko()
	elif winner == 1:
		p2_rounds += 1
		player_2.set_victory()
		if player_1.health <= 0:
			player_1.set_ko()

	if was_ko and is_instance_valid(audio):
		audio.play_ko()

	_emit_round_state()


func _is_match_point(winner: int) -> bool:
	if winner == 0:
		return p1_rounds == ROUNDS_TO_WIN - 1
	if winner == 1:
		return p2_rounds == ROUNDS_TO_WIN - 1
	return false


func _determine_ko_winner() -> int:
	if player_1.health <= 0 and player_2.health <= 0:
		return -1
	return 1 if player_1.health <= 0 else 0


func _determine_time_winner() -> int:
	if player_1.health == player_2.health:
		return -1
	return 0 if player_1.health > player_2.health else 1


func _resolve_pushboxes() -> void:
	var min_dist: float = player_1.get_pushbox_half_width() + player_2.get_pushbox_half_width()
	var vertical_sep: float = absf(player_1.position.y - player_2.position.y)
	if vertical_sep > 1.38:
		return

	var dx: float = player_2.position.x - player_1.position.x
	var abs_dx: float = absf(dx)
	if abs_dx >= min_dist:
		return

	var overlap: float = min_dist - abs_dx
	var push_dir: float = 1.0 if dx >= 0.0 else -1.0
	if abs_dx < 0.02:
		push_dir = 1.0 if (player_1.velocity.x <= player_2.velocity.x) else -1.0

	var target_1: float = player_1.position.x - push_dir * overlap * 0.5
	var target_2: float = player_2.position.x + push_dir * overlap * 0.5

	# Corner-safe pushout: if one fighter hits a wall, transfer overflow to the other.
	if target_1 < -ARENA_HALF_WIDTH:
		var overflow: float = -ARENA_HALF_WIDTH - target_1
		target_1 = -ARENA_HALF_WIDTH
		target_2 = minf(ARENA_HALF_WIDTH, target_2 + overflow)
	elif target_1 > ARENA_HALF_WIDTH:
		var overflow: float = target_1 - ARENA_HALF_WIDTH
		target_1 = ARENA_HALF_WIDTH
		target_2 = maxf(-ARENA_HALF_WIDTH, target_2 - overflow)

	if target_2 > ARENA_HALF_WIDTH:
		var overflow: float = target_2 - ARENA_HALF_WIDTH
		target_2 = ARENA_HALF_WIDTH
		target_1 = maxf(-ARENA_HALF_WIDTH, target_1 - overflow)
	elif target_2 < -ARENA_HALF_WIDTH:
		var overflow: float = -ARENA_HALF_WIDTH - target_2
		target_2 = -ARENA_HALF_WIDTH
		target_1 = minf(ARENA_HALF_WIDTH, target_1 + overflow)

	player_1.position.x = target_1
	player_2.position.x = target_2


func _update_facing() -> void:
	if absf(player_2.position.x - player_1.position.x) < 0.06:
		return
	var p1_faces_right: bool = player_2.position.x > player_1.position.x
	if player_1.is_grounded() and not player_1.fsm.is_attack() and not player_1.fsm.is_locked():
		player_1.set_facing(1.0 if p1_faces_right else -1.0)
	if player_2.is_grounded() and not player_2.fsm.is_attack() and not player_2.fsm.is_locked():
		player_2.set_facing(-1.0 if p1_faces_right else 1.0)


func _resolve_hitboxes(allow_finish_stun_enter: bool) -> void:
	var p1_hit: Rect2 = player_1.get_active_hitbox()
	var p2_hit: Rect2 = player_2.get_active_hitbox()
	var p1_hurt: Rect2 = player_1.get_hurtbox()
	var p2_hurt: Rect2 = player_2.get_hurtbox()

	var p1_lands: bool = p1_hit.size.x > 0.0 and CombatBox.overlaps(p1_hit, p2_hurt)
	var p2_lands: bool = p2_hit.size.x > 0.0 and CombatBox.overlaps(p2_hit, p1_hurt)

	if p1_lands:
		var move_1: MoveData = player_1.current_move
		var pt_1: Vector2 = CombatBox.midpoint(p1_hit, p2_hurt)
		_apply_hit(player_1, player_2, move_1, player_1.facing, pt_1, allow_finish_stun_enter)
		player_1.move_connected = true

	if p2_lands:
		var move_2: MoveData = player_2.current_move
		var pt_2: Vector2 = CombatBox.midpoint(p2_hit, p1_hurt)
		_apply_hit(player_2, player_1, move_2, player_2.facing, pt_2, allow_finish_stun_enter)
		player_2.move_connected = true


func _resolve_projectiles(allow_finish_stun_enter: bool) -> void:
	if not is_instance_valid(projectiles):
		return
	var hits: Array[Dictionary] = projectiles.step_and_check(player_1, player_2)
	for h in hits:
		var atk: FighterController = _get_fighter(int(h["attacker_idx"]))
		var def: FighterController = _get_fighter(int(h["defender_idx"]))
		var mv: MoveData = h["move"]
		if atk != null and def != null and mv != null:
			_apply_hit(atk, def, mv, float(h["facing"]), h["impact_xy"], allow_finish_stun_enter)


func _apply_hit(
	attacker: FighterController,
	defender: FighterController,
	move: MoveData,
	attack_facing: float,
	impact_xy: Vector2,
	allow_finish_stun_enter: bool
) -> void:
	var finish_stun_allowed: bool = allow_finish_stun_enter and _is_match_point(attacker.player_index)
	var blocked: bool = defender.receive_attack(move, attack_facing, finish_stun_allowed)
	attacker.move_was_blocked = blocked
	if blocked:
		attacker.add_meter(move.meter_gain_block)
	else:
		attacker.add_meter(move.meter_gain_hit)
	var is_ko: bool = (defender.health <= 0 and not blocked and defender.fsm.current_state == FighterStateMachine.State.KO)
	_apply_impact_juice(move, blocked, impact_xy, is_ko)


func _sync_combo_signals() -> void:
	if player_2.combo_count != _last_p2_combo_taken:
		_last_p2_combo_taken = player_2.combo_count
		combo_updated.emit(0, _last_p2_combo_taken)
	if player_1.combo_count != _last_p1_combo_taken:
		_last_p1_combo_taken = player_1.combo_count
		combo_updated.emit(1, _last_p1_combo_taken)


func _apply_impact_juice(move: MoveData, blocked: bool, impact_xy: Vector2, is_ko: bool) -> void:
	var is_heavy: bool = move.damage >= 100
	var stop: int = KO_HITSTOP_FRAMES if is_ko else maxi(1, move.hitstop_frames - (1 if blocked else 0))
	_hitstop_frames = maxi(_hitstop_frames, stop)

	if is_instance_valid(camera_rig) and camera_rig.has_method("add_shake"):
		var shake: float = KO_SHAKE_AMOUNT if is_ko else move.camera_shake * (0.45 if blocked else 1.0)
		camera_rig.add_shake(shake)

	if is_instance_valid(hit_fx):
		hit_fx.spawn_impact(Vector3(impact_xy.x, impact_xy.y, 0.35), blocked, is_heavy, is_ko)

	if is_instance_valid(audio):
		if blocked:
			audio.play_block()
		else:
			audio.play_hit(is_heavy or is_ko)


func _poll_keyboard_p1() -> void:
	# Detect quick double-tap left/right for keyboard forward/back dash.
	if Input.is_action_just_pressed(&"p1_left"):
		if _last_kb_tap_dir == -1 and (_global_frame - _last_kb_tap_frame) <= DOUBLE_TAP_WINDOW_FRAMES:
			player_1.queue_dash(-1.0)
			_last_kb_tap_dir = 0
		else:
			_last_kb_tap_dir = -1
			_last_kb_tap_frame = _global_frame
	elif Input.is_action_just_pressed(&"p1_right"):
		if _last_kb_tap_dir == 1 and (_global_frame - _last_kb_tap_frame) <= DOUBLE_TAP_WINDOW_FRAMES:
			player_1.queue_dash(1.0)
			_last_kb_tap_dir = 0
		else:
			_last_kb_tap_dir = 1
			_last_kb_tap_frame = _global_frame

	var kb_axis: float = Input.get_axis(&"p1_left", &"p1_right")
	var axis: float = _touch_p1_axis if absf(_touch_p1_axis) > 0.01 else kb_axis
	if not is_equal_approx(axis, _last_p1_axis):
		_last_p1_axis = axis
		move_input.emit(0, axis)
	player_1.set_move_input(axis)

	player_1.set_crouch_held(_touch_p1_crouch or Input.is_action_pressed(&"p1_crouch"))

	var blk: bool = _touch_p1_block or Input.is_action_pressed(&"p1_block")
	if blk != _last_p1_block:
		_last_p1_block = blk
		block_held.emit(0, blk)
	player_1.set_block_held(blk)

	if Input.is_action_just_pressed(&"p1_jump"):
		player_1.queue_jump()
	if Input.is_action_just_pressed(&"p1_light_punch"):
		submit_attack(0, &"light_punch")
	if Input.is_action_just_pressed(&"p1_heavy_punch"):
		submit_attack(0, &"heavy_punch")
	if Input.is_action_just_pressed(&"p1_light_kick"):
		submit_attack(0, &"light_kick")
	if Input.is_action_just_pressed(&"p1_heavy_kick"):
		submit_attack(0, &"heavy_kick")
	if Input.is_action_just_pressed(&"p1_special_1"):
		submit_attack(0, &"special_1")
	if Input.is_action_just_pressed(&"p1_special_2"):
		submit_attack(0, &"special_2")
	if Input.is_action_just_pressed(&"p1_super"):
		submit_attack(0, &"super_attack")


func _get_fighter(player_idx: int) -> FighterController:
	if player_idx == 0:
		return player_1
	if player_idx == 1:
		return player_2
	return null


func _on_move_started(move: MoveData) -> void:
	if not is_instance_valid(audio):
		return
	if move.move_id == &"super_attack":
		audio.play_super()
	elif move.spawns_projectile:
		audio.play_fireball()
	else:
		audio.play_whoosh(move.damage >= 100)


func _on_dash_started(_is_forward: bool) -> void:
	if is_instance_valid(audio):
		audio.play_dash()


func _on_projectile_requested(owner_idx: int, origin_xy: Vector2, dir: float, move: MoveData) -> void:
	if is_instance_valid(projectiles):
		projectiles.spawn(owner_idx, origin_xy, dir, move)


func _on_p1_health_changed(new_hp: int, max_hp: int) -> void:
	health_changed.emit(0, new_hp, max_hp)


func _on_p2_health_changed(new_hp: int, max_hp: int) -> void:
	health_changed.emit(1, new_hp, max_hp)


func _on_p1_meter_changed(new_meter: float, max_meter: float) -> void:
	super_meter_changed.emit(0, new_meter, max_meter)


func _on_p2_meter_changed(new_meter: float, max_meter: float) -> void:
	super_meter_changed.emit(1, new_meter, max_meter)


func _emit_round_state() -> void:
	round_state_changed.emit(get_state_label(), round_number, p1_rounds, p2_rounds, timer_sec, last_winner)


func _play_click() -> void:
	if is_instance_valid(audio):
		audio.play_ui_click()


func _ensure_input_actions() -> void:
	_bind_keys(&"p1_left", [KEY_A, KEY_LEFT])
	_bind_keys(&"p1_right", [KEY_D, KEY_RIGHT])
	_bind_keys(&"p1_jump", [KEY_W, KEY_UP])
	_bind_keys(&"p1_crouch", [KEY_S, KEY_DOWN])
	_bind_keys(&"p1_light_punch", [KEY_J])
	_bind_keys(&"p1_heavy_punch", [KEY_K])
	_bind_keys(&"p1_light_kick", [KEY_L])
	_bind_keys(&"p1_heavy_kick", [KEY_U])
	_bind_keys(&"p1_special_1", [KEY_I])
	_bind_keys(&"p1_special_2", [KEY_O])
	_bind_keys(&"p1_super", [KEY_P, KEY_ENTER])
	_bind_keys(&"p1_block", [KEY_SPACE])


func _bind_keys(action: StringName, keycodes: Array[int]) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	if not InputMap.action_get_events(action).is_empty():
		return
	for code in keycodes:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		InputMap.action_add_event(action, ev)
