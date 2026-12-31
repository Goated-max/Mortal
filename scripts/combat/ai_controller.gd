class_name AIController
extends RefCounted
## Lightweight training/arcade CPU opponent for Player 2.
## Handles spacing, dashes, reactive blocking, pokes, specials, Super, and Finish Him.

var _decision_cooldown: int = 18
var _desired_axis: float = 0.0
var _want_block: bool = false
var _want_crouch: bool = false
var _combo_followup: StringName = &""
var _combo_delay: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init() -> void:
	_rng.randomize()


func reset() -> void:
	_decision_cooldown = 24
	_desired_axis = 0.0
	_want_block = false
	_want_crouch = false
	_combo_followup = &""
	_combo_delay = 0


func update(ai: FighterController, opponent: FighterController) -> void:
	var dx: float = opponent.position.x - ai.position.x
	var dist: float = absf(dx)
	var dir_to_opp: float = 1.0 if dx >= 0.0 else -1.0

	# Move in and finish cleanly during FINISH HIM!
	if opponent.fsm.current_state == FighterStateMachine.State.FINISH_STUN:
		_want_block = false
		_want_crouch = false
		if dist > 1.45:
			_desired_axis = dir_to_opp
			ai.set_move_input(_desired_axis)
			ai.set_block_held(false)
			ai.set_crouch_held(false)
		else:
			ai.set_move_input(0.0)
			if ai.super_meter >= 100.0:
				ai.queue_attack(&"super_attack")
			else:
				ai.queue_attack(&"heavy_kick")
		return

	if _combo_followup != &"":
		_combo_delay -= 1
		if _combo_delay <= 0:
			ai.queue_attack(_combo_followup)
			_combo_followup = &""

	if opponent.fsm.is_attack() and dist < 2.2:
		if _decision_cooldown > 6 and _rng.randf() < 0.09:
			_want_block = _rng.randf() < 0.42
			_decision_cooldown = 14

	_decision_cooldown -= 1
	if _decision_cooldown <= 0:
		_want_block = false
		_want_crouch = false

		if dist > 3.2:
			var roll: float = _rng.randf()
			if roll < 0.36:
				_desired_axis = 0.0
				ai.queue_attack(&"special_1")
				_decision_cooldown = _rng.randi_range(34, 52)
			elif roll < 0.62:
				ai.queue_dash(dir_to_opp)
				_desired_axis = dir_to_opp
				_decision_cooldown = _rng.randi_range(16, 26)
			else:
				_desired_axis = dir_to_opp
				_decision_cooldown = _rng.randi_range(16, 28)
		elif dist > 1.75:
			var roll: float = _rng.randf()
			if ai.super_meter >= 100.0 and roll < 0.25:
				ai.queue_attack(&"super_attack")
				_decision_cooldown = _rng.randi_range(34, 48)
			elif roll < 0.34:
				_desired_axis = 0.0
				ai.queue_attack(&"special_2")
				_decision_cooldown = _rng.randi_range(30, 46)
			elif roll < 0.50:
				_desired_axis = 0.0
				ai.queue_attack(&"special_1")
				_decision_cooldown = _rng.randi_range(30, 48)
			elif roll < 0.72:
				_desired_axis = dir_to_opp
				_decision_cooldown = _rng.randi_range(12, 22)
			elif roll < 0.88:
				_desired_axis = -dir_to_opp
				_decision_cooldown = _rng.randi_range(14, 24)
			else:
				ai.queue_dash(-dir_to_opp)
				_desired_axis = 0.0
				_decision_cooldown = _rng.randi_range(18, 28)
		else:
			_desired_axis = 0.0
			var roll: float = _rng.randf()
			if ai.super_meter >= 100.0 and roll < 0.22:
				ai.queue_attack(&"super_attack")
				_decision_cooldown = _rng.randi_range(36, 52)
			elif roll < 0.34:
				ai.queue_attack(&"light_punch")
				if _rng.randf() < 0.62:
					_combo_followup = &"heavy_punch" if _rng.randf() < 0.55 else &"special_2"
					_combo_delay = _rng.randi_range(6, 9)
				_decision_cooldown = _rng.randi_range(28, 46)
			elif roll < 0.56:
				ai.queue_attack(&"light_kick")
				if _rng.randf() < 0.50:
					_combo_followup = &"heavy_kick" if _rng.randf() < 0.60 else &"special_1"
					_combo_delay = _rng.randi_range(7, 10)
				_decision_cooldown = _rng.randi_range(30, 48)
			elif roll < 0.74:
				_want_block = true
				_decision_cooldown = _rng.randi_range(18, 30)
			elif roll < 0.88:
				_desired_axis = -dir_to_opp
				_decision_cooldown = _rng.randi_range(16, 26)
			else:
				_want_crouch = true
				_decision_cooldown = _rng.randi_range(16, 26)

	ai.set_move_input(_desired_axis)
	ai.set_block_held(_want_block)
	ai.set_crouch_held(_want_crouch)
