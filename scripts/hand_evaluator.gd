class_name HandEvaluator
extends RefCounted
## 섯다 족보를 계산하는 계산기예요.
## 패 2장을 보고 "족보 이름"과 "점수 숫자"를 매겨요. 점수가 큰 사람이 이겨요.
##
## 카드는 month(몇 월)와 is_special(광/열끗인지)만 있으면 돼요.
## Card 노드도 되고, {"month": 3, "is_special": true} 같은 사전도 돼요.

# ---- 화면과 음성에서 부르는 이름 ----
const DDAENG_NAMES := ["", "삥땡", "이땡", "삼땡", "사땡", "오땡", "육땡", "칠땡", "팔땡", "구땡"]
const KKEUT_NAMES := ["망통", "한 끗", "두 끗", "세 끗", "네 끗", "다섯 끗", "여섯 끗", "일곱 끗", "여덟 끗", "갑오"]

# ---- 점수표 (클수록 세요) ----
const SCORE_38_GWANG := 1000      ## 삼팔광땡
const SCORE_18_GWANG := 910       ## 일팔광땡 (규칙에 따라 900)
const SCORE_13_GWANG := 900       ## 일삼광땡
const SCORE_AMHAENG_CATCH := 950  ## 암행어사가 13·일팔광땡을 잡았을 때
const SCORE_JANG_DDAENG := 800    ## 장땡 (10땡)
const SCORE_DDAENGJABI_CATCH := 750  ## 땡잡이가 1땡 ~ 구땡을 잡았을 때
const SCORE_DDAENG_BASE := 700    ## N땡 = 700 + N
const SCORE_ALLI := 600           ## 알리 (1 + 2)
const SCORE_DOKSA := 590          ## 독사 (1 + 4)
const SCORE_GUPPING := 580        ## 구삥 (1 + 9)
const SCORE_JANGPPING := 570      ## 장삥 (1 + 10)
const SCORE_JANGSA := 560         ## 장사 (10 + 4)
const SCORE_SERYUK := 550         ## 세륙 (4 + 6)
const SCORE_KKEUT_BASE := 100     ## N끗 = 100 + N (갑오 109, 망통 100)

## 패 공개 연출 등급 (클수록 화려해요)
enum Tier {
	KKEUT,   ## 끗 (한 끗 ~ 여덟 끗, 망통, 구사)
	GOOD,    ## 좋은 끗 (갑오, 알리, 독사, 구삥, 장삥, 장사, 세륙, 암행어사, 땡잡이)
	DDAENG,  ## 땡 (1땡 ~ 구땡, 장땡)
	GWANG,   ## 광땡 (13 · 18 · 삼팔광땡)
}
## 등급 이름 (화면에 보여 줄 때)
const TIER_NAMES := ["끗", "좋은 끗", "땡", "광땡"]


## 패 2장의 기본 족보를 계산해요. (잡는 패 효과는 아직 넣지 않은 점수)
## 돌려주는 값: {"name": 족보 이름, "score": 점수, "special": 특별한 패 종류 ("" 이면 없음)}
static func evaluate(a, b, rules: HouseRules = null) -> Dictionary:
	if rules == null:
		rules = HouseRules.new()
	var low = a if a.month <= b.month else b
	var high = b if a.month <= b.month else a
	var m1: int = low.month
	var m2: int = high.month
	var both_special: bool = low.is_special and high.is_special

	# 1) 광땡: 광 2장
	if both_special and _is_gwang(low) and _is_gwang(high):
		if m1 == 3 and m2 == 8:
			return _hand("삼팔광땡", SCORE_38_GWANG)
		if m1 == 1 and m2 == 8:
			return _hand("일팔광땡", SCORE_18_GWANG if rules.eighteen_beats_thirteen else SCORE_13_GWANG)
		if m1 == 1 and m2 == 3:
			return _hand("일삼광땡", SCORE_13_GWANG)

	# 2) 땡: 같은 달 2장
	if m1 == m2:
		if m1 == 10:
			return _hand("장땡", SCORE_JANG_DDAENG)
		return _hand(DDAENG_NAMES[m1], SCORE_DDAENG_BASE + m1)

	# 3) 특별한 패 (기본 점수는 끗으로 계산하고 표시만 해 둬요)
	if m1 == 4 and m2 == 7 and both_special:
		return _hand("암행어사", _kkeut_score(m1, m2), "amhaeng")
	if m1 == 3 and m2 == 7 and both_special:
		return _hand("땡잡이", _kkeut_score(m1, m2), "ddaengjabi")
	if m1 == 4 and m2 == 9:
		if both_special:
			return _hand("멍텅구리구사", _kkeut_score(m1, m2), "meongteongguri_gusa")
		return _hand("구사", _kkeut_score(m1, m2), "gusa")

	# 4) 알리, 독사, 구삥, 장삥, 장사, 세륙
	if m1 == 1 and m2 == 2:
		return _hand("알리", SCORE_ALLI)
	if m1 == 1 and m2 == 4:
		return _hand("독사", SCORE_DOKSA)
	if m1 == 1 and m2 == 9:
		return _hand("구삥", SCORE_GUPPING)
	if m1 == 1 and m2 == 10:
		return _hand("장삥", SCORE_JANGPPING)
	if m1 == 4 and m2 == 10:
		return _hand("장사", SCORE_JANGSA)
	if m1 == 4 and m2 == 6:
		return _hand("세륙", SCORE_SERYUK)

	# 5) 끗: 두 달을 더한 값의 끝자리
	return _hand(_kkeut_name(m1, m2), _kkeut_score(m1, m2))


