extends CanvasLayer
## Mortal Kombat 11-style fighting game HUD (native 2000x1200, pure StyleBoxFlat).
## Listens exclusively to MatchManager signals—contains zero combat logic.

const TRAIL_HOLD_SEC: float = 0.26
const TRAIL_DRAIN_SPEED: float = 480.0
const COMBO_FADE_DELAY_SEC: float = 0.85

@export var match_manager: MatchManager
@export var settings_manager: SettingsManager
@export var debug_overlay: CanvasLayer
@export var touch_controls: CanvasLayer

@onready var root_control: Control = $Root
@onready var top_bar: Control = $Root/TopBar
@onready var p1_hp_bar: ProgressBar = %P1HpBar
@onready var p1_trail_bar: ProgressBar = %P1TrailBar
@onready var p1_meter_bar: ProgressBar = %P1MeterBar
@onready var p2_hp_bar: ProgressBar = %P2HpBar
@onready var p2_trail_bar: ProgressBar = %P2TrailBar
@onready var p2_meter_bar: ProgressBar = %P2MeterBar

@onready var p1_pip_1: Panel = %P1Pip1
@onready var p1_pip_2: Panel = %P1Pip2
@onready var p2_pip_1: Panel = %P2Pip1
@onready var p2_pip_2: Panel = %P2Pip2

@onready var timer_label: Label = %TimerLabel
@onready var p1_combo_box: Control = %P1ComboBox
@onready var p1_combo_num: Label = %P1ComboNum
@onready var p2_combo_box: Control = %P2ComboBox
@onready var p2_combo_num: Label = %P2ComboNum

@onready var announce_label: Label = %AnnounceLabel
@onready var announce_sub_label: Label = %AnnounceSubLabel
@onready var rematch_box: HBoxContainer = %RematchBox
@onready var rematch_btn: Button = %RematchButton
@onready var match_title_btn: Button = %MatchTitleButton

@onready var pause_button: Button = %PauseButton
@onready var pause_layer: CanvasLayer = $PauseLayer
@onready var resume_btn: Button = %ResumeButton
@onready var restart_btn: Button = %RestartButton
@onready var toggle_fps_btn: Button = %ToggleFpsButton
@onready var toggle_ai_btn: Button = %ToggleAiButton
@onready var pause_title_btn: Button = %PauseTitleButton
@onready var sfx_label: Label = %SfxLabel
@onready var sfx_slider: HSlider = %SfxSlider
@onready var opacity_label: Label = %OpacityLabel
@onready var opacity_slider: HSlider = %OpacitySlider
@onready var scale_label: Label = %ScaleLabel
@onready var scale_slider: HSlider = %ScaleSlider

var _p1_target_hp: float = 1000.0
var _p2_target_hp: float = 1000.0
var _p1_trail_delay: float = 0.0
var _p2_trail_delay: float = 0.0

var _p1_combo_hide_timer: float = 0.0
var _p2_combo_hide_timer: float = 0.0
var _announce_tween: Tween = null
var _p1_combo_tween: Tween = null
var _p2_combo_tween: Tween = null
var _last_round_state: String = ""

var _pip_off_style: StyleBoxFlat
var _pip_p1_on_style: StyleBoxFlat
var _pip_p2_on_style: StyleBoxFlat
var _meter_p1_fill: StyleBoxFlat
var _meter_p2_fill: StyleBoxFlat
var _meter_full_fill: StyleBoxFlat


