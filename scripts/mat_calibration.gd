class_name MatCalibration
extends Node2D
## 1번 매트 화면에서 "프로젝터 그림 ↔ 실제 매트" 를 맞추는 도구예요. C 키로 켜고 끕니다.
## Tab 키로 방법을 바꿔요. 다시 C 를 누르면 저장돼요.
##
## 방법 1) 모서리 + 공 맞추기 (기본)
##   빨간 점 4개를 매트 네 모서리에 끌어 맞춰요 (예전과 같아요).
##   더 정확하게: 공을 쳐서 멈추면 그 자리에 주황 동그라미가 생겨요 (볼트래커가 "여기 멈췄다" 고 한 곳).
##   주황 동그라미를 마우스로 끌어서 진짜 공 위에 올려 놓으세요.
##   매트 여기저기(네 귀퉁이 쪽 + 가운데)에서 4번 이상 하면 아주 잘 맞아요.
##   Backspace = 마지막 점 지우기
## 방법 2) 홀컵 맞추기 (볼트래커가 홀컵 자리를 보내 줬을 때만)
##   파란 동그라미를 진짜 홀컵 위에 끌어 놓아요. 4개 이상.
## 방법 3) 모서리 맞추기
##   빨간 점 4개를 매트 네 모서리에 맞춰요.
##   1 = 왼쪽 위, 2 = 오른쪽 위, 3 = 오른쪽 아래, 4 = 왼쪽 아래 (golf_traker 화면 기준)

signal finished
## 방법이 바뀌었거나 점이 늘었어요 (모니터 안내 글씨를 바꿔요)
signal mode_changed

enum Mode { BALL, HOLES, CORNERS }

const HANDLE_RADIUS := 26.0
const NAMES := ["1 왼쪽 위", "2 오른쪽 위", "3 오른쪽 아래", "4 왼쪽 아래"]
const MODE_NAMES := ["모서리 + 공 맞추기", "홀컵 맞추기", "모서리 맞추기"]
## 직접 맞춘 점을 얼마나 더 믿을지 (안 맞춘 점 = 1)
const MOVED_WEIGHT := 20.0

var mapping: MatMapping
var active := false
var mode := Mode.BALL
## 화면에 보이는 손잡이 위치 (픽셀)
var _points := PackedVector2Array()
## 손잡이마다 매트 mm 위치 (모서리 맞추기에서는 안 써요)
var _mm: Array[Vector2] = []
## 사람이 직접 옮긴 손잡이인지
var _moved: Array[bool] = []
## 공 맞추기: 앞의 4개는 매트 모서리(보이지 않는 받침점), 그 뒤가 공 점이에요
const BALL_ANCHORS := 4
var _dragging := -1


func _ready() -> void:
	visible = false
	z_index = 20


## 맞추기 시작: 홀컵을 받았으면 홀컵 맞추기, 아니면 공 맞추기
func begin(map: MatMapping) -> void:
	mapping = map
	active = true
	visible = true
	_start_mode(Mode.HOLES if has_holes() else Mode.BALL)


func has_holes() -> bool:
	return mapping != null and mapping.holes.size() >= 4


## Tab 키: 모서리 + 공 맞추기 ↔ 홀컵 맞추기 (볼트래커가 홀컵 자리를 보내 줬을 때만)
func toggle_mode() -> void:
	if not active or not has_holes():
		return
	_start_mode(Mode.HOLES if mode == Mode.BALL else Mode.BALL)


## 공 맞추기에서 공 점이 몇 개인지
func ball_count() -> int:
	return maxi(_points.size() - BALL_ANCHORS, 0) if mode == Mode.BALL else 0


func _start_mode(new_mode: int) -> void:
	mode = new_mode
	_dragging = -1
	_points = PackedVector2Array()
	_mm.clear()
	_moved.clear()
	match mode:
		Mode.HOLES:
			for hole in mapping.holes:
				_add_handle(Vector2(float(hole["x_mm"]), float(hole["y_mm"])))
		Mode.BALL:
			for uv in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				_add_handle(uv * mapping.mat_mm)
		Mode.CORNERS:
			_points = mapping.corners.duplicate()
	queue_redraw()
	mode_changed.emit()


func _add_handle(mm: Vector2) -> void:
	_mm.append(mm)
	_points.append(mapping.mm_to_pixel(mm))
	_moved.append(false)


