class_name MenuChoice
extends Control
## 처음 메뉴의 고르기 묶음 하나: 이름표(그림 + 글) 아래에 고를 칸이 나란히 있어요. 고른 칸은 금색이에요.
## MulliganPicker 와 같은 색을 써서 한 가족처럼 보여요. 모든 게임이 같은 파일을 써요.

signal picked(index: int)

enum Icon { PEOPLE, FLAG, STAR }

const PAD := 16.0
const GAP := 10.0
const HEAD := 50.0   ## 이름표 높이 (위에 놓을 때)
const SIDE := 116.0  ## 이름표 너비 (왼쪽에 놓을 때)
const CARD := Color("0a1226")

var value := 0:
	set(next):
		value = next
		for button in buttons:
			button.queue_redraw()
var side_title := false  ## true 면 이름표를 왼쪽에 놓아요 (자리가 좁을 때)
var buttons: Array[Button] = []
var _title := ""
var _icon := Icon.PEOPLE
var _accent := Color.WHITE
var _labels: Array[String] = []
var _bold := FontVariation.new()


## 예: MenuChoice.new("인원", MenuChoice.Icon.PEOPLE, ["1명", "2명"], Color.SKY_BLUE)
func _init(title: String, icon: Icon, labels: Array[String], accent: Color) -> void:
	_title = title
	_icon = icon
	_labels = labels
	_accent = accent
	_bold.base_font = ThemeDB.fallback_font
	_bold.variation_embolden = 0.6
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in labels.size():
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		button.pressed.connect(picked.emit.bind(i))
		button.draw.connect(_draw_choice.bind(button, i))
		add_child(button)
		buttons.append(button)
	resized.connect(place)


func place() -> void:
	var left := SIDE if side_title else PAD
	var top := 8.0 if side_title else HEAD
	var bottom := 8.0 if side_title else PAD
	var wide := (size.x - left - PAD - GAP * (buttons.size() - 1)) / buttons.size()
	for i in buttons.size():
		buttons[i].position = Vector2(left + (wide + GAP) * i, top)
		buttons[i].size = Vector2(wide, size.y - top - bottom)
		buttons[i].queue_redraw()
	queue_redraw()


static func card_style(accent: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = CARD
	style.border_color = Color(accent, 0.55)
	style.set_border_width_all(3)
	style.set_corner_radius_all(24)
	return style


func _draw() -> void:
	draw_style_box(card_style(_accent), Rect2(Vector2.ZERO, size))
	if side_title:
		_draw_icon(self, Vector2(SIDE / 2.0, size.y * 0.34), 34.0, 1, _accent)
		draw_string(_bold, Vector2(0, size.y * 0.84), _title, HORIZONTAL_ALIGNMENT_CENTER, SIDE, 26, _accent)
		return
	var font_size := 34
	var wide := _bold.get_string_size(_title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var x := (size.x - wide - 46.0) / 2.0
	_draw_icon(self, Vector2(x + 17.0, HEAD / 2.0 + 1.0), 34.0, 1, _accent)
	draw_string(_bold, Vector2(x + 46.0, HEAD / 2.0 + 13.0), _title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, _accent)


func _draw_choice(button: Button, i: int) -> void:
	var on := value == i
	var box := Rect2(Vector2.ZERO, button.size).grow(-3.0 if button.is_pressed() else 0.0)
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(18)
	style.bg_color = MulliganPicker.GOLD.lightened(0.12) if on else MulliganPicker.NAVY
	style.border_color = Color("fff3b0") if on else Color(MulliganPicker.LINE, 0.75)
	style.set_border_width_all(5 if on else 2)
	if on:
		style.shadow_color = Color(MulliganPicker.GOLD, 0.45)
		style.shadow_size = 7
	button.draw_style_box(style, box)
	var ink := MulliganPicker.NAVY if on else Color("dfe8f7")
	var count := i + 1  # 1명 = 사람 하나, 18홀 = 깃발 둘, 투어프로 = 별 셋
	var tall := minf(button.size.y * 0.34, (button.size.x - 30.0) / (count * 0.84))
	_draw_icon(button, Vector2(button.size.x / 2.0, button.size.y * 0.31), tall, count,
		ink if on else _accent)
	var font_size := int(button.size.y * 0.36)
	while _bold.get_string_size(_labels[i], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > button.size.x - 16.0:
		font_size -= 1
	button.draw_string(_bold, Vector2(0, button.size.y * 0.86), _labels[i], HORIZONTAL_ALIGNMENT_CENTER, button.size.x, font_size, ink)


## 사람, 깃발, 별을 count 개 나란히 그려요. tall = 그림 하나의 높이
func _draw_icon(on: CanvasItem, at: Vector2, tall: float, count: int, color: Color) -> void:
	var step := tall * 0.84
	for i in count:
		var c := at + Vector2((i - (count - 1) / 2.0) * step, 0)
		match _icon:
			Icon.PEOPLE:
				on.draw_circle(c - Vector2(0, tall * 0.25), tall * 0.21, color, true, -1, true)
				var body := PackedVector2Array()
				for k in 17:  # 어깨: 반달 모양
					var angle := PI + PI * k / 16.0
					body.append(c + Vector2(cos(angle) * tall * 0.36, tall * 0.46 + sin(angle) * tall * 0.44))
				_fill(on, body, color)
			Icon.FLAG:
				var pole := c + Vector2(-tall * 0.2, 0)
				on.draw_line(pole - Vector2(0, tall * 0.5), pole + Vector2(0, tall * 0.5), color, tall * 0.1, true)
				_fill(on, PackedVector2Array([pole + Vector2(0, -tall * 0.5),
					pole + Vector2(tall * 0.62, -tall * 0.24), pole + Vector2(0, tall * 0.04)]), color)
			Icon.STAR:
				var star := PackedVector2Array()
				for k in 10:
					var reach := tall * (0.48 if k % 2 == 0 else 0.21)
					star.append(c + Vector2.from_angle(-PI / 2.0 + PI * k / 5.0) * reach)
				_fill(on, star, color)


## 가장자리가 매끈하게 보이도록 얇은 선을 덧그려요
func _fill(on: CanvasItem, shape: PackedVector2Array, color: Color) -> void:
	on.draw_colored_polygon(shape, color)
	shape.append(shape[0])
	on.draw_polyline(shape, color, 1.5, true)
