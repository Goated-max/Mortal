extends Node3D
## Stage bootstrap script for Step 2.
## Connects the dynamic 2.5D camera rig to both articulated fighters and adds
## subtle footsie spacing drift so camera tracking/zoom and frame pacing can
## be verified on target hardware before combat logic is added.

@onready var fighter_1: Node3D = $Fighters/Fighter1
@onready var fighter_2: Node3D = $Fighters/Fighter2
@onready var camera_rig: Camera3D = $CameraRig

var _elapsed: float = 0.0
var _f1_home_x: float = 0.0
var _f2_home_x: float = 0.0


func _ready() -> void:
	_f1_home_x = fighter_1.position.x
	_f2_home_x = fighter_2.position.x
	camera_rig.fighter_a = fighter_1
	camera_rig.fighter_b = fighter_2


func _process(delta: float) -> void:
	_elapsed += delta
	# Subtle spacing showcase so the dynamic zoom & midpoint tracking stay visible.
	var sway: float = sin(_elapsed * 0.55) * 0.55
	var drift: float = sin(_elapsed * 0.30) * 0.35
	fighter_1.position.x = _f1_home_x - sway + drift
	fighter_2.position.x = _f2_home_x + sway + drift
