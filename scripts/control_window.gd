class_name ControlWindow
extends Window
## 3번 화면에는 안내와 버튼을 보여 줘요. 연결 상태는 F2 설정에서 봐요.

## 그릴 때 쓰는 크기 (가로 화면)
const DESIGN_SIZE := Vector2i(1920, 1080)
## 시험 모드 창 크기
const PREVIEW_SIZE := Vector2i(640, 360)

## 게임 중에 위쪽에 보여 주는 지금 차례 글씨
var status_label: Label
## 예전 게임에서 쓰던 이름이에요. 연결 글씨는 숨겨요.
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
	link_label.hide()
	add_child(link_label)


func set_link(connected: bool, text: String) -> void:
	link_label.hide()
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
