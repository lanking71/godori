class_name SoundBoard
extends Node
## 효과음 담당이에요. play("flip") 처럼 이름만 말하면 그 소리를 내요.
## 소리 파일은 assets/sounds/ 에 있어요. (tools/make_sounds.py 로 직접 만든 소리)
## 파일이 없으면 조용히 넘어가요.

const SOUND_DIR := "res://assets/sounds/"
## 소리 이름들: 뒤집기, 좌악~, 섞기, 패 돌리기(슉-탁), 차례, 헛방, 승리, 무승부,
## 족보 공개 (끗, 좋은 끗, 땡, 광땡)
const NAMES := ["flip", "slide", "shuffle", "deal", "turn", "miss", "win", "draw",
		"hand_kkeut", "hand_good", "hand_ddaeng", "hand_gwang"]
## 소리를 동시에 몇 개까지 낼 수 있는지
const CHANNELS := 6

## 소리를 낼 때마다 알려줘요. (테스트에서 어떤 소리가 났는지 확인할 때 써요)
signal played(sound_name: String)

## 소리를 켤지 (S 키로 끄고 켤 수 있어요)
@export var enabled: bool = true
## 전체 소리 크기 (0 = 보통, -10 = 작게)
@export var volume_db: float = 0.0

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	for sound_name in NAMES:
		var path: String = SOUND_DIR + sound_name + ".wav"
		if ResourceLoader.exists(path):
			_streams[sound_name] = load(path)
	for i in range(CHANNELS):
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)


## 이름에 맞는 소리를 내요. 이미 다른 소리가 나는 중이어도 겹쳐서 나요.
func play(sound_name: String, pitch: float = 1.0) -> void:
	if not enabled or not _streams.has(sound_name):
		return
	var player := _players[_next]
	_next = (_next + 1) % _players.size()
	player.stream = _streams[sound_name]
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.play()
	played.emit(sound_name)


## 소리 켜기/끄기. 바뀐 뒤 상태(true = 켜짐)를 돌려줘요.
func toggle() -> bool:
	enabled = not enabled
	if not enabled:
		for player in _players:
			player.stop()
	return enabled


func has_sound(sound_name: String) -> bool:
	return _streams.has(sound_name)
