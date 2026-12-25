extends CanvasLayer
## Minimal performance overlay for verifying frame pacing, viewport size,
## and active mobile rendering backend on target hardware.

@onready var fps_label: Label = %FpsLabel
@onready var detail_label: Label = %DetailLabel

var _update_accum: float = 0.0
var _renderer_summary: String = ""

const UPDATE_INTERVAL_SEC: float = 0.25


func _ready() -> void:
	var method: String = RenderingServer.get_current_rendering_method()
	var gpu: String = RenderingServer.get_video_adapter_name()
	if gpu.is_empty():
		gpu = "headless"
	elif gpu.length() > 26:
		gpu = gpu.substr(0, 26) + "..."
	_renderer_summary = "%s | %s" % [method, gpu]
	_refresh_readout()


func _process(delta: float) -> void:
	_update_accum += delta
	if _update_accum >= UPDATE_INTERVAL_SEC:
		_update_accum = 0.0
		_refresh_readout()


func _refresh_readout() -> void:
	var fps: float = Engine.get_frames_per_second()
	var frame_ms: float = 1000.0 / maxf(fps, 1.0)
	var vp_size: Vector2i = DisplayServer.window_get_size()

	fps_label.text = "FPS: %d  (%.1f ms)" % [int(roundf(fps)), frame_ms]
	if fps >= 55.0:
		fps_label.modulate = Color(0.45, 0.96, 0.62, 1.0)
	elif fps >= 40.0:
		fps_label.modulate = Color(1.0, 0.8, 0.32, 1.0)
	else:
		fps_label.modulate = Color(1.0, 0.38, 0.38, 1.0)

	detail_label.text = "%dx%d | %s" % [vp_size.x, vp_size.y, _renderer_summary]