## 볼트래커가 공이 멈췄다고 알려 줬어요 (main 이 불러요). 공 맞추기면 점을 하나 더해요.
func add_ball_stop(mm: Vector2) -> void:
	if not active or mode != Mode.BALL or mm.x < 0:
		return
	_add_handle(mm)
	queue_redraw()
	mode_changed.emit()


## 맞춘 점들로 모서리를 다시 계산하고, 안 옮긴 점은 새 계산 자리로 옮겨요.
func _fit() -> void:
	var weights := []
	for moved in _moved:
		weights.append(MOVED_WEIGHT if moved else 1.0)
	if mapping.fit_to_points(Array(_mm), Array(_points), weights):
		for i in range(_points.size()):
			if not _moved[i]:
				_points[i] = mapping.mm_to_pixel(_mm[i])


## 맞추기 끝: 저장하고 방송해요.
func end() -> void:
	if not active:
		return
	active = false
	visible = false
	_dragging = -1
	if mode == Mode.CORNERS:
		mapping.set_corners(_points)
	mapping.save()
	finished.emit()


## Backspace: 공 맞추기에서 마지막 공 점을 지워요.
func remove_last() -> void:
	if mode != Mode.BALL or ball_count() == 0:
		return
	_points.remove_at(_points.size() - 1)
	_mm.pop_back()
	_moved.pop_back()
	_fit()
	queue_redraw()
	mode_changed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var point: Vector2 = get_canvas_transform().affine_inverse() * event.position
		if event.pressed:
			_dragging = _nearest_handle(point)
			if _dragging != -1 and mode != Mode.CORNERS:
				_moved[_dragging] = true
		else:
			_dragging = -1
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _dragging != -1:
		_points[_dragging] = get_canvas_transform().affine_inverse() * event.position
		if mode == Mode.CORNERS:
			mapping.set_corners(_points)  # 움직이는 동안 바로 반영
		else:
			_fit()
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
	var help := ""
	match mode:
		Mode.BALL:
			for i in range(BALL_ANCHORS):
				_draw_corner(font, i, white)
			for i in range(BALL_ANCHORS, _points.size()):
				var color := Color(0.2, 0.9, 0.3, 0.95) if _moved[i] else Color(1.0, 0.55, 0.1, 0.95)
				_draw_handle(font, _points[i], str(i - BALL_ANCHORS + 1), color)
			help = "빨간 점을 매트 모서리에 끌어 맞추세요. 더 정확히: 공을 쳐서 생긴 주황 동그라미를 진짜 공 위로 · C 저장"
		Mode.HOLES:
			for i in range(_points.size()):
				var color := Color(0.2, 0.9, 0.3, 0.95) if _moved[i] else Color(0.3, 0.6, 1.0, 0.95)
				_draw_handle(font, _points[i], str(i + 1), color)
			help = "파란 동그라미를 진짜 홀컵 위로 끌어 놓으세요 (4개 이상) · C 저장 · Tab 방법 바꾸기"
		Mode.CORNERS:
			for i in range(_points.size()):
				_draw_corner(font, i, white)
			help = "빨간 점을 끌어서 매트 모서리에 맞추세요 · C 저장 · Tab 방법 바꾸기"
	draw_string(font, Vector2(40, 1060), "[%s] %s" % [MODE_NAMES[mode], help],
		HORIZONTAL_ALIGNMENT_LEFT, 1840, 30, Color(1, 0.9, 0.4))


func _draw_handle(font: Font, at: Vector2, label: String, color: Color) -> void:
	draw_arc(at, HANDLE_RADIUS, 0, TAU, 32, color, 5.0)
	draw_line(at - Vector2(10, 0), at + Vector2(10, 0), color, 2.0)
	draw_line(at - Vector2(0, 10), at + Vector2(0, 10), color, 2.0)
	draw_string(font, at + Vector2(HANDLE_RADIUS + 4, -HANDLE_RADIUS), label,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 32, color)


func _draw_corner(font: Font, i: int, white: Color) -> void:
	draw_circle(_points[i], HANDLE_RADIUS, Color(0.9, 0.1, 0.1, 0.85))
	draw_arc(_points[i], HANDLE_RADIUS, 0, TAU, 32, white, 3.0)
	var label_pos := _points[i] + Vector2(-60, -HANDLE_RADIUS - 12)
	label_pos.x = clampf(label_pos.x, 10, 1700)
	label_pos.y = clampf(label_pos.y, 30, 1060)
	draw_string(font, label_pos, NAMES[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 32, white)
