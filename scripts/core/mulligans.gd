class_name Mulligans
extends RefCounted
## 멀리건 세기. 모든 게임이 같은 규칙을 써요: 사람마다, 홀마다 고른 수만큼. 새 홀이 되면 모두 다시 가득 차요.
##   var mulligans := Mulligans.new()
##   mulligans.setup(2, 3)      # 두 사람, 한 홀에 3번씩
##   mulligans.take(0)          # 첫 번째 사람이 하나 써요. 남은 것이 없으면 false
##   mulligans.refill()         # 홀이 넘어갈 때 꼭 불러요

var total := 0
var _left: Array[int] = []


func setup(players: int, count: int) -> void:
	total = clampi(count, 0, 3)
	_left.resize(maxi(players, 1))
	refill()


func refill() -> void:
	_left.fill(total)


func left(player: int) -> int:
	return _left[player] if player >= 0 and player < _left.size() else 0


func take(player: int) -> bool:
	if left(player) <= 0:
		return false
	_left[player] -= 1
	return true
