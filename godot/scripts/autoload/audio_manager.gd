extends Node
## Plays short mobile-friendly feedback sounds and emits accessibility subtitles.

signal subtitle_triggered(text: String)

var _players: Dictionary = {}

const SOUND_FILES := {
	"ui_click": "res://audio/ui_click.wav",
	"terminal_open": "res://audio/terminal_open.wav",
	"robot_step": "res://audio/robot_step.wav",
	"success_chime": "res://audio/success_chime.wav",
	"error_buzz": "res://audio/error_buzz.wav",
	"door_open": "res://audio/door_open.wav"
}

const SUBTITLE_KEYS := {
	"terminal_open": "subtitle_terminal_open",
	"robot_step": "subtitle_robot_step",
	"success_chime": "subtitle_success",
	"error_buzz": "subtitle_error",
	"door_open": "subtitle_door_open"
}

func _ready() -> void:
	for sound_name in SOUND_FILES:
		var path: String = SOUND_FILES[sound_name]
		if ResourceLoader.exists(path):
			var stream := load(path)
			if stream is AudioStream:
				var player := AudioStreamPlayer.new()
				player.stream = stream
				player.bus = "Master"
				add_child(player)
				_players[sound_name] = player

func play_sfx(sound_name: String) -> void:
	if bool(GameState.settings.get("sound_enabled", true)) and _players.has(sound_name):
		var player: AudioStreamPlayer = _players[sound_name]
		player.play()

	if bool(GameState.settings.get("subtitles", true)) and SUBTITLE_KEYS.has(sound_name):
		var sub_key: String = SUBTITLE_KEYS[sound_name]
		emit_signal("subtitle_triggered", Localization.get_text(sub_key))
