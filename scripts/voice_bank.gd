class_name VoiceBank
extends Node
## AI 음성 멘트 담당이에요. (tools/make_voices.py 가 미리 만들어 둔 mp3 를 틀어 줘요)
##
## 쓰는 법:  voice_bank.say("turn", "bear_m")            → 곰돌이의 "내 차례" 멘트 중 하나를 무작위로
##           voice_bank.say("jokbo", "bear_m", "38광땡")  → 곰돌이의 38광땡 멘트
## 멘트를 찾는 순서: 그 캐릭터 멘트 → "전체"(all) 멘트 → 없으면 false 를 돌려줘요.
##   false 이면 부르는 쪽이 예전 방식(Windows 음성, 효과음)을 쓰면 돼요.
##
## 새 멘트가 나오면 이전 멘트는 멈춰요. 멘트가 끝나거나 멈추면 line_finished 방송을 해요.
## 멘트 목록은 assets/voices/manifest.json 에서 읽어요. 파일이 없으면 아무 소리도 안 내요.

## 멘트 하나가 끝났어요 (다 읽었거나, 멈췄거나, 틀지 못했을 때도 알려요)
signal line_finished

const DIR := "res://assets/voices/"
const MANIFEST_PATH := DIR + "manifest.json"
## 진행자("전체") 목소리의 캐릭터 이름표
const ALL := "all"
const SETTING_SECTION := "sound"
const SETTING_KEY := "ai_voice"

## F2 설정에서 켜고 끄는 값 (저장돼요)
var enabled := true
## 목소리 크기 (0 = 보통, -10 = 작게)
@export var volume_db: float = 0.0

## "언제|족보|캐릭터" → 파일 이름 목록
var _index := {}
var _player := AudioStreamPlayer.new()
## 지금 재생 순서표 (새 멘트가 나오면 숫자가 올라가서, 기다리던 예전 멘트는 취소돼요)
var _ticket := 0
var _busy := false
var _rng := RandomNumberGenerator.new()
## 효과음과 크기를 맞추려고 더하는 값 (dB). sfx_gain.json (python tools/make_sfx.py --balance) 에서 읽어요.
var _gain_db := 0.0
## 마지막으로 튼 파일 이름 (시험할 때 확인용)
var last_file := ""


func _ready() -> void:
	_rng.randomize()
	_gain_db = AudioBalance.voice_gain_db(AudioBalance.load_data())
	add_child(_player)
	_player.finished.connect(_on_player_finished)
	enabled = bool(SettingsStore.get_value(SETTING_SECTION, SETTING_KEY, true))
	reload()


## 멘트 목록 파일을 다시 읽어요. 읽은 멘트 묶음 수를 돌려줘요.
func reload() -> int:
	_index.clear()
	var parsed = null
	# 1) 리소스로 읽기 (내보낸 exe 안에서도 돼요. 캐시를 무시해서 새로 만든 목록을 바로 읽어요)
	if ResourceLoader.exists(MANIFEST_PATH):
		var res = ResourceLoader.load(MANIFEST_PATH, "", ResourceLoader.CACHE_MODE_IGNORE)
		if res is JSON:
			parsed = res.data
	# 2) 안 되면 그냥 파일로 읽기
	if typeof(parsed) != TYPE_DICTIONARY and FileAccess.file_exists(MANIFEST_PATH):
		parsed = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return 0
	load_manifest(parsed)
	return _index.size()


## 목록(사전)에서 찾아보기 표를 만들어요. (자동 테스트에서도 써요)
func load_manifest(data: Dictionary) -> void:
	_index.clear()
	for entry in data.get("lines", []):
		var names: Array[String] = []
		for item in entry.get("files", []):
			names.append(str(item.get("file", "")))
		if names.is_empty():
			continue
		_index[_key(str(entry.get("when", "")), str(entry.get("hand", "")), str(entry.get("char", "")))] = names


## 목소리 파일이 하나라도 있는지 (없으면 F2 에서 회색으로 보여 줘요)
func has_files() -> bool:
	return not _index.is_empty()


## 켜져 있고 파일도 있어서 지금 쓸 수 있는지
func is_active() -> bool:
	return enabled and has_files()


## F2 에서 켜고 끄기 (저장돼요). 끄면 하던 멘트도 멈춰요.
func set_enabled(value: bool) -> void:
	enabled = value
	SettingsStore.set_values(SETTING_SECTION, {SETTING_KEY: enabled})
	if not enabled:
		stop()


## 이 멘트가 있는지만 알려 줘요 (그 캐릭터 → 전체 순서로 찾아요).
func has_line(when: String, char_id: String, hand: String = "") -> bool:
	return pick_file(when, char_id, hand) != ""


## 멘트 파일 하나를 골라요. 같은 칸에 여러 줄이면 무작위예요. 없으면 "".
## 찾는 순서: 그 캐릭터 → 전체
func pick_file(when: String, char_id: String, hand: String = "") -> String:
	for who in [char_id, ALL]:
		if who == "":
			continue
		var names: Array = _index.get(_key(when, hand, who), [])
		if not names.is_empty():
			return names[_rng.randi_range(0, names.size() - 1)]
	return ""


## 멘트를 말해요. delay 초 뒤에 시작해요 (효과음이 끝나길 기다릴 때).
## 말할 멘트를 찾았으면 true (그러면 부르는 쪽은 예전 방식을 건너뛰면 돼요). 없거나 꺼져 있으면 false.
func say(when: String, char_id: String, hand: String = "", delay: float = 0.0) -> bool:
	if not is_active():
		return false
	var file := pick_file(when, char_id, hand)
	if file == "":
		return false
	stop()  # 이전 멘트는 멈춰요
	_ticket += 1
	_busy = true
	_start_later(file, delay, _ticket)
	return true


## 지금 말하는 중이거나 말하려고 기다리는 멘트가 있는지
func is_busy() -> bool:
	return _busy


## 하던 멘트와 기다리던 멘트를 모두 멈춰요. (멘트가 있었으면 line_finished 방송)
func stop() -> void:
	_ticket += 1
	_player.stop()
	if _busy:
		_busy = false
		line_finished.emit()


func _start_later(file: String, delay: float, ticket: int) -> void:
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	if ticket != _ticket:
		return  # 그 사이에 새 멘트가 나왔거나 멈췄어요
	var stream := _load_stream(file)
	if stream == null:
		_finish(ticket)
		return
	last_file = file
	_player.stream = stream
	_player.volume_db = volume_db + _gain_db
	_player.play()
	# 소리 장치가 없어서 끝 신호가 안 와도 멈추지 않게, 길이만큼 기다렸다가 끝낸 걸로 쳐요
	await get_tree().create_timer(stream.get_length() + 1.0).timeout
	_finish(ticket)


func _on_player_finished() -> void:
	_finish(_ticket)


func _finish(ticket: int) -> void:
	if ticket != _ticket or not _busy:
		return
	_busy = false
	line_finished.emit()


static func _load_stream(file: String) -> AudioStream:
	var path := DIR + file
	if not ResourceLoader.exists(path):
		return null
	return load(path) as AudioStream


static func _key(when: String, hand: String, char_id: String) -> String:
	return "%s|%s|%s" % [when, hand, char_id]
