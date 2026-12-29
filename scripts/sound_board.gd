class_name SoundBoard
extends Node
## 효과음 담당이에요. play("flip") 처럼 이름만 말하면 그 소리를 내요.
## 소리 파일은 assets/sounds/ 에 있어요.
##   - 새 소리: tools/make_sfx.py 로 ElevenLabs 에서 만들어 --pick 으로 고른 이름.mp3 (먼저 써요)
##   - 예전 소리: tools/make_sounds.py 로 직접 만든 이름.wav (새 소리가 없을 때 대신해요. 지우지 않아요)
## 파일이 없으면 조용히 넘어가요.
## 소리 크기는 sfx_gain.json (python tools/make_sfx.py --balance) 에 적힌 값으로 음성 멘트와 맞춰요.

const SOUND_DIR := "res://assets/sounds/"
## 소리 이름들: 뒤집기, 좌악~, 손으로 딱!, 섞기, 패 돌리기(슉-탁), 차례, 헛방, 승리, 무승부,
## 족보 공개 (끗, 좋은 끗, 땡, 광땡), 고르기 화면 (고르기, 되돌리기, 시작)
const NAMES := ["flip", "slide", "slap", "shuffle", "deal", "turn", "miss", "win", "draw",
		"hand_kkeut", "hand_good", "hand_ddaeng", "hand_gwang", "select", "cancel", "start"]
## 소리 파일 종류. 앞에 있는 것부터 찾아요. (새 소리 mp3 → 예전 소리 wav)
const EXTENSIONS := ["mp3", "ogg", "wav"]
## 새 이름의 파일이 없을 때 대신 낼 예전 소리: 이름 → [대신할 소리, 피치 배율]
const FALLBACKS := {"select": ["flip", 1.25], "cancel": ["flip", 0.8], "start": ["turn", 1.0]}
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
## 소리마다 더할 크기 (dB). 음성 멘트와 어울리게 sfx_gain.json 에서 읽어요.
var _gains: Dictionary = {}


func _ready() -> void:
	_gains = AudioBalance.load_data()
	for sound_name in NAMES:
		for ext in EXTENSIONS:
			var path: String = SOUND_DIR + sound_name + "." + ext
			if not ResourceLoader.exists(path):
				continue
			var stream = load(path)
			if stream != null:
				_streams[sound_name] = stream
				break  # 가장 앞에 있는 종류(새 소리)를 써요
	for i in range(CHANNELS):
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)


## 이름에 맞는 소리를 내요. 이미 다른 소리가 나는 중이어도 겹쳐서 나요.
func play(sound_name: String, pitch: float = 1.0) -> void:
	if not enabled:
		return
	var found := resolve(sound_name, func(n: String) -> bool: return _streams.has(n))
	var real_name: String = found[0]
	if real_name == "":
		return
	var player := _players[_next]
	_next = (_next + 1) % _players.size()
	player.stream = _streams[real_name]
	player.volume_db = volume_db + AudioBalance.sfx_gain_db(_gains, real_name)  # 음성 멘트와 크기 맞추기
	player.pitch_scale = pitch * float(found[1])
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
	return resolve(sound_name, func(n: String) -> bool: return _streams.has(n))[0] != ""


## 어떤 소리를 낼지 정해요. 돌려주는 값: [실제 소리 이름, 피치 배율] (못 찾으면 ["", 1.0])
## 그 이름의 소리가 있으면 그대로, 없으면 FALLBACKS 의 예전 소리로 대신해요.
## has_stream = 이름을 주면 그 소리가 있는지 알려 주는 함수 (시험할 때 가짜를 넣을 수 있어요)
static func resolve(sound_name: String, has_stream: Callable) -> Array:
	if has_stream.call(sound_name):
		return [sound_name, 1.0]
	if FALLBACKS.has(sound_name):
		var fallback: Array = FALLBACKS[sound_name]
		if has_stream.call(fallback[0]):
			return [fallback[0], fallback[1]]
	return ["", 1.0]


## 이름에 해당하는 소리 파일 경로를 찾아요 (새 소리 mp3 → ogg → 예전 wav 순서). 없으면 "".
static func find_path(sound_name: String, exists: Callable) -> String:
	for ext in EXTENSIONS:
		var path: String = SOUND_DIR + sound_name + "." + ext
		if exists.call(path):
			return path
	return ""
