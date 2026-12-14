extends SceneTree
## 족보 계산기 자동 테스트예요.
## 실행 방법 (명령 창에서, 프로젝트 폴더 안에서):
##   godot --headless -s res://tests/test_hand_evaluator.gd
## 모두 맞으면 "모두 통과" 가 나와요.

var passed := 0
var failed := 0


## 카드 한 장 만들기. s = true 면 광/열끗
func c(month: int, s: bool = false) -> Dictionary:
	return {"month": month, "is_special": s}


func check_name(a, b, expected: String, rules: HouseRules = null) -> void:
	var got: String = HandEvaluator.evaluate(a, b, rules)["name"]
	_report(got == expected, "%d월+%d월 → %s (기대: %s)" % [a.month, b.month, got, expected])


func check_tier(a, b, expected: int, label: String) -> void:
	var tier: int = HandEvaluator.tier_of(HandEvaluator.evaluate(a, b))
	_report(tier == expected, "%s → 등급 %s (기대: %s)" % [label, HandEvaluator.TIER_NAMES[tier], HandEvaluator.TIER_NAMES[expected]])


func check_winner(hands: Array, expected_winners: Array, label: String, rules: HouseRules = null) -> void:
	var result := HandEvaluator.decide(hands, rules)
	var got: Array = result["winners"]
	_report(not result["redeal"] and got == expected_winners,
		"%s → 승자 %s (기대: %s)" % [label, str(got), str(expected_winners)])


func check_redeal(hands: Array, label: String) -> void:
	var result := HandEvaluator.decide(hands)
	_report(result["redeal"], "%s → 다시 하기 %s" % [label, result["reason"]])


