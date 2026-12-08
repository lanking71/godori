class_name PeopleIcon
extends Control
## 사람 모양 아이콘을 count 명만큼 그려요. (인원 고르기 버튼 안에 들어가요)

@export var count := 1:
	set(value):
		count = value
		queue_redraw()
@export var color := Color(1, 0.93, 0.75)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	# 줄마다 몇 명인지: 1 / 2 / 1+2 / 2+2 / 2+3
	var rows: Array = [[1], [2], [1, 2], [2, 2], [2, 3]][clampi(count, 1, 5) - 1]
	var unit := minf(size.x / 3.2, size.y / (rows.size() * 1.15))
	var total_h := unit * 1.1 * rows.size()
	var y := (size.y - total_h) / 2.0 + unit * 0.3
	for n: int in rows:
		var row_w := unit * 1.05 * n
		var x := (size.x - row_w) / 2.0 + unit * 0.52
		for _i in range(n):
			_person(Vector2(x, y), unit)
			x += unit * 1.05
		y += unit * 1.1


func _person(top: Vector2, unit: float) -> void:
	var head_r := unit * 0.2
	draw_circle(top + Vector2(0, head_r), head_r, color)
	# 어깨와 몸: 반원 + 네모
	var body_top := top + Vector2(0, head_r * 2 + unit * 0.06)
	var w := unit * 0.36
	draw_circle(body_top + Vector2(0, w), w, color)
	draw_rect(Rect2(body_top + Vector2(-w, w), Vector2(w * 2, unit * 0.22)), color)
