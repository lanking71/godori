extends Node2D
## 2단계 시험 화면이에요.
## 왼쪽 클릭: 누른 자리의 카드가 뒤집혀요. (나중에는 "공이 멈춘 자리"가 클릭을 대신해요)
## 오른쪽 클릭 또는 R 키: 새로 섞어서 다시 깔아요.

@onready var deck: Deck = $Deck
@onready var info_label: Label = $InfoLabel


func _ready() -> void:
	new_round()


## 새로 섞어서 깔고, 안내 글자를 처음으로 돌려요.
func new_round() -> void:
	deck.deal()
	for card in deck.cards:
		card.flipped.connect(_on_card_flipped)
	info_label.text = "카드를 눌러 보세요"


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_on_ball_stopped(get_global_mouse_position())
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			new_round()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_R:
		new_round()


## "공이 여기서 멈췄어요" 가 들어오면 하는 일이에요. 지금은 마우스 클릭이 대신해요.
func _on_ball_stopped(point: Vector2) -> void:
	var card := deck.card_at(point)
	if card == null:
		info_label.text = "빈 곳이에요!"
	elif card.is_face_up:
		info_label.text = "이미 뒤집힌 패예요!"
	else:
		card.flip()


func _on_card_flipped(card: Card) -> void:
	info_label.text = "%s 이(가) 나왔어요!\n(%d / %d 장)" % [
		card.card_name, deck.face_up_count(), deck.cards.size()]
