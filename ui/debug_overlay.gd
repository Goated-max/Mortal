extends CanvasLayer
## Lightweight diagnostics overlay displaying live FPS, true rolling frame time
## in milliseconds, active renderer, 3D scale, GPU name, and basic combat state.

@onready var fps_label: Label = %FpsLabel
@onready var renderer_label: Label = %RendererLabel
@onready var detail_label: Label = %DetailLabel
@onready var combat_label: Label = %CombatLabel

var _update_accum: float = 0.0
var _frame_ms_sum: float = 0.0
var _frame_count: int = 0
var _max_frame_ms: float = 0.0
var _renderer_name: String = ""
var _gpu_name: String = ""

var _match_mgr: MatchManager = null
var _p1: FighterController = null
var _p2: FighterController = null

const UPDATE_INTERVAL_SEC: float = 0.25


func _ready() -> void:
	_renderer_name = RenderingServer.get_current_rendering_method()
	_gpu_name = RenderingServer.get_video_adapter_name()
	if _gpu_name.is_empty():
		_gpu_name = "headless"
	elif _gpu_name.length() > 24:
		_gpu_name = _gpu_name.substr(0, 24) + "..."
	_refresh_readout(0.0, 0.0)


func bind_match(mgr: MatchManager, p1: FighterController, p2: FighterController) -> void:
	_match_mgr = mgr
	_p1 = p1
	_p2 = p2


func _process(delta: float) -> void:
	var dt_ms: float = delta * 1000.0
	_frame_ms_sum += dt_ms
	_frame_count += 1
	if dt_ms > _max_frame_ms:
		_max_frame_ms = dt_ms

	_update_accum += delta
	if _update_accum >= UPDATE_INTERVAL_SEC:
		var avg_ms: float = _frame_ms_sum / maxf(float(_frame_count), 1.0)
		var peak_ms: float = _max_frame_ms
		_frame_ms_sum = 0.0
		_frame_count = 0
		_max_frame_ms = 0.0
		_update_accum = 0.0
		_refresh_readout(avg_ms, peak_ms)


func _refresh_readout(avg_ms: float, peak_ms: float) -> void:
	var fps: float = Engine.get_frames_per_second()
	var vp_size: Vector2i = DisplayServer.window_get_size()
	var scale_3d: float = get_viewport().scaling_3d_scale

	if avg_ms > 0.0:
		fps_label.text = "FPS: %d | %.1f ms (peak %.1f)" % [int(roundf(fps)), avg_ms, peak_ms]
	else:
		fps_label.text = "FPS: %d | -- ms" % int(roundf(fps))

	if fps >= 55.0:
		fps_label.modulate = Color(0.45, 0.96, 0.62, 1.0)
	elif fps >= 40.0:
		fps_label.modulate = Color(1.0, 0.8, 0.32, 1.0)
	else:
		fps_label.modulate = Color(1.0, 0.38, 0.38, 1.0)

	renderer_label.text = "Renderer: %s | 3D Scale: %.2f" % [_renderer_name, scale_3d]
	detail_label.text = "%dx%d | %s" % [vp_size.x, vp_size.y, _gpu_name]

	if is_instance_valid(_match_mgr) and is_instance_valid(_p1) and is_instance_valid(_p2):
		var s1: String = FighterStateMachine.get_state_name(_p1.fsm.current_state)
		var s2: String = FighterStateMachine.get_state_name(_p2.fsm.current_state)
		combat_label.text = "R%d %02ds [%s]  P1 %d (%s)  |  P2 %d (%s)" % [
			_match_mgr.round_number,
			_match_mgr.timer_sec,
			_match_mgr.get_state_label(),
			_p1.health,
			s1,
			_p2.health,
			s2,
		]
