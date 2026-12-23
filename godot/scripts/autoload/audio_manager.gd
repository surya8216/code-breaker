extends Node
## Immersive sci-fi horror audio engine:
## manages UI/world SFX, alternating footsteps, 3D spatial AudioStreamPlayer3D cues,
## looping facility ambience, dynamic tension music, and accessibility subtitles.

signal subtitle_triggered(text: String)

var _players: Dictionary = {}
var _streams: Dictionary = {}
var _ambient_player: AudioStreamPlayer = null
var _music_player: AudioStreamPlayer = null
var _footstep_toggle: int = 0
var _horror_intensity: float = 0.5
var _atmosphere_active: bool = false

const SOUND_FILES := {
	"ui_click": "res://audio/ui_click.wav",
	"terminal_open": "res://audio/terminal_open.wav",
	"robot_step": "res://audio/robot_step.wav",
	"success_chime": "res://audio/success_chime.wav",
	"error_buzz": "res://audio/error_buzz.wav",
	"door_open": "res://audio/door_open.wav",
	"ambient_facility_hum": "res://audio/ambient_facility_hum.wav",
	"horror_music_tension": "res://audio/horror_music_tension.wav",
	"footstep_metal_1": "res://audio/footstep_metal_1.wav",
	"footstep_metal_2": "res://audio/footstep_metal_2.wav",
	"light_flicker_buzz": "res://audio/light_flicker_buzz.wav",
	"horror_stinger": "res://audio/horror_stinger.wav",
	"robot_servo_whir": "res://audio/robot_servo_whir.wav",
	"door_alarm_pulse": "res://audio/door_alarm_pulse.wav",
	"flashlight_click": "res://audio/flashlight_click.wav"
}

const SUBTITLE_KEYS := {
	"terminal_open": "subtitle_terminal_open",
	"robot_step": "subtitle_robot_step",
	"success_chime": "subtitle_success",
	"error_buzz": "subtitle_error",
	"door_open": "subtitle_door_open",
	"light_flicker_buzz": "subtitle_light_flicker",
	"horror_stinger": "subtitle_horror_stinger",
	"door_alarm_pulse": "subtitle_door_alarm",
	"robot_servo_whir": "subtitle_robot_servo"
}

func _ready() -> void:
	for sound_name in SOUND_FILES:
		var path: String = SOUND_FILES[sound_name]
		if ResourceLoader.exists(path):
			var stream := load(path)
			if stream is AudioStream:
				_streams[sound_name] = stream
				if sound_name != "ambient_facility_hum" and sound_name != "horror_music_tension":
					var player := AudioStreamPlayer.new()
					player.stream = stream
					player.bus = "Master"
					add_child(player)
					_players[sound_name] = player

	_ambient_player = _create_loop_player("ambient_facility_hum", -14.0)
	_music_player = _create_loop_player("horror_music_tension", -16.0)
	GameState.settings_updated.connect(_apply_audio_settings)

func _create_loop_player(sound_name: String, default_db: float) -> AudioStreamPlayer:
	if not _streams.has(sound_name):
		return null
	var p := AudioStreamPlayer.new()
	var s: AudioStream = _streams[sound_name]
	if s is AudioStreamWAV:
		var wav := (s as AudioStreamWAV).duplicate() as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(wav.get_length() * float(wav.mix_rate))
		p.stream = wav
	else:
		p.stream = s
	p.volume_db = default_db
	p.bus = "Master"
	add_child(p)
	return p

func start_facility_atmosphere() -> void:
	_atmosphere_active = true
	_apply_audio_settings()
	if bool(GameState.settings.get("sound_enabled", true)):
		if _ambient_player != null and not _ambient_player.playing:
			_ambient_player.play()
		if _music_player != null and not _music_player.playing:
			_music_player.play()

func stop_facility_atmosphere() -> void:
	_atmosphere_active = false
	if _ambient_player != null:
		_ambient_player.stop()
	if _music_player != null:
		_music_player.stop()

func set_horror_intensity(level: float) -> void:
	_horror_intensity = clampf(level, 0.0, 1.0)
	_apply_audio_settings()

func _apply_audio_settings() -> void:
	var enabled := bool(GameState.settings.get("sound_enabled", true))
	if not enabled:
		if _ambient_player != null:
			_ambient_player.stop()
		if _music_player != null:
			_music_player.stop()
		return
	if _ambient_player != null:
		_ambient_player.volume_db = lerpf(-20.0, -10.0, _horror_intensity)
		if _atmosphere_active and not _ambient_player.playing:
			_ambient_player.play()
	if _music_player != null:
		_music_player.volume_db = lerpf(-28.0, -11.5, _horror_intensity)
		if _atmosphere_active and not _music_player.playing:
			_music_player.play()

func play_sfx(sound_name: String, volume_db: float = 0.0) -> void:
	if bool(GameState.settings.get("sound_enabled", true)) and _players.has(sound_name):
		var player: AudioStreamPlayer = _players[sound_name]
		player.volume_db = volume_db
		player.pitch_scale = 1.0
		player.play()

	_emit_subtitle(sound_name)

func play_footstep(volume_db: float = -8.5) -> void:
	_footstep_toggle = 1 - _footstep_toggle
	var key := "footstep_metal_1" if _footstep_toggle == 0 else "footstep_metal_2"
	if bool(GameState.settings.get("sound_enabled", true)) and _players.has(key):
		var player: AudioStreamPlayer = _players[key]
		player.volume_db = volume_db
		player.pitch_scale = randf_range(0.92, 1.08)
		player.play()

func play_spatial_sfx(sound_name: String, world_pos: Vector3, max_distance: float = 18.0, volume_db: float = 0.0) -> void:
	_emit_subtitle(sound_name)
	if not bool(GameState.settings.get("sound_enabled", true)):
		return
	if not _streams.has(sound_name):
		return

	var host := get_tree().current_scene
	if host == null:
		play_sfx(sound_name, volume_db)
		return

	var sp := AudioStreamPlayer3D.new()
	sp.stream = _streams[sound_name]
	sp.volume_db = volume_db
	sp.max_distance = max_distance
	sp.unit_size = 4.5
	sp.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	host.add_child(sp)
	sp.global_position = world_pos
	sp.finished.connect(sp.queue_free)
	sp.play()

func _emit_subtitle(sound_name: String) -> void:
	if bool(GameState.settings.get("subtitles", true)) and SUBTITLE_KEYS.has(sound_name):
		var sub_key: String = SUBTITLE_KEYS[sound_name]
		emit_signal("subtitle_triggered", Localization.get_text(sub_key, sub_key))
