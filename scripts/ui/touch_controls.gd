extends CanvasLayer
## Zero-latency multitouch fighting controls tuned for Galaxy Tab S6 Lite (2000x1200).
## Supports 8-way D-pad with double-tap dash, LP/HP/LK/HK diamond, BLOCK, SP1, SP2, and SUPER.
## Tracks InputEventScreenTouch and InputEventScreenDrag independently by finger index.

const DPAD_DEADZONE: float = 0.22
const DPAD_HORIZONTAL_THRESHOLD: float = 0.36
const DPAD_UP_THRESHOLD: float = -0.58
const DPAD_DOWN_THRESHOLD: float = 0.42
const DPAD_HIT_PAD: float = 44.0
const BUTTON_HIT_PAD: float = 18.0
const DOUBLE_TAP_SEC: float = 0.27
const FADE_OUT_SEC: float = 0.22

@export var match_manager: MatchManager

@onready var root_control: Control = $Root
@onready var left_zone: Control = $Root/LeftZone
@onready var right_zone: Control = $Root/RightZone
@onready var dpad_base: Panel = %DpadBase
@onready var dpad_knob: Panel = %DpadKnob
@onready var ind_up: ColorRect = %IndUp
@onready var ind_down: ColorRect = %IndDown
@onready var ind_left: ColorRect = %IndLeft
@onready var ind_right: ColorRect = %IndRight

@onready var btn_lp: Panel = %BtnLP
@onready var btn_hp: Panel = %BtnHP
@onready var btn_lk: Panel = %BtnLK
@onready var btn_hk: Panel = %BtnHK
@onready var btn_block: Panel = %BtnBlock
@onready var btn_sp1: Panel = %BtnSP1
@onready var btn_sp2: Panel = %BtnSP2
@onready var btn_super: Panel = %BtnSuper

var _dpad_finger: int = -1
var _dpad_last_axis: float = 0.0
var _dpad_last_crouch: bool = false
var _dpad_last_up: bool = false
var _dpad_knob_rest: Vector2 = Vector2.ZERO
var _last_tap_dir: int = 0
var _last_tap_time: float = -10.0

var _button_map: Dictionary = {}
var _button_base_styles: Dictionary = {}
var _button_pressed_styles: Dictionary = {}
var _button_touches: Dictionary = {}
var _button_press_tweens: Dictionary = {}
var _block_held_fingers: Array[int] = []

var _super_ready: bool = false
var _super_ready_style: StyleBoxFlat
var _fade_tween: Tween = null
var _hidden_for_keyboard: bool = false
var _user_opacity: float = 0.85
var _user_scale: float = 1.0

const IND_IDLE_COLOR := Color(0.75, 0.84, 0.96, 0.30)
const IND_ACTIVE_COLOR := Color(0.32, 0.88, 1.0, 0.95)


func _ready() -> void:
	_dpad_knob_rest = dpad_knob.position
	left_zone.pivot_offset = Vector2(0.0, left_zone.size.y)
	right_zone.pivot_offset = Vector2(right_zone.size.x, right_zone.size.y)
	_register_buttons()
	_apply_safe_area()
	get_viewport().size_changed.connect(_apply_safe_area)
	if is_instance_valid(match_manager):
		match_manager.super_meter_changed.connect(_on_super_meter_changed)


func apply_user_settings(opacity: float, scale_val: float) -> void:
	_user_opacity = clampf(opacity, 0.35, 1.0)
	_user_scale = clampf(scale_val, 0.80, 1.25)
	left_zone.scale = Vector2(_user_scale, _user_scale)
	right_zone.scale = Vector2(_user_scale, _user_scale)
	if not _hidden_for_keyboard:
		root_control.modulate.a = _user_opacity


func _apply_safe_area() -> void:
	var insets: Dictionary = SafeAreaUtil.get_canvas_insets(get_viewport())
	var pad_l: float = float(insets["left"]) + 52.0
	var pad_r: float = float(insets["right"]) + 36.0
	var pad_b: float = float(insets["bottom"]) + 42.0

	left_zone.offset_left = pad_l
	left_zone.offset_right = pad_l + 340.0
	left_zone.offset_bottom = -pad_b
	left_zone.offset_top = -pad_b - 340.0

	right_zone.offset_right = -pad_r
	right_zone.offset_left = -pad_r - 580.0
	right_zone.offset_bottom = -pad_b
	right_zone.offset_top = -pad_b - 482.0


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		_set_keyboard_hidden(true)
		return

	if not visible or get_tree().paused:
		return

	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event
		if touch.pressed:
			_set_keyboard_hidden(false)
			_handle_touch_down(touch.index, touch.position)
		else:
			_handle_touch_up(touch.index)
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event
		_handle_touch_drag(drag.index, drag.position)


