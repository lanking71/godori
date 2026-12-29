class_name GameManager
extends Node
## 게임 규칙 담당이에요. 화면은 모르고, "누구 차례인지, 누가 무슨 패를 가졌는지"만 기억해요.
## 한 사람이 2장을 연달아 친 다음, 다음 사람 차례로 넘어가요. 모두 2장이 되면 한 판이 끝나요.

## 차례가 바뀌면 하는 방송
signal turn_changed(player: Dictionary)
## 한 사람이 2장을 다 가지면 하는 방송 (index = 그 사람 번호, 0부터)
signal player_done(index: int)
## 모두 2장씩 가지면 하는 방송
signal round_finished(players: Array)

## 공이 빈 곳이나 이미 뒤집힌 패에 멈췄을 때의 규칙
enum MissRule {
	RETRY,  ## 같은 사람이 다시 쳐요
	PASS,   ## 차례가 다음 사람에게 넘어가요
}

## 한 사람이 가질 카드 수
const CARDS_PER_PLAYER := 2
const MIN_PLAYERS := 1
const MAX_PLAYERS := 4
## 처음 켰을 때의 멀리건 수. (빗나감 3번이면 끝나던 예전 규칙과 같아요: 2번 다시 치고 3번째에 끝)
const DEFAULT_MULLIGANS := 2

## 몇 명이 하는지 (1 ~ 4명. 게임 시작 화면에서 골라요)
@export_range(1, 5) var player_count: int = 4
## 시작 화면에서 고른 캐릭터 id (1번 자리부터). 지금은 받아 두기만 해요. (Characters 참고)
var character_ids: Array[String] = []
## 처음 메뉴에서 고른 멀리건 수 (0~3). 다시 치는 기회는 이것 하나뿐이에요.
var chances := DEFAULT_MULLIGANS
## 사람마다 남은 멀리건. 새 홀이 되면 모두 다시 가득 차요.
var mulligans := Mulligans.new()
## 멀리건 버튼으로 돌려놓을 수 있는 패: 이번 차례에 방금 가져간 첫 번째 패. 없으면 null
var _undo_card: Card
## 빗나갔을 때 규칙 (기본: 다시 치기)
@export var miss_rule: MissRule = MissRule.RETRY

## 동네 규칙 (13·18광땡 순위, 암행어사, 땡잡이, 구사 등). 인스펙터에서 바꿔요.
@export var rules: HouseRules = HouseRules.new()

## 사람 목록. 한 사람 = {"name": "곰돌이"(캐릭터가 없으면 "1번"), "character": 캐릭터 id, "cards": [카드, 카드], "slots": 끝낸 패 자리 수, "misses": 빗나간 수 (2장 합쳐서)}
## slots 는 가져간 패 + 기회를 다 써서 못 가져간 패 예요. 2 가 되면 그 사람은 끝.
var players: Array[Dictionary] = []
## 한 판이 끝났을 때 족보 계산 결과 (HandEvaluator.decide 가 돌려준 값)
var last_result: Dictionary = {}
## 지금 차례인 사람의 번호 (0부터 시작)
var current_index := 0
## 한 판이 끝났는지
var is_finished := false


## 새 판을 시작해요. first_index = 먼저 치는 사람 번호 (0부터. 라운드 게임에서 지난 홀 1등부터 칠 때 써요)
func start_round(first_index := 0) -> void:
	player_count = clampi(player_count, MIN_PLAYERS, MAX_PLAYERS)
	players.clear()
	# 캐릭터를 골랐으면 캐릭터 이름, 아니면 "1번"
	var use_characters := character_ids.size() == player_count
	for i in range(player_count):
		var id := character_ids[i] if use_characters else ""
		players.append({"name": Characters.name_of(id) if use_characters else "%d번" % (i + 1),
			"character": id, "cards": [], "slots": 0, "misses": 0})
	current_index = clampi(first_index, 0, player_count - 1)
	is_finished = false
	last_result = {}
	mulligans.setup(player_count, chances)
	_undo_card = null
	turn_changed.emit(current_player())


func current_player() -> Dictionary:
	return players[current_index]


## 지금 차례인 사람에게 남은 멀리건
func mulligan_left() -> int:
	return mulligans.left(current_index)


## 첫 번째 패를 돌려놓을 수 있는지. 다음 공을 치면(패를 가져가거나 빗나가면) 못 돌려놓아요.
## 두 번째 패는 족보가 다 보인 뒤라서 못 돌려놓아요.
func can_undo() -> bool:
	return not is_finished and _undo_card != null and mulligan_left() > 0


