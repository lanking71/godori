class_name ShotFilter
extends RefCounted
## 볼트래커가 보낸 공 위치에서 "다른 공" 점을 걸러내요. 위치는 모두 매트 mm, 시각은 초예요.
##
## 굴러오던 방향과 속도로 "다음에는 여기쯤" 을 예상하고, 거기서 벗어난 점은 버려요.
##   - 앞으로: 예상 거리까지는 괜찮아요 (느려지는 건 자연스러워요). 갑자기 빨라지면 안 돼요.
##   - 옆으로: 조금만 괜찮아요. 방향이 확 꺾이면 안 돼요.
##   - 뒤로: near 보다 많이 되돌아가면 안 돼요.
##   - 공이 느려질수록 예상 거리가 짧아져서, 멈추기 직전에는 아주 가까워야(near) 인정돼요.
## 단, 버린 점들이 "계속 굴러가면" (3번 이어서 움직이면) 진짜 공이에요.
## (퍼터·컵에 부딪혀 꺾였거나, 카메라가 잠깐 놓친 경우) 매트의 다른 공은 가만히 있어서 해당하지 않아요.

const DEFAULT_MAX_JUMP := 300.0
## 카메라가 읽는 흔들림 정도 (mm). 이만큼 가까우면 언제나 인정해요.
const DEFAULT_NEAR := 40.0
## 예상 거리의 몇 배까지 앞으로 갈 수 있는지
const SPEED_UP := 1.3
## 예상 거리의 몇 배만큼 옆으로 벗어날 수 있는지 (약 17도)
const SIDE := 0.3
## 출발해서 이만큼 굴러가기 전에는 공이 빨라지는 중이라 거리(max_jump)만 봐요 (mm)
const LAUNCH_MM := 200.0
## 속도는 이 시간(초) 정도의 점으로 재요. 점 하나의 흔들림에 덜 속아요.
const SPEED_WINDOW := 0.08
## 시각을 안 보내 주면 점 사이를 이만큼으로 봐요 (초당 30번)
const FRAME := 1.0 / 30.0
## 예상할 때 쓰는 점 사이 시간의 끝값. 다른 공이 오래 보여도 예상 자리가 멀어지지 않게 해요.
const MAX_DT := 0.1
## 카메라가 공을 아예 놓친 시간(점이 하나도 안 온 시간)은 이만큼까지 더 쳐줘요.
## (손·그림자·프로젝터 빛 때문에 잠깐 놓쳤다가, 더 굴러간 자리에서 다시 찾는 경우)
const MAX_GAP := 0.6
## 굴러간다고 보는 점 사이 거리 (mm)
const MOVING_MM := 15.0
## 이만큼 이어서 움직이면 진짜 공
const RECOVER_COUNT := 3

var max_jump := DEFAULT_MAX_JUMP
var near := DEFAULT_NEAR
## 지금까지 인정한 점
var accepted := PackedVector2Array()
var _times: Array[float] = []
## 마지막으로 점이 온 시각 (버린 점도 포함)
var _seen_t := 0.0
## 버린 점 중에 "굴러가는 중일 수도 있는" 점
var _pending := PackedVector2Array()
var _pending_times: Array[float] = []


func _init(jump := DEFAULT_MAX_JUMP, near_mm := DEFAULT_NEAR) -> void:
	max_jump = jump
	near = near_mm


func reset() -> void:
	accepted.clear()
	_times.clear()
	_seen_t = 0.0
	_pending.clear()
	_pending_times.clear()


## 새 점을 넣어요. t = 추적 시작 후 초 (모르면 -1).
## 이번에 새로 인정한 점들을 돌려줘요. (비어 있으면 버린 거예요)
func push(mm: Vector2, t := -1.0) -> PackedVector2Array:
	if t < 0.0:
		var last_t := 0.0
		if not _pending_times.is_empty():
			last_t = _pending_times[-1] + FRAME
		elif not _times.is_empty():
			last_t = _times[-1] + FRAME
		t = last_t
	var gap := t - _seen_t
	_seen_t = t
	if accepted.is_empty() or _fits(mm, t, gap):
		_drop_pending()
		accepted.append(mm)
		_times.append(t)
		return PackedVector2Array([mm])
	if not _pending.is_empty():
		var step := _pending[-1].distance_to(mm)
		if step < MOVING_MM or step > max_jump:
			_drop_pending()
	_pending.append(mm)
	_pending_times.append(t)
	if _pending.size() < RECOVER_COUNT:
		return PackedVector2Array()
	var back := _pending.duplicate()
	accepted.append_array(back)
	_times.append_array(_pending_times)
	_drop_pending()
	return back


func _drop_pending() -> void:
	_pending.clear()
	_pending_times.clear()


## 이 점이 굴러오던 공의 다음 자리로 말이 되는지
func _fits(mm: Vector2, t: float, gap: float) -> bool:
	var move := mm - accepted[-1]
	var distance := move.length()
	if distance <= near:
		return true
	var launching := accepted.size() < 3 or accepted[0].distance_to(accepted[-1]) < LAUNCH_MM
	if launching:
		return distance <= max_jump
	var velocity := _velocity()
	var limit := clampf(gap, MAX_DT, MAX_GAP)  # 놓친 동안에도 공은 굴러가요
	var expected := velocity.length() * clampf(t - _times[-1], 0.01, limit)  # 이번에 갈 거리
	if distance > max_jump and distance > expected * SPEED_UP + near:
		return false
	var direction := velocity.normalized()
	var forward := move.dot(direction)
	var side := absf(move.cross(direction))
	return forward >= -near and forward <= expected * SPEED_UP + near and side <= expected * SIDE + near


## 마지막 점들로 잰 속도 (mm/초)
func _velocity() -> Vector2:
	var last := accepted.size() - 1
	var first := last - 1
	while first > 0 and _times[last] - _times[first] < SPEED_WINDOW:
		first -= 1
	var seconds := _times[last] - _times[first]
	if seconds <= 0.0:
		return Vector2.ZERO
	return (accepted[last] - accepted[first]) / seconds


## 점 목록 전체를 한 번에 걸러요. (RESULT 의 points) times = 점마다의 초 (없으면 비워요)
static func clean(points: PackedVector2Array, jump := DEFAULT_MAX_JUMP, near_mm := DEFAULT_NEAR,
		times: Array = []) -> PackedVector2Array:
	var filter := ShotFilter.new(jump, near_mm)
	for i in range(points.size()):
		filter.push(points[i], float(times[i]) if i < times.size() else -1.0)
	return filter.accepted
