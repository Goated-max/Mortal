class_name MoveLibrary
extends RefCounted
## Central move definitions tuned for snappy Light -> Heavy -> Special -> Super chains.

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
	lp.meter_gain_hit = 12.0
	lp.meter_gain_block = 7.0
	lp.hitbox_offset = Vector2(0.88, 1.32)
	lp.hitbox_size = Vector2(0.95, 0.38)
	lp.cancel_window_start = 4
	lp.cancel_into = [&"heavy_punch", &"light_kick", &"heavy_kick", &"special_1", &"special_2", &"super_attack"]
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
	hp.meter_gain_hit = 18.0
	hp.meter_gain_block = 10.0
	hp.hitbox_offset = Vector2(1.02, 1.28)
	hp.hitbox_size = Vector2(1.18, 0.52)
	hp.cancel_window_start = 9
	hp.cancel_into = [&"heavy_kick", &"special_1", &"special_2", &"super_attack"]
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
	lk.meter_gain_hit = 13.0
	lk.meter_gain_block = 7.0
	lk.hitbox_offset = Vector2(0.95, 0.52)
	lk.hitbox_size = Vector2(1.12, 0.44)
	lk.cancel_window_start = 6
	lk.cancel_into = [&"heavy_punch", &"heavy_kick", &"special_1", &"special_2", &"super_attack"]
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
	hk.meter_gain_hit = 20.0
	hk.meter_gain_block = 11.0
	hk.hitbox_offset = Vector2(1.12, 0.98)
	hk.hitbox_size = Vector2(1.32, 0.58)
	hk.cancel_window_start = 11
	hk.cancel_into = [&"special_1", &"special_2", &"super_attack"]
	_cache[hk.move_id] = hk

	var sp1 := MoveData.new()
	sp1.move_id = &"special_1"
	sp1.display_name = "Energy Bolt"
	sp1.attack_height = MoveData.AttackHeight.MID
	sp1.startup_frames = 11
	sp1.active_frames = 3
	sp1.recovery_frames = 16
	sp1.hitstun_frames = 16
	sp1.blockstun_frames = 10
	sp1.hitstop_frames = 3
	sp1.damage = 95
	sp1.chip_damage = 12
	sp1.knockback_x = 2.2
	sp1.block_pushback_x = 1.6
	sp1.forward_lunge_speed = 0.0
	sp1.camera_shake = 0.11
	sp1.meter_gain_hit = 14.0
	sp1.meter_gain_block = 8.0
	sp1.spawns_projectile = true
	sp1.projectile_speed = 9.2
	sp1.hitbox_offset = Vector2(0.85, 1.18)
	sp1.hitbox_size = Vector2(0.56, 0.44)
	sp1.cancel_window_start = 99
	sp1.cancel_into = []
	_cache[sp1.move_id] = sp1

	var sp2 := MoveData.new()
	sp2.move_id = &"special_2"
	sp2.display_name = "Shadow Rush"
	sp2.attack_height = MoveData.AttackHeight.MID
	sp2.startup_frames = 8
	sp2.active_frames = 7
	sp2.recovery_frames = 16
	sp2.hitstun_frames = 20
	sp2.blockstun_frames = 12
	sp2.hitstop_frames = 4
	sp2.damage = 115
	sp2.chip_damage = 14
	sp2.knockback_x = 3.8
	sp2.block_pushback_x = 2.4
	sp2.forward_lunge_speed = 7.8
	sp2.launch_y = 2.4
	sp2.causes_knockdown = true
	sp2.camera_shake = 0.16
	sp2.meter_gain_hit = 16.0
	sp2.meter_gain_block = 9.0
	sp2.hitbox_offset = Vector2(0.95, 1.08)
	sp2.hitbox_size = Vector2(1.18, 0.85)
	sp2.cancel_window_start = 8
	sp2.cancel_into = [&"super_attack"]
	_cache[sp2.move_id] = sp2

	var sup := MoveData.new()
	sup.move_id = &"super_attack"
	sup.display_name = "Fatal X-Strike"
	sup.attack_height = MoveData.AttackHeight.MID
	sup.startup_frames = 10
	sup.active_frames = 6
	sup.recovery_frames = 18
	sup.hitstun_frames = 32
	sup.blockstun_frames = 18
	sup.hitstop_frames = 8
	sup.damage = 265
	sup.chip_damage = 36
	sup.knockback_x = 5.4
	sup.block_pushback_x = 3.0
	sup.forward_lunge_speed = 9.2
	sup.launch_y = 4.5
	sup.causes_knockdown = true
	sup.camera_shake = 0.30
	sup.meter_gain_hit = 0.0
	sup.meter_gain_block = 0.0
	sup.meter_cost = 100.0
	sup.hitbox_offset = Vector2(1.18, 1.15)
	sup.hitbox_size = Vector2(1.45, 1.05)
	sup.cancel_window_start = 99
	sup.cancel_into = []
	_cache[sup.move_id] = sup
