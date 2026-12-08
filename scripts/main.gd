extends Node2D
## 1단계 시험 화면이에요.
## 왼쪽 클릭: 카드 위를 누르면 뒤집혀요. (나중에는 "공이 멈춘 자리"가 클릭을 대신해요)
## 오른쪽 클릭: 카드를 다시 덮어요.

@onready var card: Card = $Card
@onready var info_label: Label = $InfoLabel


func _ready() -> void:
	card.flipped.connect(_on_card_flipped)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var click_point := get_global_mouse_position()
		if event.button_index == MOUSE_BUTTON_LEFT:
			if card.contains_point(click_point):
				card.flip()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			card.reset()
			info_label.text = "카드를 눌러 보세요"


func _on_card_flipped(flipped_card: Card) -> void:
	info_label.text = "%s 이(가) 나왔어요!" % flipped_card.card_name
