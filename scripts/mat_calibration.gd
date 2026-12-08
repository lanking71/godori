class_name MatCalibration
extends Node2D
## 1번 매트 화면에서 "프로젝터 그림 ↔ 실제 매트" 를 맞추는 도구예요. C 키로 켜고 끕니다.
##
## 방법 1) 홀컵 맞추기 (golf_traker 가 홀컵 자리를 알려 줬을 때, 기본)
##   매트 화면에 번호 붙은 파란 동그라미(홀컵)가 나와요.
##   마우스로 끌어서 진짜 홀컵 위에 올려 놓으세요. 4개 이상 맞추면 나머지도 따라와요.
##   → golf_traker 가 아는 홀컵 자리와 그림이 딱 맞으니까 공 위치도 딱 맞아요.
## 방법 2) 모서리 맞추기 (Tab 키로 바꿔요)
##   빨간 점 4개를 매트 네 모서리에 맞춰요.
##   1 = 왼쪽 위, 2 = 오른쪽 위, 3 = 오른쪽 아래, 4 = 왼쪽 아래 (golf_traker 화면 기준)
## 다시 C 를 누르면 저장돼요.

signal finished

const HANDLE_RADIUS := 26.0
const NAMES := ["1 왼쪽 위", "2 오른쪽 위", "3 오른쪽 아래", "4 왼쪽 아래"]

var mapping: MatMapping
var active := false
## true = 홀컵 맞추기, false = 모서리 맞추기
var hole_mode := false
var _points := PackedVector2Array()
var _dragging := -1
## 홀컵 맞추기: 사람이 직접 옮긴 홀컵 (true) 인지
var _moved: Array[bool] = []


func _ready() -> void:
	visible = false
	z_index = 20


## 맞추기 시작
func begin(map: MatMapping) -> void:
	mapping = map
	active = true
	visible = true
	_start_mode(mapping.holes.size() >= 4)


## Tab 키: 홀컵 맞추기 ↔ 모서리 맞추기
func toggle_mode() -> void:
	if active:
		_start_mode(not hole_mode and mapping.holes.size() >= 4)


func _start_mode(holes: bool) -> void:
	hole_mode = holes
	_dragging = -1
	_moved.clear()
	if hole_mode:
		_points = PackedVector2Array()
		for hole in mapping.holes:
			_points.append(mapping.mm_to_pixel(_hole_mm(hole)))
			_moved.append(false)
	else:
		_points = mapping.corners.duplicate()
	queue_redraw()


static func _hole_mm(hole: Dictionary) -> Vector2:
	return Vector2(float(hole["x_mm"]), float(hole["y_mm"]))


## 홀컵 자리로 매트 모서리를 다시 계산해요. 직접 옮긴 홀컵을 훨씬 더 믿어요.
func _fit_holes() -> void:
	var mm_points := []
	var weights := []
	for i in range(mapping.holes.size()):
		mm_points.append(_hole_mm(mapping.holes[i]))
		weights.append(20.0 if _moved[i] else 1.0)
	if mapping.fit_to_points(mm_points, Array(_points), weights):
		# 안 옮긴 홀컵은 새 계산으로 다시 그려요
		for i in range(_points.size()):
			if not _moved[i]:
				_points[i] = mapping.mm_to_pixel(mm_points[i])


## 맞추기 끝: 저장하고 방송해요.
func end() -> void:
	if not active:
		return
	active = false
	visible = false
	_dragging = -1
	if not hole_mode:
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
			if hole_mode and _dragging != -1:
				_moved[_dragging] = true
				_fit_holes()
				queue_redraw()
			_dragging = -1
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _dragging != -1:
		_points[_dragging] = get_canvas_transform().affine_inverse() * event.position
		if not hole_mode:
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
	if hole_mode:
		for i in range(_points.size()):
			var color := Color(0.2, 0.9, 0.3, 0.95) if _moved[i] else Color(0.3, 0.6, 1.0, 0.95)
			draw_arc(_points[i], HANDLE_RADIUS, 0, TAU, 32, color, 5.0)
			draw_line(_points[i] - Vector2(10, 0), _points[i] + Vector2(10, 0), color, 2.0)
			draw_line(_points[i] - Vector2(0, 10), _points[i] + Vector2(0, 10), color, 2.0)
			draw_string(font, _points[i] + Vector2(HANDLE_RADIUS + 4, -HANDLE_RADIUS), str(i + 1),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 32, color)
		draw_string(font, Vector2(260, 1060),
			"파란 동그라미를 진짜 홀컵 위로 끌어 놓으세요 (4개 이상) → C 저장 · Tab 모서리 맞추기",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(1, 0.9, 0.4))
		return
	for i in range(_points.size()):
		draw_circle(_points[i], HANDLE_RADIUS, Color(0.9, 0.1, 0.1, 0.85))
		draw_arc(_points[i], HANDLE_RADIUS, 0, TAU, 32, white, 3.0)
		var label_pos := _points[i] + Vector2(-60, -HANDLE_RADIUS - 12)
		label_pos.x = clampf(label_pos.x, 10, 1700)
		label_pos.y = clampf(label_pos.y, 30, 1060)
		draw_string(font, label_pos, NAMES[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 32, white)
	draw_string(font, Vector2(300, 1060), "빨간 점을 끌어서 매트 모서리에 맞추고, C 를 누르면 저장 · Tab 홀컵 맞추기",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(1, 0.9, 0.4))
