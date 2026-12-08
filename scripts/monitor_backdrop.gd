class_name MonitorBackdrop
extends Control
## 2번 모니터의 배경이에요. 짙은 초록 펠트 + 가운데 은은한 빛 + 금색 선으로 꾸며요.

const GOLD := Color(1.0, 0.82, 0.35)
## 화면 크기 (가로 1920×1080, 세로 1080×1920)
var SCREEN := Vector2(1920, 1080)
## 큰 패가 나오는 무대 자리
var STAGE := Rect2(60, 160, 980, 720)


func _ready() -> void:
	size = SCREEN
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## 가로 / 세로 화면에 맞게 다시 그려요.
func set_layout(screen: Vector2, stage: Rect2) -> void:
	SCREEN = screen
	STAGE = stage
	size = screen
	queue_redraw()


func _draw() -> void:
	# 1) 위는 조금 밝고 아래는 어두운 초록
	var top := Color(0.07, 0.27, 0.17)
	var bottom := Color(0.02, 0.1, 0.07)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(SCREEN.x, 0), SCREEN, Vector2(0, SCREEN.y)]),
		PackedColorArray([top, top, bottom, bottom]))
	# 2) 무대 뒤의 은은한 빛 (동그라미를 여러 겹)
	var center := STAGE.get_center()
	for i in range(12):
		var r := 520.0 - i * 38.0
		draw_circle(center, r, Color(0.3, 0.75, 0.45, 0.025))
	# 3) 무대 테두리
	var stage := StyleBoxFlat.new()
	stage.bg_color = Color(0, 0, 0, 0.18)
	stage.border_color = Color(GOLD, 0.45)
	stage.set_border_width_all(2)
	stage.set_corner_radius_all(24)
	draw_style_box(stage, STAGE)
	# 4) 제목 아래 금색 선 (가운데가 진하고 양 끝은 흐려요)
	var y := STAGE.position.y - 20.0
	var margin := SCREEN.x * 0.08
	for i in range(40):
		var t := i / 39.0
		var alpha := 1.0 - absf(t - 0.5) * 2.0
		var x0 := lerpf(margin, SCREEN.x - margin, t)
		draw_line(Vector2(x0, y), Vector2(x0 + (SCREEN.x - margin * 2) / 39.0, y), Color(GOLD, alpha * 0.9), 3)
	# 5) 바깥 가는 금색 테두리
	draw_rect(Rect2(Vector2(14, 14), SCREEN - Vector2(28, 28)), Color(GOLD, 0.35), false, 2)