func _ready() -> void:
	_init_pip_styles()
	p1_combo_box.modulate.a = 0.0
	p2_combo_box.modulate.a = 0.0
	p1_combo_box.pivot_offset = p1_combo_box.size * 0.5
	p2_combo_box.pivot_offset = p2_combo_box.size * 0.5
	announce_label.modulate.a = 0.0
	announce_sub_label.modulate.a = 0.0
	announce_label.pivot_offset = announce_label.size * 0.5
	rematch_box.visible = false
	pause_layer.visible = false

	rematch_btn.pressed.connect(_on_rematch_pressed)
	match_title_btn.pressed.connect(_on_return_title_pressed)
	pause_button.pressed.connect(_on_pause_pressed)
	resume_btn.pressed.connect(_on_resume_pressed)
	restart_btn.pressed.connect(_on_restart_pressed)
	toggle_fps_btn.pressed.connect(_on_toggle_fps_pressed)
	toggle_ai_btn.pressed.connect(_on_toggle_ai_pressed)
	pause_title_btn.pressed.connect(_on_return_title_pressed)
	sfx_slider.value_changed.connect(_on_sfx_slider_changed)
	opacity_slider.value_changed.connect(_on_opacity_slider_changed)
	scale_slider.value_changed.connect(_on_scale_slider_changed)

	_apply_safe_area()
	get_viewport().size_changed.connect(_apply_safe_area)
	_sync_sliders_from_settings()

	if is_instance_valid(match_manager):
		match_manager.health_changed.connect(_on_health_changed)
		match_manager.super_meter_changed.connect(_on_super_meter_changed)
		match_manager.round_state_changed.connect(_on_round_state_changed)
		match_manager.combo_updated.connect(_on_combo_updated)
		_refresh_toggle_labels()
		_on_round_state_changed(
			match_manager.get_state_label(),
			match_manager.round_number,
			match_manager.p1_rounds,
			match_manager.p2_rounds,
			match_manager.timer_sec,
			match_manager.last_winner
		)


func _process(delta: float) -> void:
	_step_trail_bar(p1_trail_bar, _p1_target_hp, delta, true)
	_step_trail_bar(p2_trail_bar, _p2_target_hp, delta, false)

	if _p1_combo_hide_timer > 0.0:
		_p1_combo_hide_timer -= delta
		if _p1_combo_hide_timer <= 0.0:
			_fade_combo(p1_combo_box, false)
	if _p2_combo_hide_timer > 0.0:
		_p2_combo_hide_timer -= delta
		if _p2_combo_hide_timer <= 0.0:
			_fade_combo(p2_combo_box, false)


func _step_trail_bar(bar: ProgressBar, target: float, delta: float, is_p1: bool) -> void:
	if bar.value <= target:
		bar.value = target
		return
	if is_p1:
		if _p1_trail_delay > 0.0:
			_p1_trail_delay -= delta
			return
	else:
		if _p2_trail_delay > 0.0:
			_p2_trail_delay -= delta
			return
	bar.value = maxf(target, bar.value - TRAIL_DRAIN_SPEED * delta)


func _on_health_changed(player_idx: int, current_hp: int, max_hp: int) -> void:
	var hp: float = float(current_hp)
	var mhp: float = float(max_hp)
	if player_idx == 0:
		p1_hp_bar.max_value = mhp
		p1_trail_bar.max_value = mhp
		if hp >= p1_hp_bar.value:
			p1_trail_bar.value = hp
		elif hp < _p1_target_hp:
			_p1_trail_delay = TRAIL_HOLD_SEC
		_p1_target_hp = hp
		p1_hp_bar.value = hp
	elif player_idx == 1:
		p2_hp_bar.max_value = mhp
		p2_trail_bar.max_value = mhp
		if hp >= p2_hp_bar.value:
			p2_trail_bar.value = hp
		elif hp < _p2_target_hp:
			_p2_trail_delay = TRAIL_HOLD_SEC
		_p2_target_hp = hp
		p2_hp_bar.value = hp


func _on_super_meter_changed(player_idx: int, current_meter: float, max_meter: float) -> void:
	var is_full: bool = current_meter + 0.01 >= max_meter
	if player_idx == 0:
		p1_meter_bar.max_value = max_meter
		p1_meter_bar.value = current_meter
		p1_meter_bar.add_theme_stylebox_override("fill", _meter_full_fill if is_full else _meter_p1_fill)
	elif player_idx == 1:
		p2_meter_bar.max_value = max_meter
		p2_meter_bar.value = current_meter
		p2_meter_bar.add_theme_stylebox_override("fill", _meter_full_fill if is_full else _meter_p2_fill)