func _register_buttons() -> void:
	_button_map = {
		&"light_punch": btn_lp,
		&"heavy_punch": btn_hp,
		&"light_kick": btn_lk,
		&"heavy_kick": btn_hk,
		&"block": btn_block,
		&"special_1": btn_sp1,
		&"special_2": btn_sp2,
		&"super_attack": btn_super,
	}

	for action in _button_map:
		var panel: Panel = _button_map[action]
		panel.pivot_offset = panel.size * 0.5
		var base_sb: StyleBoxFlat = (panel.get_theme_stylebox("panel") as StyleBoxFlat).duplicate()
		var pressed_sb: StyleBoxFlat = base_sb.duplicate()
		pressed_sb.bg_color = base_sb.border_color.darkened(0.45)
		pressed_sb.bg_color.a = 0.85
		pressed_sb.border_color = base_sb.border_color.lightened(0.35)
		pressed_sb.border_width_left = 4
		pressed_sb.border_width_top = 4
		pressed_sb.border_width_right = 4
		pressed_sb.border_width_bottom = 4
		_button_base_styles[action] = base_sb
		_button_pressed_styles[action] = pressed_sb
		panel.add_theme_stylebox_override("panel", base_sb)

	_super_ready_style = (_button_base_styles[&"super_attack"] as StyleBoxFlat).duplicate()
	_super_ready_style.bg_color = Color(0.46, 0.30, 0.06, 0.82)
	_super_ready_style.border_color = Color(1.0, 0.88, 0.32, 1.0)
	_super_ready_style.border_width_left = 4
	_super_ready_style.border_width_top = 4
	_super_ready_style.border_width_right = 4
	_super_ready_style.border_width_bottom = 4
	_apply_super_visual(false)


func _on_super_meter_changed(player_idx: int, current_meter: float, max_meter: float) -> void:
	if player_idx != 0:
		return
	var ready: bool = current_meter + 0.01 >= max_meter
	if ready != _super_ready:
		_super_ready = ready
		_apply_super_visual(ready)


func _apply_super_visual(ready: bool) -> void:
	btn_super.modulate.a = 1.0 if ready else 0.45
	btn_super.add_theme_stylebox_override(
		"panel",
		_super_ready_style if ready else _button_base_styles[&"super_attack"]
	)


func _handle_touch_down(finger_idx: int, pos: Vector2) -> void:
	if _dpad_finger == -1 and _point_in_dpad(pos):
		_dpad_finger = finger_idx
		_update_dpad(pos, true)
		return

	var action: StringName = _hit_test_button(pos)
	if action != &"":
		_button_touches[finger_idx] = action
		_press_button_visual(action, true)
		if action == &"block":
			if not (finger_idx in _block_held_fingers):
				_block_held_fingers.append(finger_idx)
			_emit_block(true)
		elif is_instance_valid(match_manager):
			match_manager.submit_attack(0, action)


func _handle_touch_drag(finger_idx: int, pos: Vector2) -> void:
	if finger_idx == _dpad_finger:
		_update_dpad(pos, false)


func _handle_touch_up(finger_idx: int) -> void:
	if finger_idx == _dpad_finger:
		_release_dpad()
		return

	if _button_touches.has(finger_idx):
		var action: StringName = _button_touches[finger_idx]
		_button_touches.erase(finger_idx)
		if action == &"block":
			_block_held_fingers.erase(finger_idx)
			if _block_held_fingers.is_empty():
				_press_button_visual(&"block", false)
				_emit_block(false)
		else:
			_press_button_visual(action, false)


func _global_rect_scaled(ctrl: Control) -> Rect2:
	var xf: Transform2D = ctrl.get_global_transform()
	var p0: Vector2 = xf * Vector2.ZERO
	var p1: Vector2 = xf * ctrl.size
	return Rect2(p0, p1 - p0).abs()


func _point_in_dpad(pos: Vector2) -> bool:
	var rect: Rect2 = _global_rect_scaled(dpad_base)
	var center: Vector2 = rect.get_center()
	var radius: float = rect.size.x * 0.5 + DPAD_HIT_PAD
	return pos.distance_to(center) <= radius


