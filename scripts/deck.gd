class_name Deck
extends Node2D
## 카드 20장을 섞어서 4줄 × 5칸으로 깔아 주는 담당이에요.
## 섞인 순서는 Godot 만 알고, 화면에는 모두 뒷면으로 보여요.

const CARD_SCENE := preload("res://scenes/card.tscn")

## 몇 줄로 깔지
@export var rows: int = 4
## 한 줄에 몇 장씩 깔지
@export var columns: int = 5
## 카드 사이 간격 (픽셀)
@export var gap: Vector2 = Vector2(30, 20)

## 지금 깔려 있는 카드들
var cards: Array[Card] = []


## 카드를 모두 치우고, 새로 섞어서 다시 깔아요.
func deal() -> void:
	for old_card in cards:
		old_card.queue_free()
	cards.clear()

	var card_list := CardData.all_cards()
	card_list.shuffle()  # 여기서 섞어요!

	var step := Card.CARD_SIZE + gap
	# 전체 묶음의 가운데가 Deck 의 위치에 오도록 시작점을 계산해요.
	var start := -Vector2(columns - 1, rows - 1) * step / 2.0

	for i in range(min(card_list.size(), rows * columns)):
		var info: Dictionary = card_list[i]
		var card: Card = CARD_SCENE.instantiate()
		card.month = info["month"]
		card.is_special = info["is_special"]
		card.card_name = info["card_name"]
		var row := i / columns
		var column := i % columns
		card.position = start + Vector2(column, row) * step
		add_child(card)
		cards.append(card)


## 이 점(화면 좌표) 위에 있는 카드를 찾아줘요. 없으면 null 이에요.
## 마우스 클릭이든 골프공이든 이 함수 하나로 확인해요.
func card_at(global_point: Vector2) -> Card:
	for card in cards:
		if card.contains_point(global_point):
			return card
	return null


## 앞면이 보이는 카드가 몇 장인지 세어요.
func face_up_count() -> int:
	var count := 0
	for card in cards:
		if card.is_face_up:
			count += 1
	return count
