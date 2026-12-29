class_name StartButton
extends Button
## 처음 메뉴의 [게임 시작] 버튼이에요. 모든 게임이 같은 모양을 써요.
## 아직 다 안 골랐으면(disabled) 어둡고, 다 고르면 금색으로 바뀌고 바깥 테두리가 "누르세요!" 하고 깜빡여요.
## 연출을 끄면(Fx.on() == false) 움직이지 않고 밝은 테두리만 보여요.

const CORNER := 20

var _time := 0.0


func _init() -> void:
	for look in [["disabled", Color(0.09, 0.1, 0.14)], ["normal", Color(1, 0.8, 0.2)], ["hover", Color(1, 0.86, 0.35)],
			["pressed", Color(0.88, 0.66, 0.1)], ["hover_pressed", Color(0.88, 0.66, 0.1)]]:
		var box := StyleBoxFlat.new()
		box.bg_color = look[1]
		box.set_corner_radius_all(CORNER)
		add_theme_stylebox_override(look[0], box)
	add_theme_color_override("font_disabled_color", Color(0.45, 0.49, 0.56))
	for look in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		add_theme_color_override(look, Color(0.1, 0.07, 0.02))


func _process(delta: float) -> void:
	if not disabled and is_visible_in_tree() and Fx.on():
		_time += delta
		queue_redraw()


## 흰 테두리가 1초에 한 번 밝아지고, 금색 테두리가 밖으로 퍼지며 사라져요.
func _draw() -> void:
	if disabled:
		return
	var beat := 0.5 - 0.5 * cos(_time * TAU) if Fx.on() else 1.0
	_ring(8.0, 7, Color(1, 1, 0.85, lerpf(0.45, 1.0, beat)))
	if Fx.on():
		var spread := fposmod(_time, 1.0)
		_ring(8.0 + spread * 18.0, 5, Color(1, 0.82, 0.3, (1.0 - spread) * 0.8))


func _ring(gap: float, thick: int, color: Color) -> void:
	var box := StyleBoxFlat.new()
	box.draw_center = false
	box.border_color = color
	box.set_border_width_all(thick)
	box.set_corner_radius_all(int(CORNER + gap))
	draw_style_box(box, Rect2(Vector2.ZERO, size).grow(gap))
