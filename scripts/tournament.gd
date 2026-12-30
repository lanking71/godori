class_name Tournament
extends RefCounted
## 9홀 / 18홀 라운드 게임의 "점수 장부"예요. (화면은 몰라요)
##
## - 1홀 = 섯다 한 판. 그 홀에서 이긴 사람이 +1점, 비기면 비긴 사람 모두 +1점이에요.
## - 마지막 홀까지 합계가 가장 높은 사람이 최종 우승, 합계가 같으면 공동 우승이에요.
## - 다음 홀은 지난 홀 1등부터 쳐요. (골프의 "아너") 공동 1등이면 그중 앞 순서예요.
##
## 쓰는 법:
##   var t := Tournament.new()
##   t.setup(3, 9)            # 3명이 9홀
##   t.record_hole([1])       # 지금 홀은 1번 자리(0부터 세요)가 이겼어요
##   t.advance()              # 다음 홀로 (마지막 홀이면 false)
##   t.totals() / t.leaders() / t.first_player()

## 고를 수 있는 홀 수
const OPTIONS: Array[int] = [9, 18]
## 칸 값: 아직 안 친 홀
const UNPLAYED := -1

var holes_total := 9
var player_count := 1
## 지금 홀 (1부터)
var hole := 1
## points[사람][홀 - 1] = UNPLAYED(-1) / 0점 / 1점
var points: Array = []
## hands[사람][홀 - 1] = 그 홀의 족보 이름 (안 친 홀은 "")
var hands: Array = []
## cards[사람][홀 - 1] = 그 홀에 가져간 패 그림들 (안 친 홀은 [])
var cards: Array = []
## 가장 최근에 끝난 홀의 승자들 (다음 홀 첫 순서를 정할 때 써요)
var last_winners: Array[int] = []


## 새 라운드를 시작해요. 홀 수는 9 또는 18 (다른 값이면 9).
func setup(players: int, holes: int) -> void:
	player_count = clampi(players, GameManager.MIN_PLAYERS, GameManager.MAX_PLAYERS)
	holes_total = holes if holes in OPTIONS else OPTIONS[0]
	hole = 1
	last_winners = []
	points = []
	hands = []
	cards = []
	for _p in range(player_count):
		var row: Array[int] = []
		row.resize(holes_total)
		row.fill(UNPLAYED)
		points.append(row)
		var names: Array[String] = []
		names.resize(holes_total)
		hands.append(names)
		var pictures := []
		for _h in holes_total:
			pictures.append([])
		cards.append(pictures)


## 지금 홀이 끝났어요. winners = 이긴 사람 번호들 (0부터), hand_names = 사람마다 족보 이름, pictures = 사람마다 패 그림 목록. 같은 홀을 다시 기록하면 덮어써요.
func record_hole(winners: Array, hand_names: Array = [], pictures: Array = []) -> void:
	last_winners = []
	for p in range(player_count):
		var won: bool = p in winners
		points[p][hole - 1] = 1 if won else 0
		hands[p][hole - 1] = str(hand_names[p]) if p < hand_names.size() else ""
		cards[p][hole - 1] = pictures[p] if p < pictures.size() else []
		if won:
			last_winners.append(p)


## 다음 홀로 넘어가요. 마지막 홀이었으면 false (그대로예요).
func advance() -> bool:
	if is_last_hole():
		return false
	hole += 1
	return true


func is_last_hole() -> bool:
	return hole >= holes_total


## 끝난 홀이 몇 개인지
func played_holes() -> int:
	var count := 0
	for h in range(holes_total):
		if player_count > 0 and points[0][h] != UNPLAYED:
			count += 1
	return count


## 한 사람의 점수 합계. from_hole ~ to_hole (1부터, 둘 다 포함). 안 친 홀은 0점으로 세요.
func total_of(player: int, from_hole := 1, to_hole := 0) -> int:
	var last := holes_total if to_hole <= 0 else mini(to_hole, holes_total)
	var sum := 0
	for h in range(maxi(from_hole, 1), last + 1):
		sum += maxi(points[player][h - 1], 0)
	return sum


## 모두의 합계
func totals() -> Array[int]:
	var out: Array[int] = []
	for p in range(player_count):
		out.append(total_of(p))
	return out


## 지금 1등(들). 아직 끝난 홀이 없으면 빈 목록. 동점이면 모두 들어가요.
func leaders() -> Array[int]:
	var out: Array[int] = []
	if played_holes() == 0:
		return out
	var all := totals()
	var best: int = all.max()
	for p in range(player_count):
		if all[p] == best:
			out.append(p)
	return out


## 최종 우승자(들) = 지금까지 점수로 가장 높은 사람들
func final_winners() -> Array[int]:
	return leaders()


## 다음 홀(또는 같은 홀을 다시 할 때) 먼저 치는 사람.
## 지난 홀 승자 중 앞 순서예요. 승자가 없으면 0번.
func first_player() -> int:
	if last_winners.is_empty():
		return 0
	return last_winners.min()