func _update_dpad(pos: Vector2, is_initial_press: bool) -> void:
	var rect: Rect2 = _global_rect_scaled(dpad_base)
	var center: Vector2 = rect.get_center()
	var max_radius: float = rect.size.x * 0.42
	var delta: Vector2 = pos - center
	var dist: float = delta.length()
	var clamped: Vector2 = delta if dist <= max_radius else (delta / maxf(dist, 0.001)) * max_radius
	var norm: Vector2 = clamped / maxf(max_radius, 0.001)

	dpad_knob.position = _dpad_knob_rest + (clamped / maxf(_user_scale, 0.01)) * 0.78

	var axis: float = 0.0
	var crouch: bool = false
	var jump_now: bool = false

	if norm.length() >= DPAD_DEADZONE:
		if norm.x < -DPAD_HORIZONTAL_THRESHOLD:
			axis = -1.0
		elif norm.x > DPAD_HORIZONTAL_THRESHOLD:
			axis = 1.0
		crouch = norm.y > DPAD_DOWN_THRESHOLD
		jump_now = norm.y < DPAD_UP_THRESHOLD

	# Double-tap dash detection on fresh horizontal tap.
	if is_initial_press and absf(axis) > 0.5 and is_instance_valid(match_manager):
		var tap_dir: int = 1 if axis > 0.0 else -1
		var now: float = Time.get_ticks_msec() * 0.001
		if tap_dir == _last_tap_dir and (now - _last_tap_time) <= DOUBLE_TAP_SEC:
			match_manager.submit_dash(0, float(tap_dir))
			_last_tap_dir = 0
		else:
			_last_tap_dir = tap_dir
			_last_tap_time = now

	ind_left.color = IND_ACTIVE_COLOR if axis < 0.0 else IND_IDLE_COLOR
	ind_right.color = IND_ACTIVE_COLOR if axis > 0.0 else IND_IDLE_COLOR
	ind_down.color = IND_ACTIVE_COLOR if crouch else IND_IDLE_COLOR
	ind_up.color = IND_ACTIVE_COLOR if jump_now else IND_IDLE_COLOR

	if is_instance_valid(match_manager):
		if not is_equal_approx(axis, _dpad_last_axis):
			_dpad_last_axis = axis
			match_manager.submit_move_input(0, axis)
		if crouch != _dpad_last_crouch:
			_dpad_last_crouch = crouch
			match_manager.submit_crouch(0, crouch)
		if jump_now and not _dpad_last_up:
			match_manager.submit_jump(0)
	_dpad_last_up = jump_now


func _release_dpad() -> void:
	_dpad_finger = -1
	_dpad_last_up = false
	dpad_knob.position = _dpad_knob_rest
	ind_left.color = IND_IDLE_COLOR
	ind_right.color = IND_IDLE_COLOR
	ind_down.color = IND_IDLE_COLOR
	ind_up.color = IND_IDLE_COLOR

	if is_instance_valid(match_manager):
		if not is_zero_approx(_dpad_last_axis):
			_dpad_last_axis = 0.0
			match_manager.submit_move_input(0, 0.0)
		if _dpad_last_crouch:
			_dpad_last_crouch = false
			match_manager.submit_crouch(0, false)


func _hit_test_button(pos: Vector2) -> StringName:
	var best_action: StringName = &""
	var best_dist: float = INF
	for action in _button_map:
		var panel: Panel = _button_map[action]
		var r: Rect2 = _global_rect_scaled(panel).grow(BUTTON_HIT_PAD)
		if r.has_point(pos):
			var d: float = pos.distance_to(r.get_center())
			if d < best_dist:
				best_dist = d
				best_action = action
	return best_action


func _press_button_visual(action: StringName, pressed: bool) -> void:
	var panel: Panel = _button_map.get(action, null)
	if panel == null:
		return

	if action == &"super_attack" and not pressed:
		_apply_super_visual(_super_ready)
	else:
		panel.add_theme_stylebox_override(
			"panel",
			_button_pressed_styles[action] if pressed else _button_base_styles[action]
		)

	if _button_press_tweens.has(action):
		var old_tw: Tween = _button_press_tweens[action]
		if old_tw != null and old_tw.is_valid():
			old_tw.kill()

	var tw: Tween = create_tween()
	_button_press_tweens[action] = tw
	if pressed:
		panel.scale = Vector2(0.90, 0.90)
		tw.tween_property(panel, "scale", Vector2(1.06, 1.06), 0.06)
	else:
		tw.tween_property(panel, "scale", Vector2.ONE, 0.07)


func _emit_block(held: bool) -> void:
	if is_instance_valid(match_manager):
		match_manager.submit_block(0, held)


func reset_touches() -> void:
	if _dpad_finger != -1:
		_release_dpad()
	for action in _button_map:
		_press_button_visual(action, false)
	_button_touches.clear()
	if not _block_held_fingers.is_empty():
		_block_held_fingers.clear()
		_emit_block(false)


func _set_keyboard_hidden(hide: bool) -> void:
	if hide == _hidden_for_keyboard:
		return
	_hidden_for_keyboard = hide
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	if hide:
		_fade_tween = create_tween()
		_fade_tween.tween_property(root_control, "modulate:a", 0.0, FADE_OUT_SEC)
	else:
		root_control.modulate.a = _user_opacity
