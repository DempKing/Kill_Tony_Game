extends Node
## Autoload "Sfx". Plays the game's sounds from assets/audio. Every one is
## original and synthesized by tools/make_sounds.py (no recordings, no
## recognizable music); see docs/ASSET_APPROVALS.md. Important sounds also
## raise a caption via the `subtitle` signal when subtitles are on.

signal subtitle(text: String)

const DIR := "res://assets/audio/"
const SUBTITLES: Dictionary = {
	"chuckle": "[a few chuckles]",
	"laugh": "[audience laughter]",
	"big_laugh": "[big laughter]",
	"applause": "[laughter and applause]",
	"clap": "[applause]",
	"groan": "[audience groans]",
	"silence": "[silence, a glass clinks]",
	"heckle": "[someone calls out]",
	"sting": "[band sting]",
	"rimshot": "[rimshot]",
	"playoff": "[the band plays you off]",
	"kitten": "[a kitten meows: one minute]",
	"bear": "[a bear roars]",
}

var _cache: Dictionary = {}
var _players: Array = []
var _music: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	for i in range(8):
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	add_child(_music)


func play(id: String) -> void:
	var stream := _stream_for(id)
	if stream == null:
		return
	for p in _players:
		var ap: AudioStreamPlayer = p
		if not ap.playing:
			ap.stream = stream
			# Small pitch changes keep repeated laughs from sounding copied.
			ap.pitch_scale = _rng.randf_range(0.94, 1.06) if id in ["chuckle", "laugh", "big_laugh", "applause", "groan", "paper"] else 1.0
			ap.play()
			break
	if SUBTITLES.has(id) and bool(GameSettings.values.get("subtitles", true)):
		subtitle.emit(str(SUBTITLES[id]))


## The laugh (or lack of one) for a scored joke.
func play_response(response: String) -> void:
	play(response if response in ["applause", "big_laugh", "laugh", "chuckle"] else "silence")


func play_music(id: String) -> void:
	var stream := _stream_for(id)
	if stream == null or (_music.playing and _music.stream == stream):
		return
	_music.stream = stream
	_music.bus = "Music" if id == "band_loop" else "Ambience"
	_music.play()


func stop_music() -> void:
	_music.stop()


func _stream_for(id: String) -> AudioStream:
	if not _cache.has(id):
		var path := DIR + id + ".ogg"
		var st: AudioStream = load(path) if ResourceLoader.exists(path) else null
		if st is AudioStreamOggVorbis:
			(st as AudioStreamOggVorbis).loop = id.ends_with("_loop")
		_cache[id] = st
	return _cache[id]
