extends Node2D
## 4단계 시험 화면이에요.
## 사람마다 돌아가며 공을 쳐서(지금은 왼쪽 클릭) 한 장씩 가져가요. 모두 2장이 되면 끝나요.
## 4 / 5 키: 사람 수 바꾸고 새로 시작
## 오른쪽 클릭 또는 R 키: 같은 인원으로 새로 시작

@onready var deck: Deck = $Deck
@onready var game: GameManager = $GameManager
@onready var input_source: InputSource = $InputSource
@onready var ball_marker: BallMarker = $BallMarker
@onready var turn_label: Label = $TurnLabel
@onready var info_label: Label = $InfoLabel
@onready var players_label: Label = $PlayersLabel


func _ready() -> void:
	input_source.ball_stopped.connect(_on_ball_stopped)
	game.turn_changed.connect(_on_turn_changed)
	game.round_finished.connect(_on_round_finished)
	new_round()


## 새로 섞어서 깔고, 새 판을 시작해요.
func new_round() -> void:
	deck.deal()
	for card in deck.cards:
		card.flipped.connect(_on_card_flipped)
	input_source.accepting = true
	info_label.text = "공을 쳐 주세요"
	game.start_round()
	_update_players_label()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_RIGHT:
		new_round()
	elif event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_R:
				new_round()
			KEY_4:
				game.player_count = 4
				new_round()
			KEY_5:
				game.player_count = 5
				new_round()


## "공이 여기서 멈췄어요" 방송을 받으면 하는 일이에요.
func _on_ball_stopped(point: Vector2, _source: String) -> void:
	if game.is_finished:
		return
	ball_marker.show_at(point)
	var card := deck.card_at(point)
	if card == null or card.is_face_up:
		info_label.text = "빈 곳이에요!" if card == null else "이미 뒤집힌 패예요!"
		if game.miss_rule == GameManager.MissRule.RETRY:
			info_label.text += "\n다시 쳐 주세요"
		game.on_miss()
		return
	input_source.accepting = false  # 뒤집는 동안은 다음 공을 받지 않아요
	card.flip()


func _on_card_flipped(card: Card) -> void:
	input_source.accepting = true
	var player := game.current_player()
	card.set_owner_name(player["name"])
	info_label.text = "%s 님이 %s 을(를) 가져갔어요!" % [player["name"], card.card_name]
	game.give_card(card)  # 여기서 다음 사람 차례로 넘어가요
	_update_players_label()


func _on_turn_changed(player: Dictionary) -> void:
	turn_label.text = "%s 님 차례예요 (%d장째)" % [player["name"], player["cards"].size() + 1]


func _on_round_finished(_players: Array) -> void:
	turn_label.text = "모두 2장씩 가졌어요!"
	info_label.text = "족보 계산은 5단계에서 해요\nR: 새 판"


## 오른쪽에 사람별로 가진 패를 보여줘요.
func _update_players_label() -> void:
	var lines: Array[String] = []
	for i in range(game.players.size()):
		var player: Dictionary = game.players[i]
		var names: Array[String] = []
		for card in player["cards"]:
			names.append(card.card_name)
		var marker := "▶ " if i == game.current_index and not game.is_finished else "   "
		lines.append("%s%s: %s" % [marker, player["name"], ", ".join(names)])
	players_label.text = "\n".join(lines)