func _report(ok: bool, text: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  실패: ", text)


func _initialize() -> void:
	# ---- 족보 이름 ----
	check_name(c(3, true), c(8, true), "삼팔광땡")
	check_name(c(8, true), c(3, true), "삼팔광땡")  # 순서가 바뀌어도 같아요
	check_name(c(1, true), c(8, true), "일팔광땡")
	check_name(c(1, true), c(3, true), "일삼광땡")
	check_name(c(3, false), c(8, true), "한 끗")     # 광이 아니면 그냥 끗
	check_name(c(10), c(10), "장땡")
	check_name(c(9, true), c(9), "구땡")
	check_name(c(1, true), c(1), "삥땡")
	check_name(c(1), c(2), "알리")
	check_name(c(4), c(1, true), "독사")
	check_name(c(1), c(9), "구삥")
	check_name(c(10), c(1), "장삥")
	check_name(c(10), c(4), "장사")
	check_name(c(6), c(4), "세륙")
	check_name(c(4, true), c(7, true), "암행어사")
	check_name(c(4), c(7, true), "한 끗")            # 열끗이 아니면 그냥 한 끗
	check_name(c(3, true), c(7, true), "땡잡이")
	check_name(c(4), c(9), "구사")
	check_name(c(4, true), c(9), "구사")
	check_name(c(4, true), c(9, true), "멍텅구리구사")
	check_name(c(2), c(7), "갑오")
	check_name(c(3), c(6), "갑오")
	check_name(c(2), c(8), "망통")
	check_name(c(5), c(7), "두 끗")

	# ---- 점수 순서 ----
	var order := [
		[c(3, true), c(8, true)], [c(1, true), c(8, true)], [c(10), c(10)], [c(9), c(9)],
		[c(1), c(1)], [c(1), c(2)], [c(1), c(4)], [c(1), c(9)], [c(1), c(10)],
		[c(4), c(10)], [c(4), c(6)], [c(2), c(7)], [c(5), c(7)], [c(2), c(8)],
	]
	var ok := true
	for i in range(order.size() - 1):
		var s1: int = HandEvaluator.evaluate(order[i][0], order[i][1])["score"]
		var s2: int = HandEvaluator.evaluate(order[i + 1][0], order[i + 1][1])["score"]
		if s1 <= s2:
			ok = false
	_report(ok, "삼팔광땡 > 일팔광땡 > 장땡 > 구땡 > 삥땡 > 알리 > 독사 > 구삥 > 장삥 > 장사 > 세륙 > 갑오 > 두 끗 > 망통")

	# 일팔광땡과 일삼광땡: 기본은 같은 순위, 규칙을 켜면 18이 세요
	var gwang_hands := [[c(1, true), c(8, true)], [c(1, true), c(3, true)]]
	check_winner(gwang_hands, [0, 1], "일팔광땡 vs 일삼광땡 (기본)")
	var rules := HouseRules.new()
	rules.eighteen_beats_thirteen = true
	check_winner(gwang_hands, [0], "일팔광땡 vs 일삼광땡 (18이 센 규칙)", rules)

	# ---- 승자 ----
	check_winner([[c(2), c(7)], [c(5), c(7)]], [0], "갑오 vs 두 끗")
	check_winner([[c(5), c(7)], [c(10), c(10)], [c(1), c(2)]], [1], "두 끗, 장땡, 알리")
	check_winner([[c(2), c(7)], [c(3), c(6)]], [0, 1], "갑오 vs 갑오 = 무승부")
	check_winner([[c(5), c(6)]], [0], "혼자 하기")

	# ---- 잡는 패 ----
	check_winner([[c(4, true), c(7, true)], [c(1, true), c(3, true)]], [0], "암행어사가 일삼광땡을 잡음")
	check_winner([[c(4, true), c(7, true)], [c(3, true), c(8, true)]], [1], "암행어사는 삼팔광땡을 못 잡음")
	check_winner([[c(4, true), c(7, true)], [c(2), c(7)]], [1], "잡을 게 없으면 암행어사는 한 끗")
	check_winner([[c(3, true), c(7, true)], [c(9), c(9)]], [0], "땡잡이가 구땡을 잡음")
	check_winner([[c(3, true), c(7, true)], [c(10), c(10)]], [1], "땡잡이는 장땡을 못 잡음")
	check_winner([[c(3, true), c(7, true)], [c(2), c(9)]], [1], "잡을 게 없으면 땡잡이는 망통")

	# ---- 구사, 멍텅구리구사 ----
	check_redeal([[c(4), c(9)], [c(1), c(2)]], "구사 vs 알리")
	check_winner([[c(4), c(9)], [c(5), c(5)]], [1], "구사 vs 오땡 → 다시 하지 않고 오땡 승")
	check_redeal([[c(4, true), c(9, true)], [c(9), c(9)]], "멍텅구리구사 vs 구땡")
	check_winner([[c(4, true), c(9, true)], [c(10), c(10)]], [1], "멍텅구리구사 vs 장땡 → 장땡 승")
	check_winner([[c(4), c(9)]], [0], "혼자 구사는 다시 하지 않음")

	# ---- 연출 등급 (끗 / 좋은 끗 / 땡 / 광땡) ----
	var T := HandEvaluator.Tier
	check_tier(c(2), c(3), T.KKEUT, "다섯 끗")
	check_tier(c(10), c(10, false), T.DDAENG, "장땡")
	check_tier(c(10), c(10), T.DDAENG, "장땡도 땡")
	check_tier(c(1), c(1), T.DDAENG, "삥땡")
	check_tier(c(9), c(9), T.DDAENG, "구땡")
	check_tier(c(2), c(7), T.GOOD, "갑오")
	check_tier(c(1), c(2), T.GOOD, "알리")
	check_tier(c(1), c(4), T.GOOD, "독사")
	check_tier(c(1), c(9), T.GOOD, "구삥")
	check_tier(c(1), c(10), T.GOOD, "장삥")
	check_tier(c(4), c(10), T.GOOD, "장사")
	check_tier(c(4), c(6), T.GOOD, "세륙")
	check_tier(c(4, true), c(7, true), T.GOOD, "암행어사")
	check_tier(c(3, true), c(7, true), T.GOOD, "땡잡이")
	check_tier(c(2), c(9), T.KKEUT, "망통(한 끗) 아님: 2+9 = 한 끗")
	check_tier(c(5), c(5, false), T.DDAENG, "오땡")
	check_tier(c(4), c(9), T.KKEUT, "구사")
	check_tier(c(1, true), c(3, true), T.GWANG, "일삼광땡")
	check_tier(c(1, true), c(8, true), T.GWANG, "일팔광땡")
	check_tier(c(3, true), c(8, true), T.GWANG, "삼팔광땡")

	print("통과 %d개, 실패 %d개" % [passed, failed])
	if failed == 0:
		print("모두 통과!")
	quit(1 if failed > 0 else 0)