func _on_round_state_changed(
	state_name: String,
	round_number: int,
	p1_rounds: int,
	p2_rounds: int,
	timer_sec: int,
	winner: int
) -> void:
	timer_label.text = "%02d" % timer_sec
	timer_label.modulate = Color(1.0, 0.36, 0.32, 1.0) if timer_sec <= 10 else Color(1.0, 0.96, 0.88, 1.0)
	_update_round_pips(p1_rounds, p2_rounds)

	if state_name == _last_round_state:
		return
	_last_round_state = state_name

	match state_name:
		"TITLE":
			root_control.visible = false
			rematch_box.visible = false
			pause_layer.visible = false
			_set_touch_visible(false)
			if _announce_tween != null and _announce_tween.is_valid():
				_announce_tween.kill()
			announce_label.modulate.a = 0.0
			announce_sub_label.modulate.a = 0.0
		"READY":
			root_control.visible = true
			rematch_box.visible = false
			_set_touch_visible(true)
			_show_announcement("ROUND %d" % round_number, "GET READY", Color(1.0, 0.78, 0.24, 1.0), 0.95)
		"FIGHT":
			root_control.visible = true
			rematch_box.visible = false
			_set_touch_visible(true)
			_show_announcement("FIGHT!", "", Color(1.0, 0.42, 0.16, 1.0), 0.72)
		"FINISH_HIM":
			_show_announcement("FINISH HIM!", "LAND THE FINAL BLOW", Color(1.0, 0.22, 0.16, 1.0), 2.5)
		"KO":
			var sub: String = "DRAW" if winner == -1 else ("PLAYER 1 WINS" if winner == 0 else "PLAYER 2 WINS")
			_show_announcement("K.O.", sub, Color(1.0, 0.26, 0.22, 1.0), 1.9)
		"TIME":
			var sub: String = "DRAW" if winner == -1 else ("PLAYER 1 WINS" if winner == 0 else "PLAYER 2 WINS")
			_show_announcement("TIME OVER", sub, Color(1.0, 0.76, 0.26, 1.0), 1.9)
		"MATCH_OVER":
			var champion: String = "DRAW GAME" if winner == -1 else ("PLAYER 1 VICTORIOUS" if winner == 0 else "PLAYER 2 VICTORIOUS")
			_set_touch_visible(false)
			rematch_box.visible = true
			_show_announcement(champion, "", Color(1.0, 0.82, 0.26, 1.0), 99.0)


func _on_combo_updated(attacker_idx: int, hit_count: int) -> void:
	var box: Control = p1_combo_box if attacker_idx == 0 else p2_combo_box
	var num_lbl: Label = p1_combo_num if attacker_idx == 0 else p2_combo_num
	if hit_count < 2:
		if attacker_idx == 0:
			_p1_combo_hide_timer = COMBO_FADE_DELAY_SEC if box.modulate.a > 0.1 else 0.0
		else:
			_p2_combo_hide_timer = COMBO_FADE_DELAY_SEC if box.modulate.a > 0.1 else 0.0
		return

	num_lbl.text = "%d" % hit_count
	if attacker_idx == 0:
		_p1_combo_hide_timer = COMBO_FADE_DELAY_SEC
		_pop_combo(box, true)
	else:
		_p2_combo_hide_timer = COMBO_FADE_DELAY_SEC
		_pop_combo(box, false)