## 멀리건 버튼: 첫 번째 패를 돌려놓고 멀리건을 하나 써요. 돌려놓은 패를 알려 줘요 (못 하면 null).
func undo_card() -> Card:
	if not can_undo() or not mulligans.take(current_index):
		return null
	var card := _undo_card
	_undo_card = null
	current_player()["cards"].erase(card)
	current_player()["slots"] = 0
	return card


## 지금 차례인 사람에게 카드를 줘요. 2장이 되면 다음 사람으로 넘겨요.
func give_card(card: Card) -> void:
	if is_finished:
		return
	current_player()["cards"].append(card)
	_undo_card = card if int(current_player()["slots"]) == 0 else null
	_finish_slot()


## 공이 빈 곳이나 매트 밖에 멈췄을 때 불러요.
## 멀리건이 있으면 저절로 하나 쓰고 같은 사람이 다시 쳐요. 없으면 그 사람의 이번 홀은 끝나요.
## 돌려주는 값: {"left": 남은 멀리건, "forfeit": 멀리건이 없어서 차례가 끝났는지}
func on_miss() -> Dictionary:
	if is_finished:
		return {"left": 0, "forfeit": false}
	if miss_rule == MissRule.PASS:
		_next_turn()
		return {"left": 0, "forfeit": false}
	var player := current_player()
	player["misses"] += 1
	_undo_card = null
	if mulligans.take(current_index):
		return {"left": mulligan_left(), "forfeit": false}
	# 멀리건이 없어요: 남은 패 자리는 못 가져가고 차례가 끝나요
	player["slots"] = CARDS_PER_PLAYER - 1
	_finish_slot()
	return {"left": 0, "forfeit": true}


## 패 자리 하나가 끝났어요 (가져갔든 못 가져갔든). 2자리가 끝나면 다음 사람.
func _finish_slot() -> void:
	var player := current_player()
	player["slots"] += 1
	if player["slots"] < CARDS_PER_PLAYER:
		turn_changed.emit(player)  # 같은 사람이 한 장 더 쳐요
		return
	_undo_card = null
	player_done.emit(current_index)
	if _everyone_has_enough():
		is_finished = true
		last_result = _decide_winner()
		round_finished.emit(players)
	else:
		_next_turn()


func _next_turn() -> void:
	# 카드가 다 찬 사람은 건너뛰어요. (지금 규칙에선 모두 똑같이 받지만 안전하게)
	for _i in range(players.size()):
		current_index = (current_index + 1) % players.size()
		if current_player()["slots"] < CARDS_PER_PLAYER:
			break
	turn_changed.emit(current_player())


func _everyone_has_enough() -> bool:
	for player in players:
		if player["slots"] < CARDS_PER_PLAYER:
			return false
	return true


## 이 사람 혼자의 족보 (2장을 다 가졌을 때만). 점수판에 보여줘요.
## 암행어사·땡잡이처럼 남의 패를 봐야 하는 규칙은 마지막에 decide 에서 따져요.
func hand_of(index: int) -> Dictionary:
	var cards: Array = players[index]["cards"]
	if cards.size() < CARDS_PER_PLAYER:
		return {}
	return HandEvaluator.evaluate(cards[0], cards[1], rules)


## 모두의 패를 족보 계산기에 넣어서 승자를 정해요.
## 2장을 다 못 가진 사람은 족보가 없어서 져요 (점수 -1).
func _decide_winner() -> Dictionary:
	var hands: Array = []
	var names: Array = []
	var full: Array[int] = []  # 2장을 가진 사람 번호
	for i in range(players.size()):
		if players[i]["cards"].size() >= CARDS_PER_PLAYER:
			full.append(i)
			hands.append(players[i]["cards"])
			names.append(players[i]["name"])
	var results: Array[Dictionary] = []
	for player in players:
		results.append({"name": "족보 없음 (패 %d장)" % player["cards"].size(), "score": -1, "special": ""})
	if full.is_empty():
		return {"results": results, "winners": [], "redeal": true,
			"reason": "아무도 패 2장을 못 가져서"}
	var decided := HandEvaluator.decide(hands, rules, names)
	for k in range(full.size()):
		results[full[k]] = decided["results"][k]
	var winners: Array[int] = []
	for w in decided["winners"]:
		winners.append(full[w])
	return {"results": results, "winners": winners, "redeal": decided["redeal"], "reason": decided["reason"]}
