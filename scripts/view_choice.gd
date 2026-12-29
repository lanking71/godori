class_name ViewChoice
extends MenuChoice
## 처음 메뉴의 "패 보기" 고르기. 모양은 인원·홀·난이도 묶음과 같고 그림만 달라요.
##   0 = 잠깐 보기 (모래시계: 몇 초 보여 주고 엎어요)   1 = 계속 보기 (눈: 앞면 그대로)


func _init(seconds: int) -> void:
	super("패 보기", Icon.STAR, ["%d초만 보기" % seconds, "계속 보기"] as Array[String], Color("ff9f8a"))


## 이름표(count 1)와 첫째 칸은 모래시계와 눈으로 갈라요. 이름표는 self, 칸은 버튼에 그려요.
func _draw_icon(on: CanvasItem, at: Vector2, tall: float, count: int, color: Color) -> void:
	tall = minf(size.y * 0.3, 44.0) if on != self else tall
	if on != self and count == 1:
		_draw_hourglass(on, at, tall, color)
	else:
		_draw_eye(on, at, tall, color)


func _draw_hourglass(on: CanvasItem, at: Vector2, tall: float, color: Color) -> void:
	var w := tall * 0.34
	var h := tall * 0.44
	for side in [-1.0, 1.0]:
		_fill(on, PackedVector2Array([at + Vector2(-w, h * side), at + Vector2(w, h * side), at]), color)
		on.draw_line(at + Vector2(-w * 1.35, h * side * 1.12), at + Vector2(w * 1.35, h * side * 1.12), color, tall * 0.12, true)


func _draw_eye(on: CanvasItem, at: Vector2, tall: float, color: Color) -> void:
	var lids := PackedVector2Array()
	for k in 33:  # 왼쪽 → 위 눈꺼풀 → 오른쪽 → 아래 눈꺼풀 → 왼쪽
		var x := absf(16.0 - absf(k - 16.0)) / 8.0 - 1.0
		var up := -1.0 if k <= 16 else 1.0
		lids.append(at + Vector2(x * tall * 0.66, up * (1.0 - x * x) * tall * 0.4))
	on.draw_polyline(lids, color, tall * 0.1, true)
	on.draw_circle(at, tall * 0.2, color, true, -1, true)