## 족보를 연출 등급으로 나눠요. hand = evaluate() 가 돌려준 값. 돌려주는 값은 Tier 중 하나예요.
static func tier_of(hand: Dictionary) -> int:
	var score := int(hand.get("score", 0))
	if score >= SCORE_13_GWANG:
		return Tier.GWANG
	if score > SCORE_DDAENG_BASE:  # 1땡 ~ 구땡 (701 ~ 709), 장땡 (800)
		return Tier.DDAENG
	var special: String = hand.get("special", "")
	if special == "amhaeng" or special == "ddaengjabi":
		return Tier.GOOD
	if score >= SCORE_SERYUK and score < SCORE_DDAENG_BASE:  # 세륙 ~ 알리
		return Tier.GOOD
	if score == SCORE_KKEUT_BASE + 9:  # 갑오
		return Tier.GOOD
	return Tier.KKEUT


## 여러 사람의 패를 비교해서 승자를 정해요.
## hands: 사람마다 [카드, 카드] 를 담은 목록
## 돌려주는 값:
##   "results": 사람마다 {"name", "score", "special"} (잡는 패 효과까지 넣은 최종 점수)
##   "winners": 이긴 사람 번호 목록 (같은 점수면 여러 명)
##   "redeal":  true 면 구사/멍텅구리구사 때문에 다시 해야 해요
##   "reason":  다시 하는 이유 (예: "2번 구사")
static func decide(hands: Array, rules: HouseRules = null, names: Array = []) -> Dictionary:
	if rules == null:
		rules = HouseRules.new()
	var results: Array[Dictionary] = []
	for hand in hands:
		results.append(evaluate(hand[0], hand[1], rules))

	# 1) 구사, 멍텅구리구사: 다른 사람의 제일 센 패를 보고 다시 할지 정해요. (혼자면 안 봐요)
	if results.size() > 1:
		for i in range(results.size()):
			var special: String = results[i]["special"]
			var best_other := _best_other_score(results, i)
			var who: String = names[i] if i < names.size() else "%d번" % (i + 1)
			if special == "meongteongguri_gusa" and rules.use_meongteongguri_gusa \
					and best_other <= SCORE_DDAENG_BASE + 9:
				return {"results": results, "winners": [], "redeal": true,
					"reason": "%s 멍텅구리구사" % who}
			if special == "gusa" and rules.use_gusa and best_other <= SCORE_ALLI:
				return {"results": results, "winners": [], "redeal": true,
					"reason": "%s 구사" % who}

	# 2) 잡는 패: 상대에게 잡을 패가 있으면 점수를 올려줘요.
	var base_scores: Array[int] = []
	for r in results:
		base_scores.append(r["score"])
	for i in range(results.size()):
		var special: String = results[i]["special"]
		if special == "amhaeng" and rules.use_amhaeng_eosa:
			if _other_has(base_scores, i, SCORE_13_GWANG, SCORE_18_GWANG):
				results[i]["score"] = SCORE_AMHAENG_CATCH
		elif special == "ddaengjabi" and rules.use_ddaeng_jabi:
			if _other_has(base_scores, i, SCORE_DDAENG_BASE + 1, SCORE_DDAENG_BASE + 9):
				results[i]["score"] = SCORE_DDAENGJABI_CATCH

	# 3) 점수가 제일 큰 사람이 이겨요.
	var best := -1
	for r in results:
		best = max(best, r["score"])
	var winners: Array[int] = []
	for i in range(results.size()):
		if results[i]["score"] == best:
			winners.append(i)
	return {"results": results, "winners": winners, "redeal": false, "reason": ""}


