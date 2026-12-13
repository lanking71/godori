extends SceneTree
## 효과음 고르기 규칙과 소리 크기 맞춤 값 자동 테스트예요.
## 실행: godot --headless -s res://tests/test_sound_board.gd
## 규칙: 새 소리(mp3)가 있으면 그걸, 없으면 예전 소리(wav)를, 새 이름(select, cancel, start)은 없으면 예전 소리로 대신해요.

var passed := 0
var failed := 0


func _report(ok: bool, text: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  실패: ", text)


func _init() -> void:
	_test_find_path()
	_test_resolve()
	_test_balance_values()
	await _test_real_files()
	print("통과 %d개, 실패 %d개" % [passed, failed])
	if failed == 0:
		print("모두 통과!")
	quit(1 if failed > 0 else 0)


## 파일 종류 순서: 새 소리 mp3 → ogg → 예전 wav
func _test_find_path() -> void:
	var dir := SoundBoard.SOUND_DIR
	var both := func(p: String) -> bool: return p in [dir + "flip.mp3", dir + "flip.wav"]
	_report(SoundBoard.find_path("flip", both) == dir + "flip.mp3", "mp3 와 wav 가 둘 다 있으면 mp3 (새 소리 우선)")
	var only_wav := func(p: String) -> bool: return p == dir + "flip.wav"
	_report(SoundBoard.find_path("flip", only_wav) == dir + "flip.wav", "wav 만 있으면 wav (예전 소리로 대신)")
	var ogg_wav := func(p: String) -> bool: return p in [dir + "flip.ogg", dir + "flip.wav"]
	_report(SoundBoard.find_path("flip", ogg_wav) == dir + "flip.ogg", "ogg 가 wav 보다 먼저")
	var none := func(_p: String) -> bool: return false
	_report(SoundBoard.find_path("flip", none) == "", "아무것도 없으면 빈 글자")


## 새 이름은 파일이 없으면 예전 소리로 대신해요
func _test_resolve() -> void:
	var has_all := func(n: String) -> bool: return true
	var r := SoundBoard.resolve("select", has_all)
	_report(r[0] == "select" and is_equal_approx(r[1], 1.0), "select 파일이 있으면 그대로 (%s)" % str(r))
	var only_old := func(n: String) -> bool: return n in ["flip", "turn", "deal"]
	r = SoundBoard.resolve("select", only_old)
	_report(r[0] == "flip" and is_equal_approx(r[1], 1.25), "select 가 없으면 flip 을 높게 (%s)" % str(r))
	r = SoundBoard.resolve("cancel", only_old)
	_report(r[0] == "flip" and is_equal_approx(r[1], 0.8), "cancel 이 없으면 flip 을 낮게 (%s)" % str(r))
	r = SoundBoard.resolve("start", only_old)
	_report(r[0] == "turn", "start 가 없으면 turn (%s)" % str(r))
	r = SoundBoard.resolve("flip", only_old)
	_report(r[0] == "flip" and is_equal_approx(r[1], 1.0), "원래 있는 소리는 그대로")
	var nothing := func(_n: String) -> bool: return false
	_report(SoundBoard.resolve("select", nothing)[0] == "", "대신할 소리도 없으면 조용히 (빈 이름)")
	_report(SoundBoard.resolve("모르는이름", only_old)[0] == "", "모르는 이름은 조용히")


## sfx_gain.json 값 읽기: 없거나 잘못돼도 0, 너무 큰 값은 잘라요
func _test_balance_values() -> void:
	var data := {"voice_gain_db": -2.2, "sfx": {"flip": -2.8, "miss": -14.8, "huge": 99, "bad": "큰소리"}}
	_report(is_equal_approx(AudioBalance.sfx_gain_db(data, "flip"), -2.8), "효과음 보정값 읽기")
	_report(is_equal_approx(AudioBalance.sfx_gain_db(data, "miss"), -14.8), "miss 보정값")
	_report(is_equal_approx(AudioBalance.sfx_gain_db(data, "없는소리"), 0.0), "목록에 없으면 0")
	_report(is_equal_approx(AudioBalance.sfx_gain_db(data, "huge"), AudioBalance.MAX_DB), "너무 큰 값은 잘라요")
	_report(is_equal_approx(AudioBalance.sfx_gain_db(data, "bad"), 0.0), "숫자가 아니면 0")
	_report(is_equal_approx(AudioBalance.voice_gain_db(data), -2.2), "음성 보정값 읽기")
	_report(is_equal_approx(AudioBalance.voice_gain_db({}), 0.0), "빈 파일이면 음성 보정 0")
	_report(is_equal_approx(AudioBalance.sfx_gain_db({"sfx": 5}, "flip"), 0.0), "sfx 칸이 잘못돼도 0")


## 진짜 파일: 예전 wav 가 지워지지 않았고, 모든 소리가 낼 수 있어야 해요
func _test_real_files() -> void:
	for sound_name in SoundBoard.NAMES:
		if SoundBoard.FALLBACKS.has(sound_name):
			continue  # 새 이름은 아래에서 대신할 소리로 확인해요
		var path := SoundBoard.find_path(sound_name, func(p: String) -> bool: return ResourceLoader.exists(p))
		_report(path != "", "%s 소리 파일이 있음 (%s)" % [sound_name, path])
		_report(ResourceLoader.exists(SoundBoard.SOUND_DIR + sound_name + ".wav"), "%s 예전 wav 가 남아 있음" % sound_name)
	var board := SoundBoard.new()
	root.add_child(board)
	await process_frame  # 한 프레임 뒤에 _ready 가 소리를 불러와요
	for sound_name in SoundBoard.NAMES:
		_report(board.has_sound(sound_name), "%s 는 소리를 낼 수 있음 (새 소리나 예전 소리로)" % sound_name)
	var heard: Array[String] = []
	board.played.connect(func(n: String): heard.append(n))
	board.play("select")
	_report(heard == ["select"], "select 를 부르면 played 방송 (%s)" % str(heard))
	var fallback_pitch: float = board._players[0].pitch_scale
	if not ResourceLoader.exists(SoundBoard.SOUND_DIR + "select.mp3"):
		_report(is_equal_approx(fallback_pitch, 1.25), "select 파일이 없으면 flip 을 1.25 배 높게 (%f)" % fallback_pitch)
	# 실제 보정 파일
	var data := AudioBalance.load_data()
	if not data.is_empty():
		_report(typeof(data.get("sfx")) == TYPE_DICTIONARY and data["sfx"].has("flip"), "sfx_gain.json 에 효과음 값이 있음")
		_report(AudioBalance.voice_gain_db(data) <= 6.0, "음성 보정값이 범위 안")
	board.queue_free()
