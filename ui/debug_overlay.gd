extends CanvasLayer
## Lightweight diagnostics overlay showing live FPS, frame time,
## active renderer backend, 3D internal render scale, and GPU name.

@onready var fps_label: Label = %FpsLabel
@onready var renderer_label: Label = %RendererLabel
@onready var detail_label: Label = %DetailLabel

var _update_accum: float = 0.0
var _renderer_name: String = ""
var _gpu_name: String = ""

const UPDATE_INTERVAL_SEC: float = 0.25


func _ready() -> void:
	_renderer_name = RenderingServer.get_current_rendering_method()
	_gpu_name = RenderingServer.get_video_adapter_name()
	if _gpu_name.is_empty():
		_gpu_name = "headless"
	elif _gpu_name.length() > 26:
		_gpu_name = _gpu_name.substr(0, 26) + "..."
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
	var scale_3d: float = get_viewport().scaling_3d_scale

	fps_label.text = "FPS: %d  (%.1f ms)" % [int(roundf(fps)), frame_ms]
	if fps >= 55.0:
		fps_label.modulate = Color(0.45, 0.96, 0.62, 1.0)
	elif fps >= 40.0:
		fps_label.modulate = Color(1.0, 0.8, 0.32, 1.0)
	else:
		fps_label.modulate = Color(1.0, 0.38, 0.38, 1.0)

	renderer_label.text = "Renderer: %s | 3D Scale: %.2f" % [_renderer_name, scale_3d]
	detail_label.text = "%dx%d | %s" % [vp_size.x, vp_size.y, _gpu_name]
