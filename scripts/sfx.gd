extends Node
## Sound effects pool and background music.

const SFX := "res://assets/sfx/"
const MUSIC := {
	"menu": "res://assets/music/happy_adventure.mp3",
	"game": "res://assets/music/flowerbed_fields.ogg",
}
const SOUND_FILES := {
	"bounce": ["phaseJump1.ogg", "phaseJump2.ogg", "phaseJump3.ogg"],
	"coin": ["pepSound1.ogg"],
	"draw": ["pluck_001.ogg", "pluck_002.ogg"],
	"power": ["powerUp2.ogg"],
	"gust": ["powerUp7.ogg"],
	"shield_pop": ["impactPunch_medium_000.ogg"],
	"knock": ["impactSoft_medium_000.ogg"],
	"pop": ["lowDown.ogg"],
	"plant": ["impactSoft_heavy_001.ogg"],
	"click": ["click_002.ogg"],
	"select": ["select_002.ogg"],
	"start": ["highUp.ogg"],
	"game_over": ["jingles_PIZZI05.ogg"],
	"new_best": ["jingles_STEEL07.ogg"],
}

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next: int = 0
var _music: AudioStreamPlayer
var _current_music: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for key in SOUND_FILES:
		var list: Array = []
		for f in SOUND_FILES[key]:
			list.append(load(SFX + f))
		_streams[key] = list
	for i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	_music.volume_db = -9.0
	add_child(_music)
	AudioServer.set_bus_mute(0, Save.muted)


func play(sound: String, volume_db: float = 0.0, pitch: float = 1.0, pitch_jitter: float = 0.06) -> void:
	if not _streams.has(sound):
		return
	var list: Array = _streams[sound]
	var p: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = list[randi() % list.size()]
	p.volume_db = volume_db
	p.pitch_scale = pitch * (1.0 + randf_range(-pitch_jitter, pitch_jitter))
	p.play()


func play_music(which: String) -> void:
	if which == _current_music and _music.playing:
		return
	_current_music = which
	var stream: AudioStream = load(MUSIC[which])
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	_music.stream = stream
	_music.play()


func stop_music() -> void:
	_current_music = ""
	_music.stop()


func set_muted(m: bool) -> void:
	Save.muted = m
	Save.save_data()
	AudioServer.set_bus_mute(0, m)
