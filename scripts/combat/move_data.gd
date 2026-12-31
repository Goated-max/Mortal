class_name MoveData
extends Resource
## Data-driven frame-data definition for a 2.5D fighting move.
## All timing is integer frames at a fixed 60 Hz combat tick.

enum AttackHeight {
	HIGH = 0,
	MID = 1,
	LOW = 2,
}

@export var move_id: StringName = &""
@export var display_name: String = ""
@export var attack_height: AttackHeight = AttackHeight.MID

@export_group("Frame Data (60 Hz)")
@export var startup_frames: int = 5
@export var active_frames: int = 3
@export var recovery_frames: int = 9
@export var hitstun_frames: int = 12
@export var blockstun_frames: int = 8
@export var hitstop_frames: int = 3
@export var cancel_window_start: int = 5

@export_group("Damage & Physics")
@export var damage: int = 60
@export var chip_damage: int = 6
@export var knockback_x: float = 2.6
@export var block_pushback_x: float = 1.9
@export var forward_lunge_speed: float = 0.0
@export var launch_y: float = 0.0
@export var causes_knockdown: bool = false
@export var camera_shake: float = 0.08
@export var meter_gain_hit: float = 14.0
@export var meter_gain_block: float = 8.0
@export var meter_cost: float = 0.0
@export var spawns_projectile: bool = false
@export var projectile_speed: float = 9.5

@export_group("Hitbox (Z = 0 Plane, +X = Forward)")
@export var hitbox_offset: Vector2 = Vector2(0.85, 1.25)
@export var hitbox_size: Vector2 = Vector2(0.95, 0.45)

@export_group("Combo Cancels")
@export var cancel_into: Array[StringName] = []


func total_frames() -> int:
	return startup_frames + active_frames + recovery_frames


func is_active_at(frame: int) -> bool:
	return frame >= startup_frames and frame < (startup_frames + active_frames)


func can_cancel_at(frame: int) -> bool:
	return not cancel_into.is_empty() and frame >= cancel_window_start
