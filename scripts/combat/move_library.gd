class_name MoveLibrary
extends RefCounted
## Central move definitions tuned for snappy Light -> Heavy / Punch -> Kick chains.

static var _cache: Dictionary = {}


static func get_move(move_id: StringName) -> MoveData:
	if _cache.is_empty():
		_build_defaults()
	return _cache.get(move_id, null)


static func _build_defaults() -> void:
	var lp := MoveData.new()
	lp.move_id = &"light_punch"
	lp.display_name = "Light Punch"
	lp.attack_height = MoveData.AttackHeight.HIGH
	lp.startup_frames = 4
	lp.active_frames = 3
	lp.recovery_frames = 7
	lp.hitstun_frames = 13
	lp.blockstun_frames = 8
	lp.hitstop_frames = 2
	lp.damage = 55
	lp.chip_damage = 5
	lp.knockback_x = 1.6
	lp.block_pushback_x = 1.2
	lp.forward_lunge_speed = 1.1
	lp.camera_shake = 0.05
	lp.hitbox_offset = Vector2(0.88, 1.32)
	lp.hitbox_size = Vector2(0.95, 0.38)
	lp.cancel_window_start = 4
	lp.cancel_into = [&"heavy_punch", &"light_kick", &"heavy_kick"]
	_cache[lp.move_id] = lp

	var hp := MoveData.new()
	hp.move_id = &"heavy_punch"
	hp.display_name = "Heavy Punch"
	hp.attack_height = MoveData.AttackHeight.MID
	hp.startup_frames = 9
	hp.active_frames = 4
	hp.recovery_frames = 15
	hp.hitstun_frames = 21
	hp.blockstun_frames = 12
	hp.hitstop_frames = 4
	hp.damage = 125
	hp.chip_damage = 15
	hp.knockback_x = 3.2
	hp.block_pushback_x = 2.1
	hp.forward_lunge_speed = 2.4
	hp.camera_shake = 0.14
	hp.hitbox_offset = Vector2(1.02, 1.28)
	hp.hitbox_size = Vector2(1.18, 0.52)
	hp.cancel_window_start = 9
	hp.cancel_into = [&"heavy_kick"]
	_cache[hp.move_id] = hp

	var lk := MoveData.new()
	lk.move_id = &"light_kick"
	lk.display_name = "Light Kick"
	lk.attack_height = MoveData.AttackHeight.LOW
	lk.startup_frames = 6
	lk.active_frames = 3
	lk.recovery_frames = 9
	lk.hitstun_frames = 14
	lk.blockstun_frames = 9
	lk.hitstop_frames = 2
	lk.damage = 65
	lk.chip_damage = 7
	lk.knockback_x = 1.9
	lk.block_pushback_x = 1.35
	lk.forward_lunge_speed = 1.3
	lk.camera_shake = 0.06
	lk.hitbox_offset = Vector2(0.95, 0.52)
	lk.hitbox_size = Vector2(1.12, 0.44)
	lk.cancel_window_start = 6
	lk.cancel_into = [&"heavy_punch", &"heavy_kick"]
	_cache[lk.move_id] = lk

	var hk := MoveData.new()
	hk.move_id = &"heavy_kick"
	hk.display_name = "Heavy Kick"
	hk.attack_height = MoveData.AttackHeight.MID
	hk.startup_frames = 11
	hk.active_frames = 5
	hk.recovery_frames = 19
	hk.hitstun_frames = 25
	hk.blockstun_frames = 15
	hk.hitstop_frames = 5
	hk.damage = 155
	hk.chip_damage = 22
	hk.knockback_x = 4.6
	hk.block_pushback_x = 2.6
	hk.forward_lunge_speed = 2.8
	hk.launch_y = 3.2
	hk.causes_knockdown = true
	hk.camera_shake = 0.22
	hk.hitbox_offset = Vector2(1.12, 0.98)
	hk.hitbox_size = Vector2(1.32, 0.58)
	hk.cancel_window_start = 99
	hk.cancel_into = []
	_cache[hk.move_id] = hk
