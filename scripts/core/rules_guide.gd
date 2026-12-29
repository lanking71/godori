class_name RulesGuide
extends CanvasLayer
## 모니터와 터치 창에 하나씩 붙여요. 두 창의 close_pressed를 같은 닫기 함수에 연결해요.
## 공을 받는 일과 규칙 창을 여는 버튼은 게임이 맡아요.

signal close_pressed

const GOLD := Color("ffda73")
const FONT_SIZE := 40
const MARGIN := 48.0
const GAP := 28.0
const NUMBER_WIDTH := 98.0
const HEADER := 130.0
const FOOTER := 154.0

var is_open := false
var _screen := Vector2(1920, 1080)
var _back := ColorRect.new()
var _title := Label.new()
var _picture := Control.new()
var _body := Control.new()
var _rows: Array[Label] = []
var _close_button := Button.new()
var _draw_picture := Callable()


func _init() -> void:
	layer = 30
	hide()
	_back.color = Color("061e18")
	_back.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_back)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.add_theme_color_override("font_color", GOLD)
	_title.add_theme_font_size_override("font_size", 60)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.add_child(_title)
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.clip_contents = true
	_picture.draw.connect(_paint_picture)
	_back.add_child(_picture)
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.clip_contents = true
	_body.draw.connect(_paint_rows)
	_back.add_child(_body)
	_close_button.text = "닫기  (J)"
	_close_button.focus_mode = Control.FOCUS_NONE
	_close_button.add_theme_font_size_override("font_size", 46)
	for state in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("b63229")
		if state == "hover":
			style.bg_color = Color("d44232")
		elif state == "pressed":
			style.bg_color = Color("8d211b")
		style.set_corner_radius_all(26)
		style.border_color = GOLD
		style.set_border_width_all(4)
		_close_button.add_theme_stylebox_override(state, style)
	_close_button.pressed.connect(close_pressed.emit)
	_back.add_child(_close_button)


func fit_screen(screen: Vector2) -> void:
	_screen = screen
	if is_open:
		_layout()


## 그림이 있으면 그림 칸의 왼쪽 위가 (0, 0)이에요. 받은 네모 안에만 그려요.
func open(title: String, lines: Array[String], draw_picture := Callable()) -> void:
	_title.text = title
	_draw_picture = draw_picture
	for row in _rows:
		row.free()
	_rows.clear()
	for line in lines:
		var row := Label.new()
		row.text = line
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_font_size_override("font_size", FONT_SIZE)
		row.add_theme_color_override("font_color", Color("f5fffa"))
		_body.add_child(row)
		_rows.append(row)
	is_open = true
	show()
	_layout()


func close() -> void:
	is_open = false
	hide()
	_draw_picture = Callable()


func _input(event: InputEvent) -> void:
	if not is_open or not event is InputEventKey:
		return
	# 닫는 키도 뒤 화면에 다시 가지 않게 먼저 막아요.
	get_viewport().set_input_as_handled()
	if event.pressed and not event.echo and event.keycode in [KEY_J, KEY_ESCAPE]:
		close_pressed.emit()


func _layout() -> void:
	_back.size = _screen
	_title.position = Vector2(MARGIN, 8)
	_title.size = Vector2(_screen.x - 2 * MARGIN, HEADER - 16)
	_close_button.position = Vector2(_screen.x / 2 - 240, _screen.y - FOOTER + 24)
	_close_button.size = Vector2(480, 106)
	var box := Rect2(MARGIN, HEADER, _screen.x - MARGIN * 2, _screen.y - HEADER - FOOTER)
	_picture.visible = _draw_picture.is_valid()
	if _picture.visible:
		var landscape := _screen.x > _screen.y
		_picture.position = box.position
		var axis := Vector2.AXIS_X if landscape else Vector2.AXIS_Y
		var extent := box.size
		extent[axis] = roundf(extent[axis] * (0.34 if landscape else 0.32))
		_picture.size = extent
		_picture.queue_redraw()
		box.position[axis] += extent[axis] + GAP
		box.size[axis] -= extent[axis] + GAP
	_body.position = box.position
	_body.size = box.size
	# 줄이 길어서 두 줄이 되면 그만큼 더 넓은 자리를 줘요.
	var total_height := 0.0
	for row in _rows:
		row.size = Vector2(box.size.x - NUMBER_WIDTH - GAP, 0)
		total_height += row.get_minimum_size().y
	var extra := maxf(12, (box.size.y - total_height) / maxi(1, _rows.size()))
	var y := 0.0
	for row in _rows:
		row.position = Vector2(NUMBER_WIDTH, y)
		row.size.y = row.get_minimum_size().y + extra
		y += row.size.y
	_body.queue_redraw()


## 글씨를 작게 만드는 대신, 넘치면 게임이 말을 줄일 수 있도록 알려 줘요.
func text_fits() -> bool:
	if _title.size.x > _screen.x - 2 * MARGIN or _title.size.y > HEADER - 16:
		return false
	return _rows.is_empty() or _rows[-1].get_rect().end.y <= _body.size.y + 0.01


func _paint_picture() -> void:
	if _draw_picture.is_valid():
		_draw_picture.call(_picture, Rect2(Vector2.ZERO, _picture.size))


func _paint_rows() -> void:
	var font := ThemeDB.fallback_font
	for i in _rows.size():
		var box := _rows[i].get_rect()
		var strip := Rect2(0, box.position.y, _body.size.x, box.size.y)
		_body.draw_rect(strip, Color("103c33") if i % 2 == 0 else Color("0b3029"))
		var y := box.get_center().y + (font.get_ascent(FONT_SIZE) - font.get_descent(FONT_SIZE)) / 2
		_body.draw_string(font, Vector2(0, y), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, NUMBER_WIDTH, FONT_SIZE, GOLD)
