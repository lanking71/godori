class_name GameManager
extends Node
## 게임 규칙 담당이에요. 화면은 모르고, "누구 차례인지, 누가 무슨 패를 가졌는지"만 기억해요.
## 사람마다 돌아가며 한 장씩 가져가서, 모두 2장이 되면 한 판이 끝나요.

## 차례가 바뀌면 하는 방송
signal turn_changed(player: Dictionary)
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
const MAX_PLAYERS := 5

## 몇 명이 하는지 (1 ~ 5명. 게임 시작 화면에서 골라요)
@export_range(1, 5) var player_count: int = 4
## 빗나갔을 때 규칙 (기본: 다시 치기)
@export var miss_rule: MissRule = MissRule.RETRY

## 동네 규칙 (13·18광땡 순위, 암행어사, 땡잡이, 구사 등). 인스펙터에서 바꿔요.
@export var rules: HouseRules = HouseRules.new()

## 사람 목록. 한 사람 = {"name": "1번", "cards": [카드, 카드]}
var players: Array[Dictionary] = []
## 한 판이 끝났을 때 족보 계산 결과 (HandEvaluator.decide 가 돌려준 값)
var last_result: Dictionary = {}
## 지금 차례인 사람의 번호 (0부터 시작)
var current_index := 0
## 한 판이 끝났는지
var is_finished := false


## 새 판을 시작해요.
func start_round() -> void:
	player_count = clampi(player_count, MIN_PLAYERS, MAX_PLAYERS)
	players.clear()
	for i in range(player_count):
		players.append({"name": "%d번" % (i + 1), "cards": []})
	current_index = 0
	is_finished = false
	last_result = {}
	turn_changed.emit(current_player())


func current_player() -> Dictionary:
	return players[current_index]


## 지금 차례인 사람에게 카드를 주고, 다음 사람으로 넘겨요.
func give_card(card: Card) -> void:
	if is_finished:
		return
	current_player()["cards"].append(card)
	if _everyone_has_enough():
		is_finished = true
		last_result = _decide_winner()
		round_finished.emit(players)
	else:
		_next_turn()


## 공이 빈 곳이나 이미 뒤집힌 패에 멈췄을 때 불러요.
func on_miss() -> void:
	if is_finished:
		return
	if miss_rule == MissRule.PASS:
		_next_turn()


func _next_turn() -> void:
	# 카드가 다 찬 사람은 건너뛰어요. (지금 규칙에선 모두 똑같이 받지만 안전하게)
	for _i in range(players.size()):
		current_index = (current_index + 1) % players.size()
		if current_player()["cards"].size() < CARDS_PER_PLAYER:
			break
	turn_changed.emit(current_player())


func _everyone_has_enough() -> bool:
	for player in players:
		if player["cards"].size() < CARDS_PER_PLAYER:
			return false
	return true


## 모두의 패를 족보 계산기에 넣어서 승자를 정해요.
func _decide_winner() -> Dictionary:
	var hands: Array = []
	var names: Array = []
	for player in players:
		hands.append(player["cards"])
		names.append(player["name"])
	return HandEvaluator.decide(hands, rules, names)
