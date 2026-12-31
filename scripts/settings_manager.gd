class_name SettingsManager
extends Node
## Persists user preferences (SFX volume, touch opacity/scale, FPS overlay)
## in user://settings.cfg using ConfigFile.

signal settings_changed

const SETTINGS_PATH: String = "user://settings.cfg"
const SECTION: String = "settings"

var sfx_volume: float = 0.85
var touch_opacity: float = 0.85
var touch_scale: float = 1.0
var show_fps: bool = false

var _touch_controls: CanvasLayer = null
var _debug_overlay: CanvasLayer = null


func _ready() -> void:
	load_settings()
	_apply_audio()


func bind_targets(touch_ctrl: CanvasLayer, debug_ov: CanvasLayer) -> void:
	_touch_controls = touch_ctrl
	_debug_overlay = debug_ov
	apply_all()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	sfx_volume = clampf(float(cfg.get_value(SECTION, "sfx_volume", sfx_volume)), 0.0, 1.0)
	touch_opacity = clampf(float(cfg.get_value(SECTION, "touch_opacity", touch_opacity)), 0.35, 1.0)
	touch_scale = clampf(float(cfg.get_value(SECTION, "touch_scale", touch_scale)), 0.80, 1.25)
	show_fps = bool(cfg.get_value(SECTION, "show_fps", show_fps))


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value(SECTION, "sfx_volume", sfx_volume)
	cfg.set_value(SECTION, "touch_opacity", touch_opacity)
	cfg.set_value(SECTION, "touch_scale", touch_scale)
	cfg.set_value(SECTION, "show_fps", show_fps)
	cfg.save(SETTINGS_PATH)


func apply_all() -> void:
	_apply_audio()
	if is_instance_valid(_touch_controls):
		if _touch_controls.has_method("apply_user_settings"):
			_touch_controls.apply_user_settings(touch_opacity, touch_scale)
	if is_instance_valid(_debug_overlay):
		_debug_overlay.visible = show_fps
	settings_changed.emit()


func set_sfx_volume(vol: float) -> void:
	sfx_volume = clampf(vol, 0.0, 1.0)
	_apply_audio()
	save_settings()
	settings_changed.emit()


func set_touch_opacity(opacity: float) -> void:
	touch_opacity = clampf(opacity, 0.35, 1.0)
	if is_instance_valid(_touch_controls) and _touch_controls.has_method("apply_user_settings"):
		_touch_controls.apply_user_settings(touch_opacity, touch_scale)
	save_settings()
	settings_changed.emit()


func set_touch_scale(scale_val: float) -> void:
	touch_scale = clampf(scale_val, 0.80, 1.25)
	if is_instance_valid(_touch_controls) and _touch_controls.has_method("apply_user_settings"):
		_touch_controls.apply_user_settings(touch_opacity, touch_scale)
	save_settings()
	settings_changed.emit()


func set_show_fps(enabled: bool) -> void:
	show_fps = enabled
	if is_instance_valid(_debug_overlay):
		_debug_overlay.visible = show_fps
	save_settings()
	settings_changed.emit()


func _apply_audio() -> void:
	var bus_idx: int = AudioServer.get_bus_index(&"Master")
	if bus_idx < 0:
		return
	if sfx_volume <= 0.01:
		AudioServer.set_bus_mute(bus_idx, true)
	else:
		AudioServer.set_bus_mute(bus_idx, false)
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(sfx_volume))
