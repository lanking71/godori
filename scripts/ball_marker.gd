class_name BallMarker
extends Node2D
## 공이 멈춘 자리에 하얀 공을 그려줘요. 잠깐 보였다가 천천히 사라져요.

const RADIUS := 14.0
const SHOW_TIME := 1.2

var _tween: Tween


func _ready() -> void:
	visible = false


func _draw() -> void:
	draw_circle(Vector2(3, 4), RADIUS, Color(0, 0, 0, 0.35))  # 그림자
	draw_circle(Vector2.ZERO, RADIUS, Color.WHITE)
	draw_arc(Vector2.ZERO, RADIUS, 0, TAU, 32, Color(0.6, 0.6, 0.6), 1.5)


func show_at(point: Vector2) -> void:
	global_position = point
	visible = true
	modulate.a = 1.0
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_interval(SHOW_TIME)
	_tween.tween_property(self, "modulate:a", 0.0, 0.4)
