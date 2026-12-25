extends Node3D
## Stage bootstrap script for the Step 1 render scaffold.
## Drives subtle idle motion so frame pacing, rim lighting, and floor reflections
## are visibly active on first APK boot. Combat and input systems plug into scripts/core/.

@onready var fighter_1: Node3D = $Fighters/Fighter1
@onready var fighter_2: Node3D = $Fighters/Fighter2
@onready var fight_camera: Camera3D = $FightCamera

var _elapsed: float = 0.0
var _f1_base_y: float = 0.0
var _f2_base_y: float = 0.0
var _cam_base_pos: Vector3 = Vector3.ZERO


func _ready() -> void:
	_f1_base_y = fighter_1.position.y
	_f2_base_y = fighter_2.position.y
	_cam_base_pos = fight_camera.position


func _process(delta: float) -> void:
	_elapsed += delta

	# Gentle out-of-phase breathing sway to confirm live animation without combat logic.
	fighter_1.position.y = _f1_base_y + sin(_elapsed * 2.2) * 0.035
	fighter_2.position.y = _f2_base_y + sin(_elapsed * 2.2 + 1.4) * 0.035

	# Subtle camera parallax drift so specular highlights travel across the obsidian floor.
	fight_camera.position.x = _cam_base_pos.x + sin(_elapsed * 0.45) * 0.28
	fight_camera.position.y = _cam_base_pos.y + cos(_elapsed * 0.35) * 0.06
