class_name HandGuide
extends CanvasLayer
## "족보 보기" 화면이에요. 센 순서대로 위에서 아래로 족보표를 보여 줘요.
##
## 모니터(세로/가로)와 터치 창에 하나씩 둬요. 쓰는 법:
##   guide.fit_screen(Vector2(1080, 1920))   # 화면 크기 알려 주기
##   guide.open(rules)                       # 열기 (닫기 버튼을 누르면 closed 방송)
##   guide.close()
## 족보표 내용은 static 함수 ranking() 이 만들어요. (자동 테스트도 이걸 봐요)

## 닫기 버튼을 눌렀어요
signal close_pressed

const GOLD := Color(1, 0.85, 0.4)
const CARD_RATIO := 140.0 / 220.0

var SCREEN := Vector2(1080, 1920)
var is_open := false

var _dim := ColorRect.new()
var _root := Control.new()
var _close_button := Button.new()
var _rules: HouseRules = HouseRules.new()


func _ready() -> void:
	layer = 30
	visible = false
	_dim.color = Color(0.02, 0.06, 0.04, 1.0)  # 뒤 화면이 비치지 않게 꽉 채워요
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP  # 뒤의 버튼이 눌리지 않게 막아요
	add_child(_dim)
	add_child(_root)
	_close_button.text = "닫기  (J)"
	_close_button.focus_mode = Control.FOCUS_NONE
	_close_button.pressed.connect(func(): close_pressed.emit())
	_style_button(_close_button)
	add_child(_close_button)


func fit_screen(screen: Vector2) -> void:
	SCREEN = screen
	if is_open:
		_build()


func open(rules: HouseRules = null) -> void:
	_rules = rules if rules != null else HouseRules.new()
	is_open = true
	visible = true
	_build()


func close() -> void:
	is_open = false
	visible = false


# ================== 족보표 내용 (화면과 상관없는 계산) ==================

## 카드 그림 경로. month 월의 첫째 장(_1: 광/열끗 자리) 또는 둘째 장(_2: 보통 패)
static func image_of(month: int, first := false) -> String:
	return CardData.IMAGE_DIR + "%02d_%d.png" % [month, 1 if first else 2]


## 센 순서대로 족보 줄들. 줄 = {"name": 이름, "cards": [그림 경로 2개], "desc": 한 줄 설명, "group": 묶음 이름}
## 광땡, 땡, 갑오 ~ 한 끗, 망통만 보여 줘요. (알리 같은 중간 족보와 특별 규칙은 게임에는 있지만 표에는 안 넣어요)
static func ranking(rules: HouseRules = null) -> Array:
	if rules == null:
		rules = HouseRules.new()
	var eighteen := "1월 광 + 8월 광. " + ("일삼광땡보다 세요" if rules.eighteen_beats_thirteen else "일삼광땡과 같은 순위예요")
	return [
		_row("삼팔광땡", [image_of(3, true), image_of(8, true)], "3월 광 + 8월 광. 제일 센 패예요", "광땡"),
		_row("일팔광땡", [image_of(1, true), image_of(8, true)], eighteen, "광땡"),
		_row("일삼광땡", [image_of(1, true), image_of(3, true)], "1월 광 + 3월 광", "광땡"),
		_row("장땡", [image_of(10, true), image_of(10)], "10월 두 장. 땡 중에 제일 세요", "땡"),
		_row("구땡 ~ 삥땡", [image_of(9, true), image_of(9)], "같은 달 두 장. 숫자가 클수록 세요", "땡"),
		_row("갑오", [image_of(4), image_of(5)], "두 달을 더한 끝자리가 9. 끗 중에 제일 세요", "끗"),
		_row("여덟 끗 ~ 한 끗", [image_of(2, true), image_of(3)], "더한 끝자리. 클수록 세요 (2+3 = 다섯 끗)", "끗"),
		_row("망통", [image_of(2, true), image_of(8)], "더한 끝자리가 0. 제일 약해요 (예: 2+8)", "끗"),
	]


static func _row(row_name: String, cards: Array, desc: String, group: String) -> Dictionary:
	return {"name": row_name, "cards": cards, "desc": desc, "group": group}


# ================== 화면 그리기 ==================

