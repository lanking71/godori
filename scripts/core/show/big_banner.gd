class_name BigBanner
extends CanvasLayer
## 모니터에 크게 뜨는 글자 연출: 통! 하고 커지고, 햇살이 돌고, 뒤가 어두워져요.
## 세로 / 가로 화면 모두 fit(screen) 으로 맞춰요.

const HOLD_SECONDS := 1.0

var label := Label.new()
var sub_label := Label.new()
var _dim := ColorRect.new()
var _rays := Node2D.new()
var _box := Node2D.new()  ## 화면 가운데에서 커지고 작아지는 묶음
var _area: Rect2
var _screen := Vector2(1080, 1920)
var _tween: Tween
var _spin: Tween  ## 햇살 돌리기 (글자 시간이 늘어나지 않게 따로)


func _init() -> void:
	layer = 8  # 설정 메뉴(10)와 버튼(9)보다 아래
	visible = false
	_dim.color = Color(0, 0, 0, 0.6)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)
	add_child(_box)
	_rays.draw.connect(_draw_rays)
	_box.add_child(_rays)
	for item in [label, sub_label]:
		item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.add_theme_color_override("font_outline_color", Color.BLACK)
		_box.add_child(item)
	label.add_theme_constant_override("outline_size", 36)
	sub_label.add_theme_constant_override("outline_size", 20)
	sub_label.add_theme_font_size_override("font_size", 72)
	fit(_screen)


## 화면 크기(세로/가로)에 맞춰요
func fit(screen: Vector2) -> void:
	_screen = screen
	_dim.size = screen
	set_area(Rect2())


## 자리를 비우면 화면 가운데를 써요.
func set_area(area: Rect2) -> void:
	_area = area
	_box.position = area.get_center() if area.has_area() else _screen / 2.0


## dim = 뒤를 어둡게, rays = 햇살
func show_text(text: String, color: Color, sub := "", font_size := 180, dim := false, rays := false) -> void:
	hide_now()
	var lines := text.count("\n") + 1
	var width := _screen.x
	# 글자가 화면보다 넓으면 줄여요
	var longest := 1
	for line in text.split("\n"):
		longest = maxi(longest, line.length())
	font_size = mini(font_size, int(width / (0.62 * longest)))
	var small := 72
	var limited := _area.has_area()
	label.add_theme_constant_override("outline_size", 9 if limited else 36)
	sub_label.add_theme_constant_override("outline_size", 6 if limited else 20)
	if limited:
		# 커지는 동안에도 테두리와 두 줄이 모두 들어가게 해요.
		width = _area.size.x / 1.12 - 20
		var height := _area.size.y / 1.12 - 12
		var font := label.get_theme_font("font")
		var bounds := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, 100)
		var room := height if sub.is_empty() else height * 0.63
		var ratio := minf(width / maxf(1, bounds.x), room / maxf(1, bounds.y))
		font_size = clampi(int(100 * ratio), 1, font_size)
		var sub_width := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x
		small = clampi(int(100 * width / maxf(1, sub_width)), 1, maxi(1, int(height * 0.25)))
	sub_label.add_theme_font_size_override("font_size", small)
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.size = Vector2(width, font_size * 1.4 * lines)
	var extra := small * 1.4 if limited and not sub.is_empty() else 0.0
	label.position = -label.size / 2.0 - Vector2(0, extra / 2)
	sub_label.text = sub
	sub_label.size = Vector2(width, extra if limited else 100)
	sub_label.position = Vector2(-width / 2.0, label.size.y / 2.0 - extra / 2)
	_dim.visible = dim and not limited
	_rays.visible = rays and not limited
	_rays.modulate = color
	_rays.rotation = 0.0
	_rays.queue_redraw()
	visible = true
	_dim.modulate.a = 1.0
	_box.modulate.a = 1.0
	_box.scale = Vector2(0.1, 0.1)
	_box.rotation = 0.0 if limited else -0.25
	if not is_inside_tree():
		return
	_spin = create_tween()
	_spin.tween_property(_rays, "rotation", 1.0, 0.65 + HOLD_SECONDS)
	_tween = create_tween()
	# 통! 하고 커지며 나타나요
	_tween.tween_property(_box, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_box, "rotation", 0.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_box, "scale", Vector2(1.08, 1.08), HOLD_SECONDS / 2.0)
	_tween.tween_property(_box, "scale", Vector2.ONE, HOLD_SECONDS / 2.0)
	_tween.tween_property(_box, "modulate:a", 0.0, 0.25)
	_tween.parallel().tween_property(_dim, "modulate:a", 0.0, 0.25)
	_tween.tween_callback(hide_now)


func hide_now() -> void:
	if _tween:
		_tween.kill()
		_tween = null
	if _spin:
		_spin.kill()
		_spin = null
	visible = false


## 글자 뒤에서 돌아가는 햇살
func _draw_rays() -> void:
	for i in 12:
		var angle := TAU * i / 12.0
		_rays.draw_colored_polygon(PackedVector2Array([Vector2.ZERO,
			Vector2.from_angle(angle - 0.09) * 900.0, Vector2.from_angle(angle + 0.09) * 900.0]), Color(1, 1, 1, 0.2))
