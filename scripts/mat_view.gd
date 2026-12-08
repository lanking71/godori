class_name MatView
extends Node2D
## 1번 매트 화면 바탕을 그려요: 매트 테두리(가는 선)와 왼쪽 시작 구역 동그라미.
## 프로젝터 빛이 매트를 너무 밝히지 않도록 나머지는 검은색이에요.
## 홀컵 자리에는 가는 동그라미를 그려요. 패가 닿는 홀컵은 빨간색이에요.

var mapping: MatMapping
## 패가 닿는 홀컵 id 목록 (Deck 이 알려줘요)
var touched_holes: Array = []
## 마지막으로 공이 멈춘 자리 (엔진이 알려준 곳). 진짜 공 위에 그려지는지 보면 맞추기가 맞는지 알 수 있어요.
var stop_point := Vector2(-1, -1)
var stop_text := ""


## 멈춤 표시는 패 위에 보여야 해서 따로 위층(z_index)에 그려요.
var _stop_layer := Node2D.new()
## K 키: 볼트래커 매트 맞추기용 모서리 표시 (매트 네 모서리에 밝은 ㄱ자 + 번호)
var show_corner_marks := false
const CORNER_NAMES := ["1 왼쪽 위", "2 오른쪽 위", "3 오른쪽 아래", "4 왼쪽 아래"]


func toggle_corner_marks() -> bool:
	show_corner_marks = not show_corner_marks
	_stop_layer.queue_redraw()
	return show_corner_marks


func _ready() -> void:
	_stop_layer.z_index = 15
	_stop_layer.draw.connect(_draw_stop)
	add_child(_stop_layer)


func show_stop(point: Vector2, text: String) -> void:
	stop_point = point
	stop_text = text
	_stop_layer.queue_redraw()


func clear_stop() -> void:
	stop_point = Vector2(-1, -1)
	_stop_layer.queue_redraw()


func _draw_stop() -> void:
	if show_corner_marks and mapping != null:
		_draw_corner_marks()
	# 마지막 멈춤 자리: 흰 십자 + mm 글씨
	if stop_point.x >= 0:
		var white := Color(1, 1, 1, 0.9)
		_stop_layer.draw_arc(stop_point, 22, 0, TAU, 32, white, 3.0)
		_stop_layer.draw_line(stop_point - Vector2(34, 0), stop_point + Vector2(34, 0), white, 2.0)
		_stop_layer.draw_line(stop_point - Vector2(0, 34), stop_point + Vector2(0, 34), white, 2.0)
		if stop_text != "":
			_stop_layer.draw_string(ThemeDB.fallback_font, stop_point + Vector2(30, -28), stop_text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 24, white)


func set_mapping(map: MatMapping) -> void:
	mapping = map
	mapping.changed.connect(queue_redraw)
	mapping.changed.connect(_stop_layer.queue_redraw)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, mapping.picture_size if mapping else Vector2(1920, 1080)), Color.BLACK)
	if mapping == null:
		return
	# 매트 테두리
	var c := mapping.corners
	var outline := PackedVector2Array([c[0], c[1], c[2], c[3], c[0]])
	draw_polyline(outline, Color(0.3, 0.6, 0.3, 0.6), 3.0)
	# 시작 구역 동그라미 (공을 여기에 놓아요)
	var zone := mapping.start_zone
	if zone is Dictionary and zone.get("x_mm") != null:
		var center_mm := Vector2(float(zone["x_mm"]), float(zone["y_mm"]))
		var r := float(zone.get("radius_mm", 150.0))
		var points := PackedVector2Array()
		for k in range(49):
			var angle := TAU * k / 48.0
			points.append(mapping.mm_to_pixel(center_mm + Vector2(cos(angle), sin(angle)) * r))
		draw_polyline(points, Color(0.9, 0.7, 0.2, 0.9), 3.0)
	# 홀컵 (golf_traker 가 알려준 자리)
	for hole in mapping.holes:
		var hole_mm := Vector2(float(hole["x_mm"]), float(hole["y_mm"]))
		var touched: bool = hole.get("id") in touched_holes
		var color := Color(1, 0.25, 0.2, 0.95) if touched else Color(0.6, 0.8, 1.0, 0.5)
		var ring := PackedVector2Array()
		for k in range(33):
			var angle := TAU * k / 32.0
			ring.append(mapping.mm_to_pixel(hole_mm + Vector2(cos(angle), sin(angle)) * (MatMapping.HOLE_RADIUS_MM + 20)))
		draw_polyline(ring, color, 4.0 if touched else 2.0)


## 매트 네 모서리에 밝은 십자 표시. 십자 가운데가 바로 매트 모서리예요.
func _draw_corner_marks() -> void:
	var c := mapping.corners
	var center := (c[0] + c[1] + c[2] + c[3]) / 4.0
	var yellow := Color(1, 0.95, 0.2)
	var font := ThemeDB.fallback_font
	for i in range(4):
		var p := c[i]
		_stop_layer.draw_line(p - Vector2(70, 0), p + Vector2(70, 0), yellow, 5.0)
		_stop_layer.draw_line(p - Vector2(0, 70), p + Vector2(0, 70), yellow, 5.0)
		_stop_layer.draw_arc(p, 26, 0, TAU, 32, Color.WHITE, 4.0)
		_stop_layer.draw_circle(p, 5, Color.RED)
		var label_at := p + (center - p).normalized() * 150
		_stop_layer.draw_string(font, label_at + Vector2(-150, 12), CORNER_NAMES[i],
			HORIZONTAL_ALIGNMENT_CENTER, 300, 40, yellow)
	_stop_layer.draw_string(font, center + Vector2(-800, 0),
		"볼트래커 매트 맞추기: 십자 가운데 1 → 2 → 3 → 4 를 찍어요 (K: 끄기)",
		HORIZONTAL_ALIGNMENT_CENTER, 1600, 40, Color.WHITE)
