extends Node2D
## 3단계 시험 화면이에요.
## 공 신호는 InputSource 에서 와요. 지금은 MouseSimulator(왼쪽 클릭)가 공 대신이에요.
## 오른쪽 클릭 또는 R 키: 새로 섞어서 다시 깔아요.

@onready var deck: Deck = $Deck
@onready var input_source: InputSource = $InputSource
@onready var ball_marker: BallMarker = $BallMarker
@onready var info_label: Label = $InfoLabel


func _ready() -> void:
	input_source.ball_stopped.connect(_on_ball_stopped)
	new_round()


## 새로 섞어서 깔고, 안내 글자를 처음으로 돌려요.
func new_round() -> void:
	deck.deal()
	for card in deck.cards:
		card.flipped.connect(_on_card_flipped)
	input_source.accepting = true
	info_label.text = "카드를 눌러 보세요"


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_RIGHT:
		new_round()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_R:
		new_round()


## "공이 여기서 멈췄어요" 방송을 받으면 하는 일이에요.
func _on_ball_stopped(point: Vector2, _source: String) -> void:
	ball_marker.show_at(point)
	var card := deck.card_at(point)
	if card == null:
		info_label.text = "빈 곳이에요!"
	elif card.is_face_up:
		info_label.text = "이미 뒤집힌 패예요!"
	else:
		input_source.accepting = false  # 뒤집는 동안은 다음 공을 받지 않아요
		card.flip()


func _on_card_flipped(card: Card) -> void:
	input_source.accepting = true
	info_label.text = "%s 이(가) 나왔어요!\n(%d / %d 장)" % [
		card.card_name, deck.face_up_count(), deck.cards.size()]
