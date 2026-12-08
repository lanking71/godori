class_name MatCalibration
extends Node2D
## 1번 매트 화면에서 "프로젝터 그림 ↔ 실제 매트" 를 맞추는 도구예요.
## C 키로 켜면 매트 화면에 빨간 동그라미 4개가 나와요.
## 마우스로 끌어서 진짜 매트 네 모서리 위에 하나씩 올려 놓고, 다시 C 를 누르면 저장돼요.
##   1 = 왼쪽 위, 2 = 오른쪽 위, 3 = 오른쪽 아래, 4 = 왼쪽 아래
##   (golf_traker 화면에 보이는 매트 방향 기준. 시작 구역이 왼쪽, 홀컵이 오른쪽)

signal finished

const HANDLE_RADIUS := 26.0
const NAMES := ["1 왼쪽 위", "2 오른쪽 위", "3 오른쪽 아래", "4 왼쪽 아래"]

var mapping: MatMapping
var active := false
var _points := PackedVector2Array()
var _dragging := -1


func _ready() -> void:
	visible = false
	z_index = 20


## 맞추기 시작
func begin(map: MatMapping) -> void:
	mapping = map
	_points = map.corners.duplicate()
	active = true
	visible = true
	queue_redraw()


## 맞추기 끝: 저장하고 방송해요.
func end() -> void:
	if not active:
		return
	active = false
	visible = false
	_dragging = -1
	mapping.set_corners(_points)
	mapping.save()
	finished.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var point: Vector2 = get_canvas_transform().affine_inverse() * event.position
		if event.pressed:
			_dragging = _nearest_handle(point)
		else:
			_dragging = -1
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _dragging != -1:
		_points[_dragging] = get_canvas_transform().affine_inverse() * event.position
		mapping.set_corners(_points)  # 움직이는 동안 바로 반영
		queue_redraw()
		get_viewport().set_input_as_handled()


func _nearest_handle(point: Vector2) -> int:
	var best := -1
	var best_dist := HANDLE_RADIUS * 3
	for i in range(_points.size()):
		var d := point.distance_to(_points[i])
		if d < best_dist:
			best = i
			best_dist = d
	return best


func _draw() -> void:
	if not active:
		return
	var white := Color(1, 1, 1, 0.9)
	# 매트 테두리와 격자 (매트 mm 를 10칸 × 5칸으로 나눠서 그려요)
	for i in range(11):
		var x := mapping.mat_mm.x * i / 10.0
		draw_line(mapping.mm_to_pixel(Vector2(x, 0)), mapping.mm_to_pixel(Vector2(x, mapping.mat_mm.y)),
			Color(1, 1, 1, 0.25 if i % 10 else 0.9), 2.0)
	for j in range(6):
		var y := mapping.mat_mm.y * j / 5.0
		draw_line(mapping.mm_to_pixel(Vector2(0, y)), mapping.mm_to_pixel(Vector2(mapping.mat_mm.x, y)),
			Color(1, 1, 1, 0.25 if j % 5 else 0.9), 2.0)
	var font := ThemeDB.fallback_font
	for i in range(_points.size()):
		draw_circle(_points[i], HANDLE_RADIUS, Color(0.9, 0.1, 0.1, 0.85))
		draw_arc(_points[i], HANDLE_RADIUS, 0, TAU, 32, white, 3.0)
		var label_pos := _points[i] + Vector2(-60, -HANDLE_RADIUS - 12)
		label_pos.x = clampf(label_pos.x, 10, 1700)
		label_pos.y = clampf(label_pos.y, 30, 1060)
		draw_string(font, label_pos, NAMES[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 32, white)
	draw_string(font, Vector2(420, 1060), "빨간 점을 끌어서 매트 모서리에 맞추고, C 를 누르면 저장",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color(1, 0.9, 0.4))
