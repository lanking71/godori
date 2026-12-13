class_name AudioBalance
extends RefCounted
## 효과음과 AI 음성 멘트의 소리 크기를 서로 어울리게 맞추는 값을 읽어요.
## 값은 python tools/make_sfx.py --balance 가 소리를 직접 재서 assets/sounds/sfx_gain.json 에 적어 둬요.
##   { "voice_gain_db": -2.2, "sfx": { "flip": -2.8, "miss": -14.8, ... } }   (dB: 클수록 커져요, 마이너스는 작게)
## 파일이 없으면 모두 0 (그대로) 이에요.

const PATH := "res://assets/sounds/sfx_gain.json"
## 이 범위 밖의 값은 잘못 적힌 걸로 보고 잘라요 (귀가 아프지 않게)
const MIN_DB := -30.0
const MAX_DB := 12.0


## 소리 크기 맞춤 값을 읽어요. 없거나 잘못되면 빈 사전이에요.
static func load_data() -> Dictionary:
	var parsed = null
	# 1) 리소스로 읽기 (내보낸 exe 안에서도 돼요)
	if ResourceLoader.exists(PATH):
		var res = ResourceLoader.load(PATH, "", ResourceLoader.CACHE_MODE_IGNORE)
		if res is JSON:
			parsed = res.data
	# 2) 안 되면 그냥 파일로 읽기
	if typeof(parsed) != TYPE_DICTIONARY and FileAccess.file_exists(PATH):
		parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


## 이 효과음에 더할 소리 크기 (dB)
static func sfx_gain_db(data: Dictionary, sound_name: String) -> float:
	var table = data.get("sfx", {})
	if typeof(table) != TYPE_DICTIONARY:
		return 0.0
	return _clean(table.get(sound_name, 0.0))


## AI 음성 멘트에 더할 소리 크기 (dB)
static func voice_gain_db(data: Dictionary) -> float:
	return _clean(data.get("voice_gain_db", 0.0))


static func _clean(value) -> float:
	if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
		return 0.0
	return clampf(float(value), MIN_DB, MAX_DB)
