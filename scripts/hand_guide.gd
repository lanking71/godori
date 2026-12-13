class_name HandGuide
extends CanvasLayer
## "족보 보기" 화면이에요. 센 순서대로 위에서 아래로 족보표를 보여 주고,
## 특별 규칙(땡잡이, 암행어사, 구사, 멍텅구리구사)은 따로 칸을 만들어요.
## 지금 게임의 규칙(HouseRules)에 맞게 보여 줘요. 꺼진 규칙은 "이 게임에선 안 씀".
##
## 모니터(세로/가로)와 터치 창에 하나씩 둬요. 쓰는 법:
##   guide.fit_screen(Vector2(1080, 1920))   # 화면 크기 알려 주기
##   guide.open(rules)                       # 열기 (닫기 버튼을 누르면 closed 방송)
##   guide.close()
## 족보표 내용은 static 함수 ranking() / special_rules() 가 만들어요. (자동 테스트도 이걸 봐요)

## 닫기 버튼을 눌렀어요
signal close_pressed

const GOLD := Color(1, 0.85, 0.4)
const CARD_RATIO := 140.0 / 220.0
const OFF_TEXT := "이 게임에선 안 씀"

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
static func ranking(rules: HouseRules = null) -> Array:
	if rules == null:
		rules = HouseRules.new()
	var eighteen := "1월 광 + 8월 광. " + ("13광땡보다 세요" if rules.eighteen_beats_thirteen else "13광땡과 같은 순위예요")
	return [
		_row("38광땡", [image_of(3, true), image_of(8, true)], "3월 광 + 8월 광. 제일 센 패예요", "광땡"),
		_row("18광땡", [image_of(1, true), image_of(8, true)], eighteen, "광땡"),
		_row("13광땡", [image_of(1, true), image_of(3, true)], "1월 광 + 3월 광", "광땡"),
		_row("장땡", [image_of(10, true), image_of(10)], "10월 두 장. 땡 중에 제일 세요", "땡"),
		_row("9땡 ~ 1땡", [image_of(9, true), image_of(9)], "같은 달 두 장. 숫자가 클수록 세요", "땡"),
		_row("알리", [image_of(1), image_of(2)], "1월 + 2월", "특수"),
		_row("독사", [image_of(1), image_of(4)], "1월 + 4월", "특수"),
		_row("구삥", [image_of(1), image_of(9)], "1월 + 9월", "특수"),
		_row("장삥", [image_of(1), image_of(10)], "1월 + 10월", "특수"),
		_row("장사", [image_of(10), image_of(4)], "10월 + 4월", "특수"),
		_row("세륙", [image_of(4), image_of(6)], "4월 + 6월", "특수"),
		_row("갑오 (9끗)", [image_of(4), image_of(5)], "두 달을 더한 끝자리가 9. 끗 중에 제일 세요", "끗"),
		_row("8끗 ~ 1끗", [image_of(2, true), image_of(3)], "두 달을 더한 끝자리. 클수록 세요 (예: 2+3 = 5끗)", "끗"),
		_row("망통 (0끗)", [image_of(2, true), image_of(8)], "더한 끝자리가 0. 제일 약해요 (예: 2+8)", "끗"),
	]


## 특별 규칙 줄들. 줄 = {"name", "cards", "desc", "on": 이 게임에서 쓰는지}
## 꺼진 규칙은 desc 대신 "이 게임에선 안 씀" 이 나와요.
static func special_rules(rules: HouseRules = null) -> Array:
	if rules == null:
		rules = HouseRules.new()
	return [
		_special("땡잡이", [image_of(3, true), image_of(7, true)],
			"3월 광 + 7월 열끗. 1땡 ~ 9땡을 잡아요 (장땡은 못 잡아요)", rules.use_ddaeng_jabi),
		_special("암행어사", [image_of(4, true), image_of(7, true)],
			"4월 열끗 + 7월 열끗. 13·18광땡을 잡아요 (38광땡은 못 잡아요)", rules.use_amhaeng_eosa),
		_special("구사", [image_of(4), image_of(9)],
			"4월 + 9월. 다른 사람 제일 센 패가 알리 이하면 다시 해요", rules.use_gusa),
		_special("멍텅구리구사", [image_of(4, true), image_of(9, true)],
			"4월 열끗 + 9월 열끗. 다른 사람 제일 센 패가 9땡 이하면 다시 해요", rules.use_meongteongguri_gusa),
	]


static func _row(row_name: String, cards: Array, desc: String, group: String) -> Dictionary:
	return {"name": row_name, "cards": cards, "desc": desc, "group": group}


static func _special(row_name: String, cards: Array, desc: String, on: bool) -> Dictionary:
	return {"name": row_name, "cards": cards, "desc": desc if on else OFF_TEXT, "on": on}


# ================== 화면 그리기 ==================