func _pop_combo(box: Control, is_p1: bool) -> void:
	var old_tw: Tween = _p1_combo_tween if is_p1 else _p2_combo_tween
	if old_tw != null and old_tw.is_valid():
		old_tw.kill()

	box.modulate.a = 1.0
	box.scale = Vector2(1.30, 1.30)
	var tw: Tween = create_tween()
	tw.tween_property(box, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if is_p1:
		_p1_combo_tween = tw
	else:
		_p2_combo_tween = tw


func _fade_combo(box: Control, _is_p1: bool) -> void:
	var tw: Tween = create_tween()
	tw.tween_property(box, "modulate:a", 0.0, 0.22)


func _show_announcement(title: String, subtitle: String, color: Color, hold_sec: float) -> void:
	if _announce_tween != null and _announce_tween.is_valid():
		_announce_tween.kill()

	announce_label.text = title
	announce_label.modulate = color
	announce_label.modulate.a = 0.0
	announce_label.scale = Vector2(1.45, 1.45)

	announce_sub_label.text = subtitle
	announce_sub_label.modulate.a = 0.0

	_announce_tween = create_tween()
	_announce_tween.set_parallel(true)
	_announce_tween.tween_property(announce_label, "modulate:a", 1.0, 0.14)
	_announce_tween.tween_property(announce_label, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if not subtitle.is_empty():
		_announce_tween.tween_property(announce_sub_label, "modulate:a", 1.0, 0.2)
	_announce_tween.set_parallel(false)
	_announce_tween.tween_interval(hold_sec)
	_announce_tween.set_parallel(true)
	_announce_tween.tween_property(announce_label, "modulate:a", 0.0, 0.26)
	_announce_tween.tween_property(announce_sub_label, "modulate:a", 0.0, 0.26)


func _update_round_pips(p1_rounds: int, p2_rounds: int) -> void:
	p1_pip_1.add_theme_stylebox_override("panel", _pip_p1_on_style if p1_rounds >= 1 else _pip_off_style)
	p1_pip_2.add_theme_stylebox_override("panel", _pip_p1_on_style if p1_rounds >= 2 else _pip_off_style)
	p2_pip_1.add_theme_stylebox_override("panel", _pip_p2_on_style if p2_rounds >= 1 else _pip_off_style)
	p2_pip_2.add_theme_stylebox_override("panel", _pip_p2_on_style if p2_rounds >= 2 else _pip_off_style)


func _init_pip_styles() -> void:
	_pip_off_style = StyleBoxFlat.new()
	_pip_off_style.bg_color = Color(0.1, 0.11, 0.15, 0.72)
	_pip_off_style.border_width_left = 2
	_pip_off_style.border_width_top = 2
	_pip_off_style.border_width_right = 2
	_pip_off_style.border_width_bottom = 2
	_pip_off_style.border_color = Color(0.65, 0.7, 0.8, 0.45)
	_pip_off_style.corner_radius_top_left = 6
	_pip_off_style.corner_radius_top_right = 6
	_pip_off_style.corner_radius_bottom_right = 6
	_pip_off_style.corner_radius_bottom_left = 6

	_pip_p1_on_style = _pip_off_style.duplicate()
	_pip_p1_on_style.bg_color = Color(0.28, 0.86, 1.0, 1.0)
	_pip_p1_on_style.border_color = Color(0.85, 0.96, 1.0, 1.0)

	_pip_p2_on_style = _pip_off_style.duplicate()
	_pip_p2_on_style.bg_color = Color(1.0, 0.56, 0.18, 1.0)
	_pip_p2_on_style.border_color = Color(1.0, 0.92, 0.72, 1.0)

	_meter_p1_fill = StyleBoxFlat.new()
	_meter_p1_fill.bg_color = Color(0.28, 0.84, 1.0, 1.0)
	_meter_p1_fill.corner_radius_top_left = 3
	_meter_p1_fill.corner_radius_top_right = 3
	_meter_p1_fill.corner_radius_bottom_right = 3
	_meter_p1_fill.corner_radius_bottom_left = 3

	_meter_p2_fill = _meter_p1_fill.duplicate()
	_meter_p2_fill.bg_color = Color(1.0, 0.50, 0.18, 1.0)

	_meter_full_fill = _meter_p1_fill.duplicate()
	_meter_full_fill.bg_color = Color(1.0, 0.86, 0.26, 1.0)


func open_pause_menu() -> void:
	_on_pause_pressed()


func close_pause_menu() -> void:
	_on_resume_pressed()


func _apply_safe_area() -> void:
	var insets: Dictionary = SafeAreaUtil.get_canvas_insets(get_viewport())
	top_bar.offset_left = 24.0 + float(insets["left"])
	top_bar.offset_right = -(24.0 + float(insets["right"]))
	top_bar.offset_top = 16.0 + float(insets["top"])
	top_bar.offset_bottom = top_bar.offset_top + 126.0


func _sync_sliders_from_settings() -> void:
	if not is_instance_valid(settings_manager):
		return
	sfx_slider.set_value_no_signal(settings_manager.sfx_volume)
	opacity_slider.set_value_no_signal(settings_manager.touch_opacity)
	scale_slider.set_value_no_signal(settings_manager.touch_scale)
	sfx_label.text = "SFX VOLUME: %d%%" % int(roundf(settings_manager.sfx_volume * 100.0))
	opacity_label.text = "TOUCH OPACITY: %d%%" % int(roundf(settings_manager.touch_opacity * 100.0))
	scale_label.text = "TOUCH SCALE: %d%%" % int(roundf(settings_manager.touch_scale * 100.0))


func _on_sfx_slider_changed(val: float) -> void:
	sfx_label.text = "SFX VOLUME: %d%%" % int(roundf(val * 100.0))
	if is_instance_valid(settings_manager):
		settings_manager.set_sfx_volume(val)


func _on_opacity_slider_changed(val: float) -> void:
	opacity_label.text = "TOUCH OPACITY: %d%%" % int(roundf(val * 100.0))
	if is_instance_valid(settings_manager):
		settings_manager.set_touch_opacity(val)


func _on_scale_slider_changed(val: float) -> void:
	scale_label.text = "TOUCH SCALE: %d%%" % int(roundf(val * 100.0))
	if is_instance_valid(settings_manager):
		settings_manager.set_touch_scale(val)


func _on_pause_pressed() -> void:
	if is_instance_valid(match_manager):
		match_manager.play_ui_click()
	get_tree().paused = true
	pause_layer.visible = true
	_sync_sliders_from_settings()
	_refresh_toggle_labels()
	if is_instance_valid(touch_controls) and touch_controls.has_method("reset_touches"):
		touch_controls.reset_touches()


func _on_resume_pressed() -> void:
	if is_instance_valid(match_manager):
		match_manager.play_ui_click()
	pause_layer.visible = false
	get_tree().paused = false


func _on_restart_pressed() -> void:
	pause_layer.visible = false
	rematch_box.visible = false
	get_tree().paused = false
	_last_round_state = ""
	if is_instance_valid(match_manager):
		match_manager.restart_match()


func _on_rematch_pressed() -> void:
	rematch_box.visible = false
	_last_round_state = ""
	if is_instance_valid(match_manager):
		match_manager.restart_match()


func _on_return_title_pressed() -> void:
	pause_layer.visible = false
	rematch_box.visible = false
	get_tree().paused = false
	_last_round_state = ""
	if is_instance_valid(match_manager):
		match_manager.play_ui_click()
		match_manager.return_to_title()


func _on_toggle_fps_pressed() -> void:
	if is_instance_valid(match_manager):
		match_manager.play_ui_click()
	if is_instance_valid(settings_manager):
		settings_manager.set_show_fps(not settings_manager.show_fps)
	elif is_instance_valid(debug_overlay):
		debug_overlay.visible = not debug_overlay.visible
	_refresh_toggle_labels()


func _on_toggle_ai_pressed() -> void:
	if is_instance_valid(match_manager):
		match_manager.set_ai_enabled(not match_manager.p2_ai_enabled)
	_refresh_toggle_labels()


func _set_touch_visible(vis: bool) -> void:
	if not is_instance_valid(touch_controls):
		return
	touch_controls.visible = vis
	if not vis and touch_controls.has_method("reset_touches"):
		touch_controls.reset_touches()


func _refresh_toggle_labels() -> void:
	var fps_on: bool = is_instance_valid(debug_overlay) and debug_overlay.visible
	toggle_fps_btn.text = "FPS OVERLAY: %s" % ("ON" if fps_on else "OFF")
	var ai_on: bool = is_instance_valid(match_manager) and match_manager.p2_ai_enabled
	toggle_ai_btn.text = "CPU AI (P2): %s" % ("ON" if ai_on else "OFF")
