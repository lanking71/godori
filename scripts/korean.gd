class_name Korean
extends RefCounted
## 한국어 조사(이/가, 을/를 …)를 받침에 맞게 붙여 주는 도우미예요.
##
## 쓰는 법:
##   Korean.i_ga("호돌이")      → "호돌이가"
##   Korean.eul_reul("10월")    → "10월을"
##   Korean.eun_neun("곰순이")  → "곰순이는"
##   Korean.wa_gwa("멍돌이")    → "멍돌이와"
##   Korean.euro("서울")        → "서울로"   (ㄹ 받침은 "로")
##   Korean.has_batchim("월")   → true
## 안내 글씨에 이름이나 패 이름을 넣을 때는 "이(가)" 대신 이 함수를 써요.

## 숫자를 소리 나는 대로 읽을 때 받침이 있는지: 영 일 이 삼 사 오 육 칠 팔 구
const DIGIT_HAS_BATCHIM := [true, true, false, true, false, false, true, true, true, false]
## 숫자 중 받침이 ㄹ 인 것 (일 · 칠 · 팔)
const DIGIT_RIEUL := [1, 7, 8]


## 글씨의 마지막 글자에 받침이 있는지. 끝의 기호·공백(! ) . 등)은 건너뛰어요.
## 숫자는 읽는 소리로 따져요 (3 = 삼 → 받침 있음, 2 = 이 → 받침 없음).
static func has_batchim(text: String) -> bool:
	return _last_info(text)["batchim"]


static func i_ga(word: String) -> String:
	return word + ("이" if has_batchim(word) else "가")


static func eul_reul(word: String) -> String:
	return word + ("을" if has_batchim(word) else "를")


static func eun_neun(word: String) -> String:
	return word + ("은" if has_batchim(word) else "는")


static func wa_gwa(word: String) -> String:
	return word + ("과" if has_batchim(word) else "와")


## "으로 / 로": 받침이 없거나 ㄹ 받침이면 "로", 그 밖의 받침이면 "으로"
static func euro(word: String) -> String:
	var info := _last_info(word)
	return word + ("으로" if info["batchim"] and not info["rieul"] else "로")


## 몇 번째인지 말로: 1 → "첫 번째", 2 → "두 번째"
static func nth(n: int) -> String:
	const WORDS := ["첫", "두", "세", "네", "다섯", "여섯", "일곱", "여덟", "아홉"]
	return "%s 번째" % WORDS[n - 1] if n >= 1 and n <= WORDS.size() else "%d번째" % n


## 마지막 글자의 {"batchim": 받침 있는지, "rieul": ㄹ 받침인지}
static func _last_info(text: String) -> Dictionary:
	for i in range(text.length() - 1, -1, -1):
		var code := text.unicode_at(i)
		if code >= 0xAC00 and code <= 0xD7A3:  # 한글 글자
			var tail := (code - 0xAC00) % 28  # 0 = 받침 없음, 8 = ㄹ
			return {"batchim": tail != 0, "rieul": tail == 8}
		if code >= 0x30 and code <= 0x39:  # 숫자
			var digit := code - 0x30
			return {"batchim": DIGIT_HAS_BATCHIM[digit], "rieul": digit in DIGIT_RIEUL}
		if (code >= 65 and code <= 90) or (code >= 97 and code <= 122):  # 영어는 받침 없는 걸로
			return {"batchim": false, "rieul": false}
		# 공백, 괄호, 느낌표 같은 기호는 건너뛰고 앞 글자를 봐요
	return {"batchim": false, "rieul": false}