## 결과를 "왜 이겼나" 한 줄로 풀어 줘요. (decided = decide() 가 돌려준 값, names = 사람 이름 목록)
##   예: "곰돌이 삼땡 > 호순이 알리 (땡이 알리보다 세요)"
##       "토돌이 땡잡이! 땡을 잡았어요"
## 혼자 하거나, 다시 하기(redeal)면 빈 글씨예요.
static func explain(decided: Dictionary, names: Array = []) -> String:
	var results: Array = decided.get("results", [])
	var winners: Array = decided.get("winners", [])
	if decided.get("redeal", false) or results.size() < 2 or winners.is_empty():
		return ""
	var who := func(i: int) -> String: return names[i] if i < names.size() else "%d번" % (i + 1)
	var first: int = winners[0]
	var win_hand: Dictionary = results[first]
	if winners.size() > 1:
		var tied: Array[String] = []
		for i in winners:
			tied.append(who.call(i))
		return "%s 족보가 같아서 비겼어요 (%s)" % [", ".join(tied), win_hand["name"]]
	# 잡는 패로 이겼어요 (점수가 잡는 패 점수로 올라가 있어요)
	if win_hand["special"] == "ddaengjabi" and win_hand["score"] == SCORE_DDAENGJABI_CATCH:
		return "%s 땡잡이! 땡을 잡았어요" % who.call(first)
	if win_hand["special"] == "amhaeng" and win_hand["score"] == SCORE_AMHAENG_CATCH:
		return "%s 암행어사! 광땡을 잡았어요" % who.call(first)
	# 보통: 이긴 패 > 제일 센 상대 패
	var rival := -1
	for i in range(results.size()):
		if i != first and (rival < 0 or results[i]["score"] > results[rival]["score"]):
			rival = i
	var rival_hand: Dictionary = results[rival]
	var line := "%s %s > %s %s" % [who.call(first), win_hand["name"], who.call(rival), rival_hand["name"]]
	var win_group := _group_name(win_hand)
	var rival_group := _group_name(rival_hand)
	if win_group != rival_group:
		return "%s (%s %s보다 세요)" % [line, Korean.i_ga(win_group), rival_group]
	match win_group:
		"광땡":
			return "%s (%s %s보다 세요)" % [line, Korean.i_ga(win_hand["name"]), rival_hand["name"]]
		"땡":
			return line + " (땡끼리는 숫자가 큰 쪽이 세요)"
		_:
			return line + " (끗이 큰 쪽이 세요)"


## 족보를 큰 묶음 이름으로: 광땡 / 땡 / (알리 ~ 세륙은 자기 이름) / 끗
static func _group_name(hand: Dictionary) -> String:
	var score := int(hand["score"])
	if score >= SCORE_13_GWANG:
		return "광땡"
	if score > SCORE_DDAENG_BASE:
		return "땡"
	if score >= SCORE_SERYUK:
		return str(hand["name"])
	return "끗"


# ---- 작은 도우미 함수들 ----

static func _is_gwang(card) -> bool:
	return card.is_special and card.month in [1, 3, 8]


static func _hand(hand_name: String, score: int, special: String = "") -> Dictionary:
	return {"name": hand_name, "score": score, "special": special}


static func _kkeut_score(m1: int, m2: int) -> int:
	return SCORE_KKEUT_BASE + (m1 + m2) % 10


static func _kkeut_name(m1: int, m2: int) -> String:
	return KKEUT_NAMES[(m1 + m2) % 10]


static func _best_other_score(results: Array[Dictionary], me: int) -> int:
	var best := -1
	for i in range(results.size()):
		if i != me:
			best = max(best, results[i]["score"])
	return best


static func _other_has(scores: Array[int], me: int, low: int, high: int) -> bool:
	for i in range(scores.size()):
		if i != me and scores[i] >= low and scores[i] <= high:
			return true
	return false
