class_name MatWindow
extends Window
## 1번 화면: 프로젝터로 매트 바닥에 비추는 창이에요.
## 화투패만 깔려 있고, 공이 멈춘 패가 뒤집혀요. 글자 안내는 2번 모니터에 나와요.
##
## 모니터가 2개 이상이면 projector_screen 번 화면에 전체화면으로 띄워요.
## 모니터가 1개면 작은 창으로 띄워서 나란히 시험할 수 있어요.

## 프로젝터가 몇 번 화면인지 (0 = 첫 번째 모니터, 1 = 두 번째 ...)
@export var projector_screen: int = 1
## 매트 그림의 기준 크기 (golf_traker 추천 해상도로 바꾸면 돼요)
@export var mat_size: Vector2i = Vector2i(1920, 1080)
## 모니터가 1개일 때 띄울 창 크기
@export var preview_size: Vector2i = Vector2i(960, 540)


func _ready() -> void:
	title = "1번 화면 - 매트 (프로젝터)"
	# 창 크기가 달라도 그림은 mat_size 기준으로 늘였다 줄였다 해요.
	content_scale_size = mat_size
	content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP

	visible = true


## 실전 모드: 프로젝터 화면에 전체화면 (프로젝터가 없으면 작은 창)
## 시험 모드(test = true): 첫 번째 모니터 위쪽 오른쪽에 작은 창. 마우스로 옮기고 크기를 바꿀 수 있어요.
func apply_mode(test: bool) -> void:
	var has_projector := DisplayServer.get_screen_count() > projector_screen
	if has_projector and not test:
		current_screen = projector_screen
		mode = Window.MODE_FULLSCREEN
		return
	mode = Window.MODE_WINDOWED
	unresizable = false
	borderless = false
	size = preview_size
	var screen := DisplayServer.screen_get_usable_rect(0)
	if test:
		# 위쪽 오른쪽 (2번 화면 창 옆). 아래쪽은 시뮬레이터 창 자리로 비워 둬요.
		position = screen.position + Vector2i(screen.size.x - preview_size.x - 10, 40)
	else:
		# 모니터가 1개일 때: 오른쪽 아래
		position = screen.position + screen.size - preview_size - Vector2i(20, 60)
