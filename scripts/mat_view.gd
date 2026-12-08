class_name MatView
extends Node2D
## 1번 매트 화면 바탕을 그려요: 매트 테두리(가는 선)와 왼쪽 시작 구역 동그라미.
## 프로젝터 빛이 매트를 너무 밝히지 않도록 나머지는 검은색이에요.

var mapping: MatMapping


func set_mapping(map: MatMapping) -> void:
	mapping = map
	mapping.changed.connect(queue_redraw)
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
		draw_string(ThemeDB.fallback_font, mapping.mm_to_pixel(center_mm) + Vector2(-34, 8),
			"시작", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.9, 0.7, 0.2, 0.9))
