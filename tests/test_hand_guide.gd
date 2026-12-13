extends SceneTree
## "족보 보기" 화면의 내용, "왜 이겼나" 한 줄, 공 입력 막기를 확인하는 자동 테스트예요.
## 실행: godot --headless -s res://tests/test_hand_guide.gd

var passed := 0
var failed := 0


func _report(ok: bool, text: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  실패: ", text)


func _init() -> void:
	_test_alli_vs_ddaeng()
	_test_ranking_matches_evaluator()
	_test_special_rules()
	_test_explain()
	await _test_screen()
	_test_input_block()
	print("통과 %d개, 실패 %d개" % [passed, failed])
	if failed == 0:
		print("모두 통과!")
	quit(1 if failed > 0 else 0)


func _card(month: int, special := false) -> Dictionary:
	return {"month": month, "is_special": special}


## 그림 파일 이름(예: 04_1.png)을 패 정보로 바꿔요. 첫째 장(_1)은 광/열끗 자리예요.
func _card_from_image(path: String) -> Dictionary:
	var file := path.get_file()
	var month := int(file.substr(0, 2))
	var first := file.substr(3, 1) == "1"
	return _card(month, first and month in [1, 3, 4, 7, 8, 9])


## 1번: 알리와 3땡이 붙으면 3땡이 이겨요 (버그가 아니라 보통 규칙)
func _test_alli_vs_ddaeng() -> void:
	var alli := [_card(1), _card(2)]
	var three := [_card(3), _card(3)]
	var rules := HouseRules.new()
	var decided := HandEvaluator.decide([alli, three], rules)
	_report(decided["winners"] == [1], "3땡이 알리를 이겨요 (%s)" % str(decided["winners"]))
	_report(decided["results"][0]["name"] == "알리" and decided["results"][1]["name"] == "3땡", "이름: 알리, 3땡")
	# 규칙을 다 꺼도 같아요
	var plain := HouseRules.new()
	plain.use_ddaeng_jabi = false
	plain.use_amhaeng_eosa = false
	plain.use_gusa = false
	plain.use_meongteongguri_gusa = false
	_report(HandEvaluator.decide([alli, three], plain)["winners"] == [1], "규칙을 꺼도 3땡이 이겨요")
	# 1땡 도 알리보다 세요
	_report(HandEvaluator.decide([alli, [_card(1), _card(1)]], rules)["winners"] == [1], "1땡도 알리보다 세요")


## 족보표: 센 순서대로, 그림 파일이 있고, 진짜 계산기와 이름·순서가 맞아야 해요
func _test_ranking_matches_evaluator() -> void:
	var rows := HandGuide.ranking(HouseRules.new())
	var expect := ["38광땡", "18광땡", "13광땡", "장땡", "9땡 ~ 1땡", "알리", "독사", "구삥", "장삥", "장사", "세륙",
			"갑오 (9끗)", "8끗 ~ 1끗", "망통 (0끗)"]
	var names: Array = []
	for row in rows:
		names.append(row["name"])
	_report(names == expect, "족보 순서: " + str(names))
	var last_score := 100000
	for row in rows:
		_report(row["cards"].size() == 2, "%s: 패 2장" % row["name"])
		_report(row["desc"] != "", "%s: 설명이 있음" % row["name"])
		for path in row["cards"]:
			_report(ResourceLoader.exists(path), "%s: 그림이 있음 %s" % [row["name"], path])
		var hand := HandEvaluator.evaluate(_card_from_image(row["cards"][0]), _card_from_image(row["cards"][1]), HouseRules.new())
		var rname: String = row["name"]
		if rname == "8끗 ~ 1끗":
			_report(hand["score"] > HandEvaluator.SCORE_KKEUT_BASE and hand["score"] < HandEvaluator.SCORE_KKEUT_BASE + 9, "8끗~1끗 예시는 1~8끗 (%s)" % hand["name"])
		else:
			_report(rname.begins_with(hand["name"]), "%s: 그림 속 패가 진짜로 그 족보 (%s)" % [rname, hand["name"]])
		_report(hand["score"] <= last_score, "%s: 앞 줄보다 약하거나 같음 (%d)" % [rname, hand["score"]])
		last_score = hand["score"]
	# 18광땡 설명은 규칙에 따라 달라요
	var same := HouseRules.new()
	same.eighteen_beats_thirteen = false
	var strong := HouseRules.new()
	strong.eighteen_beats_thirteen = true
	_report("같은 순위" in HandGuide.ranking(same)[1]["desc"], "18광땡 = 13광땡 같은 순위")
	_report("13광땡보다 세요" in HandGuide.ranking(strong)[1]["desc"], "18광땡 > 13광땡")


func _test_special_rules() -> void:
	var rules := HouseRules.new()
	var rows := HandGuide.special_rules(rules)
	var names: Array = []
	for row in rows:
		names.append(row["name"])
	_report(names == ["땡잡이", "암행어사", "구사", "멍텅구리구사"], "특별 규칙 이름: " + str(names))
	var specials := ["ddaengjabi", "amhaeng", "gusa", "meongteongguri_gusa"]
	for i in range(rows.size()):
		_report(rows[i]["on"], "%s: 기본으로 켜져 있음" % rows[i]["name"])
		var hand := HandEvaluator.evaluate(_card_from_image(rows[i]["cards"][0]), _card_from_image(rows[i]["cards"][1]), rules)
		_report(hand["name"] == rows[i]["name"] and hand["special"] == specials[i], "%s: 그림 속 패가 진짜 그 족보 (%s)" % [rows[i]["name"], hand["name"]])
		for path in rows[i]["cards"]:
			_report(ResourceLoader.exists(path), "%s: 그림이 있음" % rows[i]["name"])
	# 꺼진 규칙은 "이 게임에선 안 씀"
	var off := HouseRules.new()
	off.use_ddaeng_jabi = false
	off.use_amhaeng_eosa = false
	off.use_gusa = false
	off.use_meongteongguri_gusa = false
	for row in HandGuide.special_rules(off):
		_report(not row["on"] and row["desc"] == HandGuide.OFF_TEXT, "%s: 꺼짐 표시" % row["name"])
	var only_gusa := HouseRules.new()
	only_gusa.use_ddaeng_jabi = false
	var mixed := HandGuide.special_rules(only_gusa)
	_report(not mixed[0]["on"] and mixed[1]["on"] and mixed[2]["on"], "땡잡이만 끄면 나머지는 켜짐")


## "왜 이겼나" 한 줄
func _test_explain() -> void:
	var names := ["곰돌이", "호순이", "토돌이"]
	var rules := HouseRules.new()
	var d := HandEvaluator.decide([[_card(3), _card(3)], [_card(1), _card(2)]], rules, names)
	_report(HandEvaluator.explain(d, names) == "곰돌이 3땡 > 호순이 알리 (땡이 알리보다 세요)", "3땡 > 알리: " + HandEvaluator.explain(d, names))
	# 땡잡이로 땡을 잡음
	d = HandEvaluator.decide([[_card(6), _card(6)], [_card(3, true), _card(7, true)]], rules, names)
	_report(HandEvaluator.explain(d, names) == "호순이 땡잡이! 땡을 잡았어요", "땡잡이: " + HandEvaluator.explain(d, names))
	# 땡잡이인데 잡을 땡이 없으면 그냥 끗 (망통)
	d = HandEvaluator.decide([[_card(2), _card(3)], [_card(3, true), _card(7, true)]], rules, names)
	_report(HandEvaluator.explain(d, names) == "곰돌이 5끗 > 호순이 땡잡이 (끗이 땡잡이보다 세요)" or "땡잡이!" not in HandEvaluator.explain(d, names),
			"잡을 땡이 없으면 잡았다고 안 해요: " + HandEvaluator.explain(d, names))
	# 암행어사로 광땡을 잡음
	d = HandEvaluator.decide([[_card(1, true), _card(3, true)], [_card(4, true), _card(7, true)]], rules, names)
	_report(HandEvaluator.explain(d, names) == "호순이 암행어사! 광땡을 잡았어요", "암행어사: " + HandEvaluator.explain(d, names))
	# 같은 묶음끼리
	d = HandEvaluator.decide([[_card(3, true), _card(8, true)], [_card(1, true), _card(8, true)]], rules, names)
	_report(HandEvaluator.explain(d, names) == "곰돌이 38광땡 > 호순이 18광땡 (38광땡이 18광땡보다 세요)", "광땡끼리: " + HandEvaluator.explain(d, names))
	d = HandEvaluator.decide([[_card(5), _card(5)], [_card(2), _card(2)]], rules, names)
	_report(HandEvaluator.explain(d, names) == "곰돌이 5땡 > 호순이 2땡 (땡끼리는 숫자가 큰 쪽이 세요)", "땡끼리: " + HandEvaluator.explain(d, names))
	d = HandEvaluator.decide([[_card(2), _card(3)], [_card(4), _card(5)]], rules, names)
	_report(HandEvaluator.explain(d, names) == "호순이 갑오 > 곰돌이 5끗 (끗이 큰 쪽이 세요)", "끗끼리: " + HandEvaluator.explain(d, names))
	d = HandEvaluator.decide([[_card(2), _card(3)], [_card(1), _card(4)]], rules, names)
	_report(HandEvaluator.explain(d, names) == "호순이 독사 > 곰돌이 5끗 (독사가 끗보다 세요)", "독사 > 끗: " + HandEvaluator.explain(d, names))
	# 3명: 제일 센 상대와 비교
	d = HandEvaluator.decide([[_card(2), _card(3)], [_card(9), _card(9)], [_card(1), _card(2)]], rules, names)
	_report(HandEvaluator.explain(d, names) == "호순이 9땡 > 토돌이 알리 (땡이 알리보다 세요)", "3명: " + HandEvaluator.explain(d, names))
	# 비김
	d = HandEvaluator.decide([[_card(2), _card(3)], [_card(1), _card(4)], [_card(5), _card(10)]], rules, names)
	var tie := HandEvaluator.decide([[_card(2), _card(3)], [_card(1), _card(4)]], rules, names)
	_report("독사" in HandEvaluator.explain(tie, names), "독사가 이김")
	var draw := HandEvaluator.decide([[_card(2), _card(3)], [_card(1), _card(4)], [_card(3), _card(2)]], rules, names)
	var draw_ok := HandEvaluator.explain(HandEvaluator.decide([[_card(2), _card(3)], [_card(3), _card(2)]], rules, names), names)
	_report(draw_ok == "곰돌이, 호순이 족보가 같아서 비겼어요 (5끗)", "비김: " + draw_ok)
	_report(d["winners"].size() >= 1 and draw["winners"].size() >= 1, "(보조 확인)")
	# 다시 하기, 혼자는 빈 글씨
	d = HandEvaluator.decide([[_card(4), _card(9)], [_card(1), _card(2)]], rules, names)
	_report(d["redeal"] and HandEvaluator.explain(d, names) == "", "다시 하기면 빈 글씨")
	d = HandEvaluator.decide([[_card(2), _card(3)]], rules, names)
	_report(HandEvaluator.explain(d, names) == "", "혼자면 빈 글씨")
	# 이름이 모자라도 번호로
	d = HandEvaluator.decide([[_card(5), _card(5)], [_card(1), _card(2)]], rules, [])
	_report(HandEvaluator.explain(d, []) == "1번 5땡 > 2번 알리 (땡이 알리보다 세요)", "이름이 없으면 번호: " + HandEvaluator.explain(d, []))


## 화면: 열면 내용이 생기고, 세로/가로 모두 화면 안에 들어와요
func _test_screen() -> void:
	for screen in [Vector2(1080, 1920), Vector2(1920, 1080)]:
		var guide := HandGuide.new()
		root.add_child(guide)
		await process_frame
		guide.fit_screen(screen)
		guide.open(HouseRules.new())
		await process_frame
		_report(guide.is_open and guide.visible, "%s: 열렸어요" % str(screen))
		var bottom := 0.0
		var count := 0
		for node in guide._root.get_children():
			if node is Control and not node.is_queued_for_deletion():
				count += 1
				var c := node as Control
				bottom = maxf(bottom, c.position.y + c.size.y)
				_report(c.position.x >= -1 and c.position.x + c.size.x <= screen.x + 1, "%s: 가로로 화면 안 (%s)" % [str(screen), c.get_class()])
		_report(count > 50, "%s: 줄이 그려졌어요 (%d)" % [str(screen), count])
		_report(bottom <= guide._close_button.position.y, "%s: 맨 아래 줄(%.0f)이 닫기 버튼(%.0f) 위에서 끝나요" % [str(screen), bottom, guide._close_button.position.y])
		_report(guide._close_button.position.y + guide._close_button.size.y <= screen.y, "%s: 닫기 버튼이 화면 안" % str(screen))
		var pressed := [0]
		guide.close_pressed.connect(func(): pressed[0] += 1)
		guide._close_button.pressed.emit()
		_report(pressed[0] == 1, "닫기 버튼이 close_pressed 방송")
		guide.close()
		_report(not guide.is_open and not guide.visible, "닫혔어요")
		guide.queue_free()


## 족보 보기가 열려 있는 동안 (blocked) 공 신호를 받지 않아요. accepting 을 켜도 마찬가지예요.
func _test_input_block() -> void:
	var source := InputSource.new()
	var got: Array = []
	source.ball_stopped.connect(func(p, s): got.append(p))
	source.report_ball_stop(Vector2(10, 10), "시험")
	_report(got.size() == 1, "평소에는 공 신호를 받아요")
	source.blocked = true
	source.accepting = true
	source.report_ball_stop(Vector2(20, 20), "시험")
	_report(got.size() == 1, "막혀 있으면 accepting 이 켜져도 안 받아요")
	var lost: Array = []
	source.ball_lost.connect(func(s): lost.append(s))
	source.report_ball_lost("시험")
	_report(lost.is_empty(), "매트 밖 신호도 막혀요")
	var seen: Array = []
	source.stop_seen.connect(func(_p, _m, accepted): seen.append(accepted))
	source.report_ball_stop(Vector2(30, 30), "시험")
	_report(seen == [false], "막혀 있으면 stop_seen 에 '못 받았다'고 알려요")
	source.blocked = false
	source.report_ball_stop(Vector2(40, 40), "시험")
	_report(got.size() == 2, "닫으면 다시 받아요 (이어서)")
	source.free()
