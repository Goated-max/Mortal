extends CanvasLayer
## Lightweight title overlay floating over the live 3D dojo arena.
## Exposes two clean modes: Play vs CPU and 2P / Training.

@export var match_manager: MatchManager

@onready var play_cpu_btn: Button = %PlayCpuButton
@onready var training_btn: Button = %TrainingButton


func _ready() -> void:
	play_cpu_btn.pressed.connect(_on_play_cpu_pressed)
	training_btn.pressed.connect(_on_training_pressed)

	if is_instance_valid(match_manager):
		match_manager.round_state_changed.connect(_on_round_state_changed)
		visible = (match_manager.get_state_label() == "TITLE")


func _on_play_cpu_pressed() -> void:
	visible = false
	if is_instance_valid(match_manager):
		match_manager.start_match(true)


func _on_training_pressed() -> void:
	visible = false
	if is_instance_valid(match_manager):
		match_manager.start_match(false)


func _on_round_state_changed(
	state_name: String,
	_round_number: int,
	_p1_rounds: int,
	_p2_rounds: int,
	_timer_sec: int,
	_winner: int
) -> void:
	visible = (state_name == "TITLE")
