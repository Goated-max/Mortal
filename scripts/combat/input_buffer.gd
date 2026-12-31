class_name InputBuffer
extends RefCounted
## Fixed-window fighting game input buffer (7 frames at 60 Hz).
## Makes Light -> Heavy -> Special -> Super cancels feel snappy and forgiving.

@export var buffer_window_frames: int = 7

var _entries: Array[Dictionary] = []

const ALL_ATTACKS: Array[StringName] = [
	&"light_punch",
	&"heavy_punch",
	&"light_kick",
	&"heavy_kick",
	&"special_1",
	&"special_2",
	&"super_attack",
]


func _init(window_frames: int = 7) -> void:
	buffer_window_frames = window_frames


func push(action: StringName, current_frame: int) -> void:
	_entries.append({
		"action": action,
		"frame": current_frame,
	})


func prune(current_frame: int) -> void:
	var keep_idx: int = 0
	for i in _entries.size():
		if current_frame - int(_entries[i]["frame"]) <= buffer_window_frames:
			_entries[keep_idx] = _entries[i]
			keep_idx += 1
	_entries.resize(keep_idx)


func consume_allowed(allowed: Array[StringName], current_frame: int) -> StringName:
	prune(current_frame)
	for i in range(_entries.size() - 1, -1, -1):
		var act: StringName = _entries[i]["action"]
		if act in allowed:
			_entries.remove_at(i)
			return act
	return &""


func consume_any_attack(current_frame: int) -> StringName:
	return consume_allowed(ALL_ATTACKS, current_frame)


func consume_jump(current_frame: int) -> bool:
	return consume_allowed([&"jump"], current_frame) == &"jump"


func clear() -> void:
	_entries.clear()
