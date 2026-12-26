extends Node3D
## Stage & combat bootstrap script for Step 3.
## Locks Engine.max_fps = 60 and connects MatchManager telemetry to DebugOverlay.
## Node references are wired directly in scenes/main.tscn so _ready() order is safe.

@onready var player_1: FighterController = $Fighters/Player1
@onready var player_2: FighterController = $Fighters/Player2
@onready var match_manager: MatchManager = $MatchManager
@onready var debug_overlay: CanvasLayer = $DebugOverlay


func _ready() -> void:
	Engine.max_fps = 60
	if debug_overlay.has_method("bind_match"):
		debug_overlay.bind_match(match_manager, player_1, player_2)
