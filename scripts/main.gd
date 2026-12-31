extends Node3D
## Stage & combat bootstrap script for Step 7 (Final Android tablet polish).
## Handles Engine.max_fps = 60, Android lifecycle auto-pause, Back button
## navigation, persistent settings wiring, and debug overlay binding.

@onready var player_1: FighterController = $Fighters/Player1
@onready var player_2: FighterController = $Fighters/Player2
@onready var match_manager: MatchManager = $MatchManager
@onready var settings_manager: SettingsManager = $SettingsManager
@onready var battle_hud: CanvasLayer = $BattleHUD
@onready var touch_controls: CanvasLayer = $TouchControls
@onready var debug_overlay: CanvasLayer = $DebugOverlay


func _ready() -> void:
	Engine.max_fps = 60
	get_tree().set_auto_accept_quit(false)
	get_tree().set_quit_on_go_back(false)

	if is_instance_valid(settings_manager):
		settings_manager.bind_targets(touch_controls, debug_overlay)
	if debug_overlay.has_method("bind_match"):
		debug_overlay.bind_match(match_manager, player_1, player_2)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if not is_instance_valid(match_manager) or not is_instance_valid(battle_hud):
			return
		var st: String = match_manager.get_state_label()
		if st in ["READY", "FIGHT", "FINISH_HIM"] and not get_tree().paused:
			battle_hud.open_pause_menu()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_handle_android_back()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		get_tree().quit()


func _handle_android_back() -> void:
	if not is_instance_valid(match_manager) or not is_instance_valid(battle_hud):
		return
	var st: String = match_manager.get_state_label()
	if st == "TITLE":
		get_tree().quit()
	elif get_tree().paused:
		battle_hud.close_pause_menu()
	elif st == "MATCH_OVER":
		match_manager.return_to_title()
	else:
		battle_hud.open_pause_menu()
