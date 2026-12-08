class_name Deck
extends Node2D
## 카드 20장을 섞어서 매트 오른쪽에 4줄 × 5칸으로 깔아 주는 담당이에요.
## 공은 매트 왼쪽 시작 구역에서 출발해서 오른쪽으로 굴러가니까, 패는 오른쪽에 놓아요.
## 카드 자리와 크기는 매트 위 실제 mm 로 정하고, MatMapping 으로 화면 픽셀로 바꿔요.
## 섞인 순서는 Godot 만 알고, 화면에는 모두 뒷면으로 보여요.

const CARD_SCENE := preload("res://scenes/card.tscn")

## 몇 줄로 깔지
@export var rows: int = 4
## 한 줄에 몇 장씩 깔지
@export var columns: int = 5
## 매트 위 카드 한 장 크기 (mm, 가로 × 세로). 매트가 가로로 길어서 카드도 눕혀요.
@export var card_mm: Vector2 = Vector2(420, 300)
## 카드 사이 간격 (mm)
@export var gap_mm: Vector2 = Vector2(120, 100)
## 카드를 몇 도 돌려서 놓을지. 90 = 카드 윗부분이 오른쪽(공이 가는 쪽)을 봐요.
@export var card_rotation_deg: float = 90.0
## 매트 오른쪽 끝에서 카드 묶음까지 띄울 거리 (mm)
@export var right_margin_mm: float = 120.0

## mm → 매트 화면 픽셀 번역기 (main 이 넣어줘요)
var mapping: MatMapping = MatMapping.new()
## 지금 깔려 있는 카드들
var cards: Array[Card] = []


## 카드를 모두 치우고, 새로 섞어서 다시 깔아요.
func deal() -> void:
	for old_card in cards:
		old_card.queue_free()
	cards.clear()

	var card_list := CardData.all_cards()
	card_list.shuffle()  # 여기서 섞어요!

	for i in range(min(card_list.size(), rows * columns)):
		var info: Dictionary = card_list[i]
		var card: Card = CARD_SCENE.instantiate()
		card.month = info["month"]
		card.is_special = info["is_special"]
		card.card_name = info["card_name"]
		card.image_path = info["image_path"]
		add_child(card)
		cards.append(card)
	relayout()


## i 번째 카드 가운데의 매트 위치 (mm). 0 = 1줄 1칸, 줄은 위→아래, 칸은 왼쪽→오른쪽
func card_center_mm(i: int) -> Vector2:
	var step := card_mm + gap_mm
	var block := Vector2(columns, rows) * card_mm + Vector2(columns - 1, rows - 1) * gap_mm
	var right := mapping.mat_mm.x - right_margin_mm
	var top := (mapping.mat_mm.y - block.y) / 2.0
	var first := Vector2(right - block.x, top) + card_mm / 2.0
	return first + Vector2(i % columns, i / columns) * step


## 섞지 않고 자리와 크기만 다시 맞춰요. (매트 크기나 좌표 맞추기가 바뀌었을 때)
func relayout() -> void:
	for i in range(cards.size()):
		var card := cards[i]
		var center := card_center_mm(i)
		card.position = mapping.mm_to_pixel(center)
		card.rotation_degrees = card_rotation_deg
		var pixel_size := mapping.mm_size_to_pixel(center, card_mm)
		# 카드를 90도 돌리면 카드의 세로가 화면의 가로가 돼요. 그래서 가로·세로를 바꿔서 맞춰요.
		if _is_sideways():
			pixel_size = Vector2(pixel_size.y, pixel_size.x)
		card.base_scale = pixel_size / Card.CARD_SIZE
		if not card.is_flipping:
			card.scale = card.base_scale


func _is_sideways() -> bool:
	return absi(roundi(card_rotation_deg / 90.0)) % 2 == 1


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
