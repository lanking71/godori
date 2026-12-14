extends SceneTree
## AI 음성 멘트 찾기 규칙 자동 테스트예요.
## 실행: godot --headless -s res://tests/test_voice_bank.gd
## 찾는 순서: 그 캐릭터 멘트 → "전체"(all) 멘트 → 없으면 못 찾음 ("" 또는 false)

var passed := 0
var failed := 0


func _report(ok: bool, text: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  실패: ", text)


func _init() -> void:
	var bank := VoiceBank.new()  # 장면에 붙이지 않아서 저장 설정은 건드리지 않아요
	_report(not bank.has_files(), "목록이 없으면 파일 없음")
	_report(not bank.is_active(), "목록이 없으면 쓸 수 없음")
	_report(not bank.say("turn", "bear_m"), "목록이 없으면 say 는 false (예전 방식으로 넘어가요)")

	bank.load_manifest({"version": 1, "lines": [
		{"when": "turn", "hand": "", "char": "bear_m", "files": [{"file": "turn__bear_m__1.mp3"}, {"file": "turn__bear_m__2.mp3"}]},
		{"when": "turn", "hand": "", "char": "all", "files": [{"file": "turn__all__1.mp3"}]},
		{"when": "miss", "hand": "", "char": "all", "files": [{"file": "miss__all__1.mp3"}]},
		{"when": "jokbo", "hand": "삼팔광땡", "char": "all", "files": [{"file": "jokbo__38gwang__all__1.mp3"}]},
		{"when": "jokbo", "hand": "삼팔광땡", "char": "dog_f", "files": [{"file": "jokbo__38gwang__dog_f__1.mp3"}]},
		{"when": "pick", "hand": "", "char": "bear_f", "files": []},
	]})
	_report(bank.has_files(), "목록을 읽으면 파일 있음")
	_report(bank.is_active(), "켜져 있고 파일이 있으면 쓸 수 있음")

	# 1) 그 캐릭터 멘트가 먼저
	var got := bank.pick_file("turn", "bear_m")
	_report(got.begins_with("turn__bear_m__"), "곰돌이 내차례 → 곰돌이 멘트 (%s)" % got)
	# 같은 칸 여러 줄이면 둘 다 나올 수 있어요 (무작위)
	var seen := {}
	for i in range(80):
		seen[bank.pick_file("turn", "bear_m")] = true
	_report(seen.size() == 2, "여러 줄이면 무작위로 둘 다 나옴 (%d가지)" % seen.size())

	# 2) 그 캐릭터 멘트가 없으면 "전체" 멘트
	_report(bank.pick_file("turn", "tiger_f") == "turn__all__1.mp3", "호순이 내차례(멘트 없음) → 전체 멘트")
	_report(bank.pick_file("miss", "bear_m") == "miss__all__1.mp3", "곰돌이 놓침(전체만 있음) → 전체 멘트")
	_report(bank.pick_file("turn", "") == "turn__all__1.mp3", "캐릭터가 비어 있으면 전체 멘트")

	# 3) 둘 다 없으면 못 찾음
	_report(bank.pick_file("deal", "bear_m") == "", "패돌리기는 아무 멘트 없음 → \"\"")
	_report(not bank.has_line("deal", "bear_m"), "has_line 도 false")
	_report(not bank.say("deal", "bear_m"), "멘트가 없으면 say 는 false")
	_report(bank.pick_file("pick", "bear_f") == "", "파일 목록이 빈 칸은 없는 것과 같음")

	# 4) 족보는 족보 이름까지 맞아야 해요
	_report(bank.pick_file("jokbo", "dog_f", "삼팔광땡") == "jokbo__38gwang__dog_f__1.mp3", "멍순이 삼팔광땡 → 멍순이 멘트")
	_report(bank.pick_file("jokbo", "bear_m", "삼팔광땡") == "jokbo__38gwang__all__1.mp3", "곰돌이 삼팔광땡 → 전체 멘트")
	_report(bank.pick_file("jokbo", "bear_m", "육땡") == "", "육땡은 멘트가 없음")
	_report(bank.pick_file("jokbo", "bear_m") == "", "족보 이름 없이 찾으면 못 찾음")

	# 5) 꺼 두면 쓸 수 없어요
	bank.enabled = false
	_report(not bank.is_active(), "꺼 두면 쓸 수 없음")
	_report(not bank.say("turn", "bear_m"), "꺼 두면 say 는 false")
	bank.enabled = true

	bank.free()
	print("통과 %d개, 실패 %d개" % [passed, failed])
	if failed == 0:
		print("모두 통과!")
	quit(1 if failed > 0 else 0)
