class_name MatView
extends Node2D
## 1번 매트 화면 바탕을 그려요: 공을 놓는 출발 원(로고 그림).
## 프로젝터 빛이 매트를 너무 밝히지 않도록 나머지는 검은색이에요.
## 매트 네 꼭짓점에 작은 십자를 그려요. (홀컵 동그라미와 테두리 선은 그리지 않아요)

var mapping: MatMapping
## 패가 닿는 홀컵 id 목록 (Deck 이 알려줘요)
var touched_holes: Array = []
## 마지막으로 공이 멈춘 자리 (엔진이 알려준 곳). 진짜 공 위에 그려지는지 보면 맞추기가 맞는지 알 수 있어요.
var stop_point := Vector2(-1, -1)
var stop_text := ""
## 지금 차례인 캐릭터의 색을 아주 살짝 바닥에 깔아요 (글자 없이 색만). 검정 = 안 깔아요.
var turn_color := Color.BLACK


## 멈춤 표시는 패 위에 보여야 해서 따로 위층(z_index)에 그려요.
var _stop_layer := Node2D.new()
## 짧은 안내 글씨 (show_notice)
var _notice: Label
var _notice_tween: Tween
## K 키: 볼트래커 매트 맞추기용 모서리 표시 (매트 네 모서리에 밝은 ㄱ자 + 번호)
var show_corner_marks := false
## 출발 원 안에 그리는 그림
const START_LOGO := "res://assets/ui/start_logo.png"
var _logo: Texture2D
## 그림에서 여백을 뺀 동그라미 부분 (0~1). 이 부분이 출발 원에 꽉 차요.
var _logo_uv := Rect2(0, 0, 1, 1)
const CORNER_NAMES := ["1 왼쪽 위", "2 오른쪽 위", "3 오른쪽 아래", "4 왼쪽 아래"]


func toggle_corner_marks() -> bool:
	show_corner_marks = not show_corner_marks
	_stop_layer.queue_redraw()
	return show_corner_marks


func _ready() -> void:
	_stop_layer.z_index = 15
	_stop_layer.draw.connect(_draw_stop)
	add_child(_stop_layer)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # 로고를 작게 그려도 매끈하게
	if ResourceLoader.exists(START_LOGO):
		_logo = load(START_LOGO)
		_logo_uv = content_uv(_logo.get_image())


## 그림에서 흰색(또는 투명)이 아닌 부분을 0~1 좌표로 찾아요.
static func content_uv(image: Image) -> Rect2:
	if image.is_compressed():
		image.decompress()
	var size := image.get_size()
	if image.detect_alpha() != Image.ALPHA_NONE:
		# 바탕이 투명한 그림: 보이는 부분 전체가 동그라미예요 (흰 글자·테두리도 포함)
		var used := image.get_used_rect()
		if used.size != Vector2i.ZERO:
			return Rect2(Vector2(used.position) / Vector2(size), Vector2(used.size) / Vector2(size))
	var low := size
	var high := Vector2i.ZERO
	for y in range(size.y):
		for x in range(size.x):
			var c := image.get_pixel(x, y)
			if c.a > 0.5 and c.get_luminance() < 0.9:
				low = Vector2i(mini(low.x, x), mini(low.y, y))
				high = Vector2i(maxi(high.x, x + 1), maxi(high.y, y + 1))
	if high.x <= low.x or high.y <= low.y:
		return Rect2(0, 0, 1, 1)
	return Rect2(Vector2(low) / Vector2(size), Vector2(high - low) / Vector2(size))


## 출발 원: 매트 mm 위의 동그라미를 그대로 옮겨 그려서, 프로젝터가 기울어져도 매트에서는 동그랗게 보여요.
func _draw_start_circle() -> void:
	if _logo == null:
		return
	var circle := mapping.start_circle()
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in range(96):
		var dir := Vector2.from_angle(TAU * i / 96.0)
		points.append(mapping.mm_to_pixel(Vector2(circle.x, circle.y) + dir * circle.z))
		uvs.append(_logo_uv.get_center() + dir * _logo_uv.size / 2.0)
	draw_colored_polygon(points, Color.WHITE, uvs, _logo)


func show_stop(point: Vector2, text: String) -> void:
	stop_point = point
	stop_text = text
	_stop_layer.queue_redraw()


## 차례 색을 바꿔요. 대표 색을 많이 어둡게 해서 눈부시지 않게 깔아요.
func set_turn_color(color: Color) -> void:
	turn_color = Color.BLACK if color == Color.BLACK else Color(color.r * 0.16, color.g * 0.16, color.b * 0.16)
	queue_redraw()


## 매트 화면 아래쪽에 짧은 안내 글씨를 2초 동안 보여요. (예: "모든 게임에 같이 저장했어요")
func show_notice(text: String, seconds := 2.0) -> void:
	if _notice_tween != null:
		_notice_tween.kill()
	if _notice == null:
		_notice = Label.new()
		_notice.z_index = 20
		_notice.add_theme_font_size_override("font_size", 56)
		_notice.add_theme_color_override("font_color", Color(1, 0.9, 0.5))
		_notice.add_theme_color_override("font_outline_color", Color.BLACK)
		_notice.add_theme_constant_override("outline_size", 12)
		_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(_notice)
	var picture := mapping.picture_size if mapping != null else Vector2(1920, 1080)
	_notice.text = text
	_notice.size = Vector2(picture.x, 90)
	_notice.position = Vector2(0, picture.y * 0.82)
	_notice.modulate.a = 1.0
	_notice.visible = true
	_notice_tween = create_tween()
	_notice_tween.tween_interval(seconds)
	_notice_tween.tween_callback(func(): _notice.visible = false)


func clear_stop() -> void:
	stop_point = Vector2(-1, -1)
	_stop_layer.queue_redraw()


func _draw_stop() -> void:
	if show_corner_marks and mapping != null:
		_draw_corner_marks()
	# 마지막 멈춤 자리(흰 동그라미 + 십자 + mm): 게임 중에는 안 보이고, K 로 맞추기를 확인할 때만 보여요
	if show_corner_marks and stop_point.x >= 0:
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
	draw_rect(Rect2(Vector2.ZERO, mapping.picture_size if mapping else Vector2(1920, 1080)), turn_color)
	if mapping == null:
		return
	# 매트 네 꼭짓점만 작은 십자로 (볼트래커 맞추기용). 테두리 선은 그리지 않아요.
	for p in mapping.corners:
		draw_line(p - Vector2(24, 0), p + Vector2(24, 0), Color(1, 1, 1, 0.8), 3.0)
		draw_line(p - Vector2(0, 24), p + Vector2(0, 24), Color(1, 1, 1, 0.8), 3.0)
		draw_circle(p, 4, Color.RED)
	_draw_start_circle()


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
