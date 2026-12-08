class_name BallTrail
extends Node2D
## 굴러가는 공의 길(궤적)을 매트 화면에 그려줘요.
## golf_traker 가 보내는 실시간 공 위치를 이어서 선으로 그리고, 맨 앞에는 빛나는 공을 그려요.
## 공이 멈추면 길이 잠시 남아 있다가 흐려지고, 다음 퍼팅이 시작되면 지워요.

## 길 색깔
@export var line_color: Color = Color(0.3, 0.9, 1.0, 0.9)
## 길 굵기 (픽셀)
@export var line_width: float = 8.0
## 공 크기 (픽셀)
@export var ball_radius: float = 12.0
## 공이 멈춘 뒤 길이 남아 있는 시간 (초). 그 다음 흐려져요.
@export var keep_seconds: float = 3.0
## 흐려진 뒤의 진하기 (0 = 완전히 사라짐)
@export var faded_alpha: float = 0.25

var points := PackedVector2Array()
## 지금 공이 굴러가는 중인지
var rolling := false
var _tween: Tween


## 새 퍼팅 시작: 길을 지우고 처음부터 그려요.
func start() -> void:
	points.clear()
	rolling = true
	_reset_fade()
	queue_redraw()


## 공의 새 위치를 길에 붙여요.
func add_point(point: Vector2) -> void:
	if not rolling:
		start()
	# 거의 같은 자리면 건너뛰어요 (선이 지저분해지지 않게)
	if points.size() > 0 and points[points.size() - 1].distance_to(point) < 2.0:
		return
	points.append(point)
	queue_redraw()


## 결과에 들어 있는 정확한 길로 바꾸고, 공이 멈춘 걸로 해요.
func finish(full_path: PackedVector2Array = PackedVector2Array()) -> void:
	if full_path.size() >= 2:
		points = full_path
	rolling = false
	queue_redraw()
	_reset_fade()
	_tween = create_tween()
	_tween.tween_interval(keep_seconds)
	_tween.tween_property(self, "modulate:a", faded_alpha, 0.8)


## 길을 모두 지워요. (퍼팅 취소, 새 판)
func clear() -> void:
	points.clear()
	rolling = false
	_reset_fade()
	queue_redraw()


func _reset_fade() -> void:
	if _tween:
		_tween.kill()
	modulate.a = 1.0


func _draw() -> void:
	if points.size() >= 2:
		# 바깥쪽 은은한 빛 + 안쪽 진한 선
		var glow := line_color
		glow.a *= 0.3
		draw_polyline(points, glow, line_width * 2.5, true)
		draw_polyline(points, line_color, line_width, true)
	if points.size() >= 1:
		var head := points[points.size() - 1]
		draw_circle(head, ball_radius * 1.8, Color(1, 1, 1, 0.25))
		draw_circle(head, ball_radius, Color.WHITE)
