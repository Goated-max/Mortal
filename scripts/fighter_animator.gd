class_name FighterAnimator
extends Node
## Plug-and-play Mixamo .glb animation adapter.
## Inspects `ModelRoot` for an imported Skeleton3D + AnimationPlayer (either
## dropped directly as a child scene or loaded via `model_glb_path`).
## Maps combat states to clip names with smooth cross-fades; cleanly falls back
## to the procedural mannequin when no .glb is present.

const STATE_CLIP_ALIASES: Dictionary = {
	&"IDLE": ["idle", "fighting_idle", "stance", "mixamo_com"],
	&"WALK": ["walk", "walk_forward", "walk_back", "strut", "moving"],
	&"WALK_FORWARD": ["walk_forward", "walk", "strut"],
	&"WALK_BACK": ["walk_back", "walk_backward", "walk"],
	&"DASH_FORWARD": ["dash_forward", "dash", "dodge", "roll"],
	&"DASH_BACK": ["dash_back", "backstep", "dash", "dodge"],
	&"CROUCH": ["crouch", "crouch_idle", "duck"],
	&"JUMP": ["jump", "jumping", "air"],
	&"LP": ["lp", "light_punch", "jab", "punch"],
	&"HP": ["hp", "heavy_punch", "cross", "hook", "punch_heavy"],
	&"LK": ["lk", "light_kick", "low_kick", "kick"],
	&"HK": ["hk", "heavy_kick", "roundhouse", "high_kick", "kick_heavy"],
	&"SP1": ["sp1", "special_1", "fireball", "cast", "hadouken"],
	&"SP2": ["sp2", "special_2", "lunge", "rush", "shoulder"],
	&"SUPER": ["super", "super_attack", "xray", "ultimate"],
	&"BLOCK": ["block", "guard", "block_idle"],
	&"HITSTUN": ["hitstun", "hit", "impact", "hurt", "reaction"],
	&"FINISH_STUN": ["finish_stun", "dizzy", "stunned", "idle"],
	&"KO": ["ko", "death", "knockout", "dying", "defeat"],
	&"VICTORY": ["victory", "win", "taunt", "celebrate"],
}

var using_external_glb: bool = false
var _anim_player: AnimationPlayer = null
var _skeleton: Skeleton3D = null
var _clip_lookup: Dictionary = {}  # state_key (StringName) -> actual clip StringName
var _current_key: StringName = &""


func setup(model_root: Node3D, glb_path: String, placeholder_proxy: Node3D) -> bool:
	using_external_glb = false
	_anim_player = null
	_skeleton = null
	_clip_lookup.clear()
	_current_key = &""

	if model_root == null:
		return false

	# 1. Optionally instantiate a .glb/.gltf scene if a path is assigned.
	if not glb_path.is_empty() and ResourceLoader.exists(glb_path):
		var packed: Resource = load(glb_path)
		if packed is PackedScene:
			var inst: Node = (packed as PackedScene).instantiate()
			inst.name = "ImportedModel"
			model_root.add_child(inst)

	# 2. Search ModelRoot for an external Skeleton3D + AnimationPlayer (skipping SkeletonProxy).
	var candidate: Node = _find_external_model_root(model_root, placeholder_proxy)
	if candidate != null:
		_skeleton = _find_node_of_type(candidate, "Skeleton3D") as Skeleton3D
		_anim_player = _find_node_of_type(candidate, "AnimationPlayer") as AnimationPlayer

	if _skeleton == null or _anim_player == null:
		return false

	# 3. Hide procedural mannequin & build case-insensitive clip map.
	if is_instance_valid(placeholder_proxy):
		placeholder_proxy.visible = false
	_build_clip_lookup(_anim_player)
	using_external_glb = true
	play_state(&"IDLE", 0.08)
	return true


func play_state(state_key: StringName, blend_sec: float = 0.12, force: bool = false) -> void:
	if not using_external_glb or _anim_player == null:
		return
	if state_key == _current_key and not force:
		return

	var clip_name: StringName = _clip_lookup.get(state_key, &"")
	if clip_name == &"" and (state_key == &"WALK_FORWARD" or state_key == &"WALK_BACK"):
		clip_name = _clip_lookup.get(&"WALK", &"")
	if clip_name == &"":
		clip_name = _clip_lookup.get(&"IDLE", &"")
	if clip_name == &"":
		return

	_current_key = state_key
	_anim_player.play(clip_name, blend_sec)


func get_skeleton() -> Skeleton3D:
	return _skeleton


func _find_external_model_root(model_root: Node3D, placeholder_proxy: Node3D) -> Node:
	for child in model_root.get_children():
		if child == placeholder_proxy:
			continue
		if child is AnimationPlayer:
			continue
		if _find_node_of_type(child, "Skeleton3D") != null:
			return child
	return null


func _find_node_of_type(root: Node, type_name: String) -> Node:
	if root.get_class() == type_name:
		return root
	for child in root.get_children():
		var found: Node = _find_node_of_type(child, type_name)
		if found != null:
			return found
	return null


func _build_clip_lookup(ap: AnimationPlayer) -> void:
	var avail: Dictionary = {}  # lowercase String -> actual StringName
	for anim_name in ap.get_animation_list():
		var full: String = String(anim_name)
		var leaf: String = full.get_slice("/", full.get_slice_count("/") - 1)
		avail[full.to_lower()] = anim_name
		avail[leaf.to_lower()] = anim_name

	for state_key in STATE_CLIP_ALIASES:
		var aliases: Array = STATE_CLIP_ALIASES[state_key]
		for alias in aliases:
			var low: String = String(alias).to_lower()
			if avail.has(low):
				_clip_lookup[state_key] = avail[low]
				break
			# Soft substring match (e.g., "Mixamo_Idle_01" matches "idle").
			for avail_key in avail:
				if avail_key.contains(low):
					_clip_lookup[state_key] = avail[avail_key]
					break
			if _clip_lookup.has(state_key):
				break
