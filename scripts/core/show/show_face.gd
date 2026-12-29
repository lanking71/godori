class_name ShowFace
extends RefCounted
## 캐릭터(친구) 그리기 한 곳이에요. 게임마다 친구 그림이 달라서 그리는 방법을 바꿔 끼울 수 있어요.
## 게임 시작할 때:  ShowFace.drawer = func(canvas, id, center, r, pose, time, base, tint): ...
## 아무것도 안 끼우면 바다 친구 이름표는 바다 친구로, 나머지는 동그란 얼굴로 그려요 (pose: idle / happy / sad / head).

## 바꿔 끼우는 그리기 함수. 비어 있으면 기본 얼굴.
static var drawer := Callable()


## canvas 의 center 자리에 반지름 r 로 그려요. base = 부르는 쪽이 이미 옮기거나 줄여 놓은 설정.
static func draw(canvas: CanvasItem, id: String, center: Vector2, r: float, pose := "idle",
		time := 0.0, base := Transform2D.IDENTITY, tint := Color(0.45, 0.7, 1.0)) -> void:
	if drawer.is_valid():
		drawer.call(canvas, id, center, r, pose, time, base, tint)
		return
	if id in SeaFriends.IDS:
		SeaFriends.draw(canvas, id, center, r, pose, time, base)
		return
	draw_default(canvas, center, r, pose, time, tint)


static func draw_default(canvas: CanvasItem, center: Vector2, r: float, pose: String, time: float, tint: Color) -> void:
	var c := center
	match pose:
		"happy":
			c.y -= absf(sin(time * 7.0)) * r * 0.3
		"head", "sad":
			c.x += sin(time * 22.0) * r * 0.05
		_:
			c.y += sin(time * 2.5) * r * 0.04
	canvas.draw_circle(c, r, tint.darkened(0.35))
	canvas.draw_circle(c, r * 0.92, tint)
	var dark := Color(0.08, 0.08, 0.12)
	for side in [-1.0, 1.0]:
		canvas.draw_circle(c + Vector2(side * r * 0.35, -r * 0.15), r * 0.14, Color.WHITE)
		canvas.draw_circle(c + Vector2(side * r * 0.35, -r * 0.12), r * 0.07, dark)
	if pose == "happy":
		canvas.draw_arc(c + Vector2(0, r * 0.1), r * 0.45, 0.2, PI - 0.2, 20, dark, maxf(2.0, r * 0.07), true)
	elif pose == "head" or pose == "sad":
		canvas.draw_arc(c + Vector2(0, r * 0.65), r * 0.4, PI + 0.3, TAU - 0.3, 20, dark, maxf(2.0, r * 0.07), true)
	else:
		canvas.draw_line(c + Vector2(-r * 0.3, r * 0.4), c + Vector2(r * 0.3, r * 0.4), dark, maxf(2.0, r * 0.07), true)
