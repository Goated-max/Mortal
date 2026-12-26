class_name FighterStateMachine
extends RefCounted
## Finite state machine for a 2.5D fighter running at a fixed 60 Hz tick.

signal state_changed(old_state: int, new_state: int)

enum State {
	IDLE,
	WALK_FORWARD,
	WALK_BACK,
	CROUCH,
	JUMP,
	LIGHT_PUNCH,
	HEAVY_PUNCH,
	LIGHT_KICK,
	HEAVY_KICK,
	BLOCK,
	HITSTUN,
	BLOCKSTUN,
	KNOCKDOWN,
	KO,
	VICTORY,
}

var current_state: State = State.IDLE
var previous_state: State = State.IDLE
var state_frame: int = 0
var state_duration: int = 0


func transition_to(new_state: State, duration_frames: int = 0, force: bool = false) -> void:
	if new_state == current_state and not force:
		return
	previous_state = current_state
	current_state = new_state
	state_frame = 0
	state_duration = duration_frames
	state_changed.emit(previous_state, current_state)


func tick() -> void:
	state_frame += 1


func is_duration_complete() -> bool:
	return state_duration > 0 and state_frame >= state_duration


func is_attack() -> bool:
	return current_state in [
		State.LIGHT_PUNCH,
		State.HEAVY_PUNCH,
		State.LIGHT_KICK,
		State.HEAVY_KICK,
	]


func can_act() -> bool:
	return current_state in [
		State.IDLE,
		State.WALK_FORWARD,
		State.WALK_BACK,
		State.CROUCH,
		State.BLOCK,
	]


func is_blocking_state() -> bool:
	return current_state in [State.BLOCK, State.WALK_BACK, State.BLOCKSTUN]


func is_locked() -> bool:
	return current_state in [
		State.HITSTUN,
		State.BLOCKSTUN,
		State.KNOCKDOWN,
		State.KO,
		State.VICTORY,
	]


static func state_for_move(move_id: StringName) -> State:
	match move_id:
		&"light_punch":
			return State.LIGHT_PUNCH
		&"heavy_punch":
			return State.HEAVY_PUNCH
		&"light_kick":
			return State.LIGHT_KICK
		&"heavy_kick":
			return State.HEAVY_KICK
		_:
			return State.IDLE


static func get_state_name(state: State) -> String:
	match state:
		State.IDLE:
			return "IDLE"
		State.WALK_FORWARD:
			return "WALK_FWD"
		State.WALK_BACK:
			return "WALK_BACK"
		State.CROUCH:
			return "CROUCH"
		State.JUMP:
			return "JUMP"
		State.LIGHT_PUNCH:
			return "LIGHT_PUNCH"
		State.HEAVY_PUNCH:
			return "HEAVY_PUNCH"
		State.LIGHT_KICK:
			return "LIGHT_KICK"
		State.HEAVY_KICK:
			return "HEAVY_KICK"
		State.BLOCK:
			return "BLOCK"
		State.HITSTUN:
			return "HITSTUN"
		State.BLOCKSTUN:
			return "BLOCKSTUN"
		State.KNOCKDOWN:
			return "KNOCKDOWN"
		State.KO:
			return "KO"
		State.VICTORY:
			return "VICTORY"
		_:
			return "UNKNOWN"
