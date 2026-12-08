class_name CardData
extends RefCounted
## 섯다 패 20장의 목록이에요. (1월 ~ 10월, 달마다 2장)
## 게임 규칙에 중요한 "좋은 패"는 6장뿐이에요.
##   광: 1월, 3월, 8월
##   열끗: 4월, 7월, 9월


## 화투 그림 파일이 들어 있는 폴더예요. (없으면 글자 카드로 보여줘요)
const IMAGE_DIR := "res://assets/cards/"


## 카드 한 장의 정보를 담는 작은 상자예요.
## month = 몇 월, is_special = 광/열끗인지, card_name = 앞면에 쓸 이름
## image_path = 앞면 그림 파일 (예: 01_1.png = 1월 첫째 장, 01_2.png = 1월 둘째 장)
static func make(month: int, is_special: bool, number: int = 1) -> Dictionary:
	var card_name := "%d월" % month
	if is_special:
		if month in [1, 3, 8]:
			card_name = "%d월 광" % month
		else:
			card_name = "%d월 열끗" % month
	var image_path := IMAGE_DIR + "%02d_%d.png" % [month, number]
	return {"month": month, "is_special": is_special, "card_name": card_name, "image_path": image_path}


## 20장을 모두 만들어서 돌려줘요. (아직 섞지 않은 순서)
static func all_cards() -> Array[Dictionary]:
	var special_months := [1, 3, 4, 7, 8, 9]
	var cards: Array[Dictionary] = []
	for month in range(1, 11):
		# 좋은 패가 있는 달은 "좋은 패 1장 + 보통 패 1장", 나머지 달은 "보통 패 2장"
		# 첫째 장(_1) = 광/열끗 자리, 둘째 장(_2) = 보통 패
		cards.append(make(month, month in special_months, 1))
		cards.append(make(month, false, 2))
	return cards
