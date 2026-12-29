class_name MulliganPicker
extends Control
## 처음 메뉴의 멀리건 고르기: X, 1, 2, 3 동그라미. 모든 게임이 같은 파일을 써요.
## 정면 화면의 MULLIGAN 동그라미와 같은 금색이라, 고른 것이 바로 보여요.

signal picked(value: int)  ## 0 = 없음(X), 1~3 = 기회 수

const GOLD := Color("ffd21f")
const NAVY := Color("101a33")
const LINE := Color("7f96b8")
const RED := Color("e5383b")

var value := 3:
	set(next):
		value = clampi(next, 0, 3)
		for button in buttons:
			button.queue_redraw()
var buttons: Array[Button] = []
var _bold := FontVariation.new()


func _init() -> void:
	_bold.base_font = ThemeDB.fallback_font
	_bold.variation_embolden = 0.9
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 4:
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.tooltip_text = ["멀리건 없음", "멀리건 1번", "멀리건 2번", "멀리건 3번"][i]
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		button.pressed.connect(picked.emit.bind(i))
		button.draw.connect(_draw_icon.bind(button, i))
		add_child(button)
		buttons.append(button)
	resized.connect(_place)


## 네 칸을 똑같이 나눠요. 손가락이 조금 빗나가도 눌리게 칸 전체가 버튼이에요.
func _place() -> void:
	for i in 4:
		buttons[i].position = Vector2(size.x / 4.0 * i, 0)
		buttons[i].size = Vector2(size.x / 4.0, size.y)
		buttons[i].queue_redraw()


func _draw_icon(button: Button, i: int) -> void:
	var on := value == i
	var at := button.size / 2.0
	var r := minf(at.x, at.y) * (0.84 if on else 0.72)
	if button.is_pressed():
		r *= 0.92
	var main := RED if i == 0 else GOLD
	if on:
		for ring in 4:  # 은은한 빛
			button.draw_circle(at, r * (1.19 - ring * 0.045), Color(main, 0.10 + ring * 0.05), true, -1, true)
		button.draw_circle(at, r, main.darkened(0.28), true, -1, true)
		button.draw_circle(at - Vector2(0, r * 0.05), r * 0.94, main, true, -1, true)
		button.draw_circle(at - Vector2(0, r * 0.05), r * 0.80, main.lightened(0.18), true, -1, true)
	else:
		button.draw_circle(at, r, LINE, true, -1, true)
		button.draw_circle(at, r * 0.93, NAVY, true, -1, true)
	var ink := (Color.WHITE if i == 0 else NAVY) if on else Color("dfe8f7")
	if i == 0:
		var arm := r * 0.36
		for slope in [1.0, -1.0]:
			var half := Vector2(arm, arm * slope)
			button.draw_line(at - half, at + half, ink, r * 0.2, true)
			for end in [at - half, at + half]:
				button.draw_circle(end, r * 0.1, ink, true, -1, true)
		return
	var font_size := int(r * 1.25)
	var base := at.y + (_bold.get_ascent(font_size) - _bold.get_descent(font_size)) / 2.0 - (r * 0.05 if on else 0.0)
	button.draw_string(_bold, Vector2(at.x - r, base), str(i), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, font_size, ink)
