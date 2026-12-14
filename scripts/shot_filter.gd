class_name ShotFilter
extends RefCounted
## 볼트래커가 보낸 공 위치에서 "다른 공" 점을 걸러내요. 위치는 모두 매트 mm 예요.
##
## 규칙
##   1. 바로 전에 인정한 점에서 max_jump(mm) 보다 멀리 튄 점은 다른 공으로 보고 버려요.
##   2. 다만 버린 점들이 "계속 굴러가면" (3번 이어서 조금씩 움직이면) 진짜 공이에요.
##      (카메라가 잠깐 공을 놓친 경우) 그때는 다시 인정해요.
##      매트에 놓인 다른 공은 가만히 있어서 여기에 해당하지 않아요.

const DEFAULT_MAX_JUMP := 300.0
## 굴러간다고 보는 점 사이 거리 (mm). 가만히 있는 공의 흔들림은 이보다 작아요.
const MOVING_MM := 15.0
## 이만큼 이어서 움직이면 진짜 공
const RECOVER_COUNT := 3

var max_jump := DEFAULT_MAX_JUMP
## 지금까지 인정한 점
var accepted := PackedVector2Array()
## 버린 점 중에 "굴러가는 중일 수도 있는" 점
var _pending := PackedVector2Array()


func _init(jump := DEFAULT_MAX_JUMP) -> void:
	max_jump = jump


func reset() -> void:
	accepted.clear()
	_pending.clear()


## 새 점을 넣어요. 이번에 새로 인정한 점들을 돌려줘요. (비어 있으면 버린 거예요)
func push(mm: Vector2) -> PackedVector2Array:
	if accepted.is_empty() or accepted[-1].distance_to(mm) <= max_jump:
		_pending.clear()
		accepted.append(mm)
		return PackedVector2Array([mm])
	if not _pending.is_empty():
		var step := _pending[-1].distance_to(mm)
		if step < MOVING_MM or step > max_jump:
			_pending.clear()
	_pending.append(mm)
	if _pending.size() < RECOVER_COUNT:
		return PackedVector2Array()
	var back := _pending.duplicate()
	accepted.append_array(back)
	_pending.clear()
	return back


## 점 목록 전체를 한 번에 걸러요. (RESULT 의 points)
static func clean(points: PackedVector2Array, jump: float) -> PackedVector2Array:
	var filter := ShotFilter.new(jump)
	for p in points:
		filter.push(p)
	return filter.accepted