func _build() -> void:
	for child in _root.get_children():
		child.queue_free()
		_root.remove_child(child)
	_dim.position = Vector2.ZERO
	_dim.size = SCREEN
	var landscape := SCREEN.x > SCREEN.y
	var rows := ranking(_rules)
	var specials := special_rules(_rules)

	var title := _label("📖 족보 보기", 64 if landscape else 60, GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_put(title, Rect2(0, 14, SCREEN.x, 80))
	var sub := _label("센 순서대로 위에서 아래로예요", 28, Color(0.8, 0.92, 0.85))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_put(sub, Rect2(0, 92 if landscape else 96, SCREEN.x, 40))

	var top := 138.0
	var bottom_gap := 120.0 if landscape else 140.0
	if landscape:
		# 가로: 왼쪽 = 족보표, 오른쪽 = 특별 규칙
		var left_w := 1130.0
		var row_h := (SCREEN.y - top - bottom_gap - 44.0) / float(rows.size())
		_add_section("센 순서", Vector2(40, top), left_w)
		for i in range(rows.size()):
			_add_row(rows[i], Rect2(40, top + 44 + i * row_h, left_w, row_h - 4), 28, 24, i, true)
		var right_x := 40.0 + left_w + 40.0
		var right_w := SCREEN.x - right_x - 40.0
		_add_section("특별 규칙", Vector2(right_x, top), right_w)
		var sp_h := minf(190.0, (SCREEN.y - top - bottom_gap - 44.0) / float(specials.size()))
		for i in range(specials.size()):
			_add_special(specials[i], Rect2(right_x, top + 44 + i * sp_h, right_w, sp_h - 8), 28, 21, true)
	else:
		# 세로: 위 = 족보표, 아래 = 특별 규칙
		var row_h := 78.0
		var sp_h := 112.0
		var y := top
		_add_section("센 순서", Vector2(40, y), SCREEN.x - 80)
		y += 44
		for i in range(rows.size()):
			_add_row(rows[i], Rect2(40, y, SCREEN.x - 80, row_h - 4), 32, 23, i)
			y += row_h
		y += 6
		_add_section("특별 규칙", Vector2(40, y), SCREEN.x - 80)
		y += 44
		for i in range(specials.size()):
			_add_special(specials[i], Rect2(40, y, SCREEN.x - 80, sp_h - 8), 32, 23, false)
			y += sp_h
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
		_put(inline_name, Rect2(x, rect.position.y, 250, rect.size.y))
		var inline_desc := _label(row["desc"], desc_size, Color(0.92, 0.97, 0.94))
		_put(inline_desc, Rect2(x + 260, rect.position.y, name_w - 260, rect.size.y))
		return
	# 세로 화면: 이름과 설명을 위아래 두 줄로
	var name_label := _label(row["name"], name_size, tier_color)
	_put(name_label, Rect2(x, rect.position.y, name_w, rect.size.y * 0.5))
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	var desc_label := _label(row["desc"], desc_size, Color(0.92, 0.97, 0.94))
	desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_put(desc_label, Rect2(x, rect.position.y + rect.size.y * 0.5, name_w, rect.size.y * 0.5))


## 특별 규칙 한 줄: 쓰는 규칙은 밝게, 꺼진 규칙은 어둡게 + "이 게임에선 안 씀"
func _add_special(row: Dictionary, rect: Rect2, name_size: int, desc_size: int, tall: bool) -> void:
	var on: bool = row["on"]
	var back := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.22, 0.17, 0.9) if on else Color(0.1, 0.1, 0.1, 0.8)
	style.border_color = GOLD if on else Color(0.4, 0.4, 0.4)
	style.set_border_width_all(3)
	style.set_corner_radius_all(14)
	back.add_theme_stylebox_override("panel", style)
	_put(back, rect)
	var card_h := minf(rect.size.y - 20.0, 120.0 if tall else 92.0)
	var x := rect.position.x + 14.0
	var y := rect.position.y + (rect.size.y - card_h) / 2.0
	for path in row["cards"]:
		var img := _card_image(path)
		img.modulate = Color.WHITE if on else Color(0.5, 0.5, 0.5)
		_put(img, Rect2(x, y, card_h * CARD_RATIO, card_h))
		x += card_h * CARD_RATIO + 8.0
	x += 10.0
	var text_w := rect.position.x + rect.size.x - x - 12.0
	var name_label := _label(row["name"], name_size, GOLD if on else Color(0.6, 0.6, 0.6))
	_put(name_label, Rect2(x, rect.position.y + 6.0, text_w, name_size + 12.0))
	var desc_label := _label(row["desc"], desc_size, Color(0.92, 0.97, 0.94) if on else Color(0.62, 0.62, 0.62))
	desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_put(desc_label, Rect2(x, rect.position.y + name_size + 16.0, text_w, rect.size.y - name_size - 20.0))


func _card_image(path: String) -> TextureRect:
	var img := TextureRect.new()
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE  # 크기를 먼저 정해 두어야 그림이 커지지 않아요
	img.stretch_mode = TextureRect.STRETCH_SCALE
	if ResourceLoader.exists(path):
		img.texture = load(path)
	return img


static func _group_color(group: String) -> Color:
	match group:
		"광땡":
			return Color(1, 0.88, 0.35)
		"땡":
			return Color(1, 0.62, 0.4)
		"특수":
			return Color(0.6, 0.9, 1)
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
