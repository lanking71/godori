extends Node2D
## 5단계 시험 화면이에요.
## 처음에 몇 명이 할지(1 ~ 5명) 고르고 시작해요.
## 사람마다 돌아가며 공을 쳐서(지금은 왼쪽 클릭) 한 장씩 가져가요. 모두 2장이 되면 끝나요.
## 오른쪽 클릭 또는 R 키: 같은 인원으로 새로 시작
## M 키: 처음 화면으로 (인원 다시 고르기)

@onready var deck: Deck = $Deck
@onready var game: GameManager = $GameManager
@onready var input_source: InputSource = $InputSource
@onready var ball_marker: BallMarker = $BallMarker
@onready var turn_label: Label = $TurnLabel
@onready var info_label: Label = $InfoLabel
@onready var players_label: Label = $PlayersLabel
@onready var start_menu: CanvasLayer = $StartMenu
@onready var player_buttons: HBoxContainer = $StartMenu/Panel/PlayerButtons


func _ready() -> void:
	input_source.ball_stopped.connect(_on_ball_stopped)
	game.turn_changed.connect(_on_turn_changed)
	game.round_finished.connect(_on_round_finished)
	# 1명 ~ 5명 버튼을 누르면 그 인원으로 시작해요.
	for i in range(player_buttons.get_child_count()):
		var button: Button = player_buttons.get_child(i)
		button.pressed.connect(start_game.bind(i + 1))
	show_start_menu()


## 처음 화면(인원 고르기)을 보여줘요. 이때는 공 신호를 받지 않아요.
func show_start_menu() -> void:
	start_menu.visible = true
	input_source.accepting = false
	deck.deal()  # 뒤에 뒷면 카드가 깔려 보이게 해요


## 고른 인원으로 게임을 시작해요.
func start_game(count: int) -> void:
	game.player_count = count
	start_menu.visible = false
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
	if start_menu.visible:
		# 처음 화면에서는 숫자 키 1 ~ 5 로도 고를 수 있어요.
		if event is InputEventKey and event.pressed \
				and event.keycode >= KEY_1 and event.keycode <= KEY_5:
			start_game(event.keycode - KEY_0)
		return
	if event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_RIGHT:
		new_round()
	elif event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_R:
				new_round()
			KEY_M:
				show_start_menu()


## "공이 여기서 멈췄어요" 방송을 받으면 하는 일이에요.
func _on_ball_stopped(point: Vector2, _source: String) -> void:
	if game.is_finished or start_menu.visible:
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
	var result := game.last_result
	if result["redeal"]:
		turn_label.text = "다시 해요!"
		info_label.text = "%s 이(가) 나와서 다시 해요\nR: 새 판" % result["reason"]
	elif game.players.size() == 1:
		turn_label.text = "내 족보: %s" % result["results"][0]["name"]
		info_label.text = "R: 새 판   M: 인원 다시 고르기"
	else:
		var winner_names: Array[String] = []
		for i in result["winners"]:
			winner_names.append(game.players[i]["name"])
		if winner_names.size() == 1:
			var best: Dictionary = result["results"][result["winners"][0]]
			turn_label.text = "%s 님 승리! (%s)" % [winner_names[0], best["name"]]
		else:
			turn_label.text = "무승부! (%s)" % ", ".join(winner_names)
		info_label.text = "R: 새 판   M: 인원 다시 고르기"
	_update_players_label()


## 오른쪽에 사람별로 가진 패를 보여줘요.
func _update_players_label() -> void:
	var lines: Array[String] = []
	for i in range(game.players.size()):
		var player: Dictionary = game.players[i]
		var names: Array[String] = []
		for card in player["cards"]:
			names.append(card.card_name)
		var marker := "▶ " if i == game.current_index and not game.is_finished else "   "
		var line := "%s%s: %s" % [marker, player["name"], ", ".join(names)]
		# 한 판이 끝났으면 족보 이름도 붙여요. 이긴 사람은 ★
		if game.is_finished and not game.last_result.is_empty():
			var hand: Dictionary = game.last_result["results"][i]
			var star := " ★" if i in game.last_result["winners"] else ""
			line = "%s%s: %s → %s%s" % [marker, player["name"], ", ".join(names), hand["name"], star]
		lines.append(line)
	players_label.text = "\n".join(lines)
