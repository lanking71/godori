class_name CountUp
extends RefCounted
## 점수가 하나씩 날아와 합에 더해지는 연출이에요.
## 도착할 때마다 chip_arrived(번호) 방송을 해요. ShowEffects 가 이걸 받아 "count" 소리를 (점점 높게) 내요.
## 쓰는 법:  count.start(host, [3, 5, 2], 2.0)  →  화면에서는 shown_sum() 과 t 를 보고 그려요.

signal chip_arrived(index: int)

## 진행 (-1 = 안 세는 중, 0 ~ 칸 수 = 몇 번째 점수까지 날아왔는지)
var t := -1.0
var values: Array[int] = []
var _arrived := 0
var _tween: Tween


func running() -> bool:
	return t >= 0.0


## host 는 Tween 을 만들어 줄 노드예요. seconds 동안 전부 세요.
func start(host: Node, new_values: Array, seconds: float) -> void:
	stop()
	values.clear()
	for value in new_values:
		values.append(int(value))
	_arrived = 0
	t = 0.0
	if host == null or not host.is_inside_tree() or values.is_empty():
		t = -1.0
		return
	_tween = host.create_tween()
	_tween.tween_method(_set_t, 0.0, float(values.size()), seconds)
	_tween.tween_callback(func(): t = -1.0)


func stop() -> void:
	if _tween:
		_tween.kill()
		_tween = null
	t = -1.0


## 지금 화면에 보여 줄 합 (세는 중에는 도착한 만큼만)
func shown_sum() -> int:
	var sum := 0.0
	for i in values.size():
		sum += values[i] * (1.0 if t < 0.0 else clampf((t - i - 0.7) / 0.3, 0.0, 1.0))
	return roundi(sum)


func _set_t(value: float) -> void:
	t = value
	while _arrived < values.size() and value >= _arrived + 0.999:
		chip_arrived.emit(_arrived)
		_arrived += 1