func _build() -> void:
	for child in _root.get_children():
		child.queue_free()
		_root.remove_child(child)
	_dim.position = Vector2.ZERO
	_dim.size = SCREEN
	var landscape := SCREEN.x > SCREEN.y
	var rows := ranking(_rules)

	var title := _label("📖 족보 보기", 64 if landscape else 60, GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_put(title, Rect2(0, 14, SCREEN.x, 80))
	var sub := _label("센 순서대로 위에서 아래로예요", 28, Color(0.8, 0.92, 0.85))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_put(sub, Rect2(0, 92 if landscape else 96, SCREEN.x, 40))

	var top := 138.0
	var bottom_gap := 120.0 if landscape else 140.0
	# 족보 줄을 남는 높이에 맞춰 놓아요. 가로 화면은 이름과 설명을 한 줄에 나란히.
	var width := 1300.0 if landscape else SCREEN.x - 80
	var left := (SCREEN.x - width) / 2.0
	var row_h := minf((SCREEN.y - top - bottom_gap - 44.0) / float(rows.size()), 120.0 if landscape else 150.0)
	_add_section("센 순서", Vector2(left, top), width)
	for i in range(rows.size()):
		_add_row(rows[i], Rect2(left, top + 44 + i * row_h, width, row_h - 4), 34, 26, i, landscape)
	# 닫기 버튼: 아래 가운데에 크게 (터치로 누를 수 있게)
	var bw := 420.0
	var bh := 84.0 if landscape else 96.0
	_close_button.position = Vector2((SCREEN.x - bw) / 2.0, SCREEN.y - bh - 18.0)
	_close_button.size = Vector2(bw, bh)
	_close_button.add_theme_font_size_override("font_size", 40)


func _add_section(text: String, pos: Vector2, width: float) -> void:
	var label := _label("■ " + text, 32, GOLD)
	_put(label, Rect2(pos.x, pos.y, width, 40))
	var line := ColorRect.new()
	line.color = Color(1, 0.85, 0.4, 0.5)
	_put(line, Rect2(pos.x, pos.y + 40, width, 2))


## 족보표 한 줄: [패 2장] 이름 + 설명
## inline = true 면 이름과 설명을 한 줄에 나란히 (가로 화면), false 면 위아래 두 줄 (세로 화면)
func _add_row(row: Dictionary, rect: Rect2, name_size: int, desc_size: int, index: int, inline := false) -> void:
	var back := ColorRect.new()
	back.color = Color(1, 1, 1, 0.05) if index % 2 == 0 else Color(1, 1, 1, 0.0)
	_put(back, rect)
	var card_h := rect.size.y - 8.0
	var x := rect.position.x + 8.0
	for path in row["cards"]:
		_put(_card_image(path), Rect2(x, rect.position.y + 4.0, card_h * CARD_RATIO, card_h))
		x += card_h * CARD_RATIO + 6.0
	x += 14.0
	var name_w := rect.position.x + rect.size.x - x
	var tier_color := _group_color(row["group"])
	if inline:
		var inline_name := _label(row["name"], name_size, tier_color)
		_put(inline_name, Rect2(x, rect.position.y, 340, rect.size.y))
		var inline_desc := _label(row["desc"], desc_size, Color(0.92, 0.97, 0.94))
		_put(inline_desc, Rect2(x + 350, rect.position.y, name_w - 350, rect.size.y))
		return
	# 세로 화면: 이름과 설명을 위아래 두 줄로
	var name_label := _label(row["name"], name_size, tier_color)
	_put(name_label, Rect2(x, rect.position.y, name_w, rect.size.y * 0.5))
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	var desc_label := _label(row["desc"], desc_size, Color(0.92, 0.97, 0.94))
	desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_put(desc_label, Rect2(x, rect.position.y + rect.size.y * 0.5, name_w, rect.size.y * 0.5))


func _card_image(path: String) -> TextureRect:
	var img := TextureRect.new()
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE  # 크기를 먼저 정해 두어야 그림이 커지지 않아요
	img.stretch_mode = TextureRect.STRETCH_SCALE
	if ResourceLoader.exists(path):
		img.texture = load(path)
	Card.add_gwang_mark(img, path)
	return img


static func _group_color(group: String) -> Color:
	match group:
		"광땡":
			return Color(1, 0.88, 0.35)
		"땡":
			return Color(1, 0.62, 0.4)
		_:
			return Color(0.85, 0.95, 0.88)


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("outline_size", 5)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _put(control: Control, rect: Rect2) -> void:
	control.position = rect.position
	control.size = rect.size
	if control.get_parent() == null:
		_root.add_child(control)


func _style_button(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.75, 0.2, 0.15)
		if state == "hover":
			style.bg_color = style.bg_color.lightened(0.15)
		elif state == "pressed":
			style.bg_color = style.bg_color.lightened(0.3)
		style.border_color = GOLD
		style.set_border_width_all(4)
		style.set_corner_radius_all(28)
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", Color(1, 0.97, 0.88))
