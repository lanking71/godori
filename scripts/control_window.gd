class_name ControlWindow
extends Window
## 3번 화면: 터치 모니터(가로)에 띄우는 메뉴 창이에요.
## 처음에는 인원·난이도·설정 버튼, 게임 중에는 "다시 하기" 버튼만 크게 나와요.
## 2번 화면(세로 큰 모니터)에는 게임 진행만 나오고 버튼은 안 나와요.

## 그림의 기준 크기 (가로 화면)
const DESIGN_SIZE := Vector2i(1920, 1080)
## 시험 모드 창 크기
const PREVIEW_SIZE := Vector2i(640, 360)

## 게임 중에 위쪽에 보여 주는 지금 차례 글씨
var status_label: Label
## 맨 아래 볼트래커 연결 상태 (초록 = 연결됨, 빨강 = 안 됨)
var link_label: Label


func _ready() -> void:
	title = "3번 화면 - 터치 메뉴"
	content_scale_size = DESIGN_SIZE
	content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	close_requested.connect(func(): get_tree().quit())
	var back := ColorRect.new()
	back.color = Color(0.03, 0.08, 0.05)
	back.size = Vector2(DESIGN_SIZE)
	add_child(back)
	status_label = Label.new()
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.add_theme_font_size_override("font_size", 64)
	status_label.add_theme_color_override("font_color", Color(1, 0.85, 0.4))
	status_label.add_theme_constant_override("outline_size", 10)
	status_label.add_theme_color_override("font_outline_color", Color(0.2, 0.1, 0))
	status_label.position = Vector2(60, 80)
	status_label.size = Vector2(1800, 300)
	add_child(status_label)
	link_label = Label.new()
	link_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	link_label.add_theme_font_size_override("font_size", 30)
	link_label.position = Vector2(40, 1010)
	link_label.size = Vector2(1840, 60)
	var top := CanvasLayer.new()
	top.layer = 20  # 처음 메뉴(어두운 막) 위에도 보이게
	add_child(top)
	top.add_child(link_label)
	set_link(false, "볼트래커 기다리는 중…")


## 볼트래커 연결 상태를 맨 아래에 보여줘요. 처음 메뉴가 떠 있어도 보이게 맨 위 층에 그려요.
func set_link(connected: bool, text: String) -> void:
	link_label.text = ("●  " if connected else "○  ") + text
	link_label.add_theme_color_override("font_color", Color(0.4, 0.95, 0.5) if connected else Color(1, 0.45, 0.4))


## 창을 놓아요. (매트 창과 같은 방법)
## 실전 모드: screen 번 모니터에 전체화면 / 시험 모드: 작은 창 (마우스로 옮길 수 있어요)
func apply_mode(test: bool, screen_index: int) -> void:
	visible = true
	if DisplayServer.get_name() == "headless":
		return
	if not test and screen_index >= 0:
		mode = Window.MODE_WINDOWED
		current_screen = screen_index
		mode = Window.MODE_FULLSCREEN
		return
	mode = Window.MODE_WINDOWED
	unresizable = false
	borderless = false
	size = PREVIEW_SIZE
	var screen := DisplayServer.screen_get_usable_rect(0)
	# 2번 화면 시험 창(왼쪽 위) 오른쪽 아래쪽
	position = screen.position + Vector2i(570, screen.size.y - PREVIEW_SIZE.y - 60)
