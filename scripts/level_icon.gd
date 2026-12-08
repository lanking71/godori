class_name LevelIcon
extends Control
## 난이도 버튼 안 그림: 화투 패 하나와 골프공. 아마는 패가 크고, 투어프로는 아주 작아요.

@export var card_scale := 1.0:
	set(value):
		card_scale = value
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var full := minf(size.x * 0.55, size.y * 0.95)
	var card_size := Vector2(full * 0.62, full) * card_scale
	var center := Vector2(size.x * 0.42, size.y / 2.0)
	var rect := Rect2(center - card_size / 2.0, card_size)
	# 뒷면 패: 빨간 몸통 + 흰 테두리
	draw_rect(rect.grow(maxf(3.0, card_size.x * 0.06)), Color(1, 0.97, 0.9))
	draw_rect(rect, Color(0.78, 0.12, 0.15))
	draw_rect(rect.grow(-card_size.x * 0.14), Color(0.9, 0.3, 0.25), false, maxf(2.0, card_size.x * 0.04))
	# 골프공 (크기는 늘 같아요. 그래서 패가 작을수록 어려워 보여요)
	var ball_r := full * 0.09
	var ball := Vector2(size.x * 0.86, size.y - ball_r * 1.6)
	draw_circle(ball + Vector2(2, 3), ball_r, Color(0, 0, 0, 0.35))
	draw_circle(ball, ball_r, Color.WHITE)
	draw_circle(ball + Vector2(-ball_r * 0.3, -ball_r * 0.3), ball_r * 0.25, Color(0.85, 0.85, 0.85))
