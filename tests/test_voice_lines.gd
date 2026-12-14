extends SceneTree
## 음성 멘트 표(tools/voice_lines.csv)에 옛 족보 말이 남지 않았는지,
## 만들어 둔 음성(manifest.json)이 표와 같은 말인지 확인하는 자동 테스트예요.
## 실행: godot --headless -s res://tests/test_voice_lines.gd

const CSV_PATH := "res://tools/voice_lines.csv"

var passed := 0
var failed := 0


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  실패: ", label)


func _initialize() -> void:
	# 1) 파일 전체(설명 줄까지)에 옛 족보 말이나 "숫자+끗/땡" 이 없어야 해요
	var whole := FileAccess.get_file_as_string(CSV_PATH)
	check(whole != "", "멘트 표를 읽었어요")
	var old_words := RegEx.create_from_string("일땡|(일|이|삼|셋|사|오|육|칠|팔)끗|[0-9]+ ?(끗|땡|광땡)")
	for found in old_words.search_all(whole):
		check(false, "옛 말이 남아 있어요: " + found.get_string())

	# 2) 멘트 칸: 숫자는 한글로, 광땡은 "삼팔 광땡" 처럼 띄어서
	var digit := RegEx.create_from_string("[0-9]")
	var joined := RegEx.create_from_string("(삼팔|일팔|일삼)광땡")
	var texts := {}  # 멘트 → 개수
	var count := 0
	var file := FileAccess.open(CSV_PATH, FileAccess.READ)
	while file != null and not file.eof_reached():
		var cells := file.get_csv_line()
		if cells.size() < 3 or cells[0].begins_with("#") or cells[0].trim_prefix("﻿").begins_with("#") or cells[0] == "언제":
			continue
		var text := cells[2]
		count += 1
		texts[text] = int(texts.get(text, 0)) + 1
		check(digit.search(text) == null, "%s %s: 숫자는 한글로 (%s)" % [cells[0], cells[1], text])
		check(joined.search(text) == null, "%s %s: 광땡은 띄어 써요 (%s)" % [cells[0], cells[1], text])
	check(count > 300, "멘트 줄 수 %d" % count)

	# 3) 만들어 둔 음성이 표와 같은 말이어야 해요 (표만 고치고 다시 안 만들면 여기서 걸려요)
	var manifest = JSON.parse_string(FileAccess.get_file_as_string(VoiceBank.MANIFEST_PATH))
	var made := {}
	for entry in manifest.get("lines", []):
		for item in entry.get("files", []):
			var text := str(item["text"])
			made[text] = int(made.get(text, 0)) + 1
			check(FileAccess.file_exists(VoiceBank.DIR + str(item["file"])), "음성 파일이 있어요: " + str(item["file"]))
	for text in texts:
		check(made.get(text, 0) == texts[text], "음성을 다시 만들어야 해요: " + text)

	_check_miss_and_win(manifest)

	print("통과 %d개, 실패 %d개" % [passed, failed])
	if failed == 0:
		print("모두 통과!")
	quit(1 if failed > 0 else 0)


## 낙장 멘트와 우승 멘트: 예전 말("빗나갔", "내가 이겼")이 표나 음성 목록에 남으면 실패해요.
func _check_miss_and_win(manifest: Dictionary) -> void:
	var banned := RegEx.create_from_string("빗나|(내가|제가) ?(이겼|이긴|해냈|최종)")
	for found in banned.search_all(FileAccess.get_file_as_string(CSV_PATH)):
		check(false, "표에 예전 말이 남아 있어요: " + found.get_string())
	for found in banned.search_all(JSON.stringify(manifest)):
		check(false, "음성에 예전 말이 남아 있어요: " + found.get_string())

	var rows := {}  # "언제|캐릭터" → 멘트
	var file := FileAccess.open(CSV_PATH, FileAccess.READ)
	while not file.eof_reached():
		var cells := file.get_csv_line()
		if cells.size() >= 3:
			rows["%s|%s" % [cells[0], cells[1]]] = cells[2]
	var names := ["곰돌이", "곰순이", "호돌이", "호순이", "토돌이", "토순이", "멍돌이", "멍순이"]
	for n in range(1, maxi(GameManager.MAX_TRIES, 5) + 1):
		for who in names + ["전체"]:
			var text: String = rows.get("놓침_%d|%s" % [n, who], "")
			check(text.begins_with("낙장 %s" % Korean.nth(n)), "놓침_%d %s: %s" % [n, who, text])
	for who in names:
		for when in ["홀우승", "최종우승"]:
			var text: String = rows.get("%s|%s" % [when, who], "")
			check(text.contains(Korean.i_ga(who)), "%s %s 멘트에 이름: %s" % [when, who, text])
			check(not (text.contains("내가") or text.contains("제가") or text.contains("내 거")), "%s %s 는 '내가' 대신 이름: %s" % [when, who, text])
