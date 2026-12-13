class_name CharacterPicker
extends Control
## 캐릭터 고르기 화면이에요. (시작 화면에서 인원을 고른 다음에 나와요)
##
## 순서: 1번 자리부터 차례로 카드를 눌러요 → 모두 고르면 나란히 보여 주고 "시작!"
## 크기는 인원 고르기 화면(Panel)과 같은 1000 × 877 이라서, 가로·세로 화면 모두 같은 자리에 놓여요.
##
## 이 화면은 "누가 어떤 캐릭터인지" 만 정해서 알려 줘요. (finished 방송)
## 게임 이름 바꾸기 등은 다른 곳에서 해요.

## "시작!" 을 눌렀어요. ids = 1번 자리부터 캐릭터 id 목록,
## used_last = "지난번 캐릭터 그대로" 로 정한 것인지 (그러면 홀 수도 지난번 그대로 써요)
signal finished(ids: Array, used_last: bool)
## "처음으로" 를 눌렀어요 (인원 다시 고르기)
signal cancelled

const PANEL_SIZE := Vector2(1000, 877)
const GOLD := Color(1, 0.85, 0.4)
const CARD_SIZE := Vector2(215, 270)
const CARD_GAP := 25.0
## 고르는 순간 카드가 커졌다 작아지는 시간 (초)
const POP_TIME := 0.11

## 효과음 (main 이 넣어 줘요. 없으면 조용해요)
var sounds: SoundBoard

var _count := 1
## 지금까지 고른 캐릭터 id (1번 자리부터)
var _picks: Array[String] = []
## "지난번 캐릭터 그대로" 에 쓸 지난 선택
var _last: Array[String] = []
var _busy := false  # 카드가 통통 튀는 동안은 다른 카드를 못 눌러요
## 지난번 홀 수 (9 / 18, 없으면 0). "지난번 그대로" 로 정했을 때 확인 화면에 보여 줘요.
var _last_holes := 0
var _used_last := false
var _holes_note: Label

var _header: Label
var _pick_box: Control
var _confirm_box: Control
var _cards: Dictionary = {}  # id → Button
var _strip: HBoxContainer
var _undo_button: Button
var _last_button: Button
var _back_button: Button
var _start_button: Button
var _confirm_row: HBoxContainer


func _ready() -> void:
	custom_minimum_size = PANEL_SIZE
	size = PANEL_SIZE
	_build()


## 화면을 열어요. count = 인원, last = 지난번에 고른 캐릭터 id 목록 (없으면 빈 목록)
func open(count: int, last: Array = [], last_holes := 0) -> void:
	_count = clampi(count, GameManager.MIN_PLAYERS, GameManager.MAX_PLAYERS)
	_last_holes = last_holes
	_used_last = false
	_picks.clear()
	_last.clear()
	for id in last:
		_last.append(str(id))
	_busy = false
	visible = true
	_refresh()


## 지난번과 인원이 같고 캐릭터도 모두 있을 때만 "지난번 그대로" 를 보여 줘요.
func has_usable_last() -> bool:
	if _last.size() != _count:
		return false
	var seen: Array[String] = []
	for id in _last:
		if Characters.get_by_id(id).is_empty() or id in seen:
			return false
		seen.append(id)
	return true


func is_complete() -> bool:
	return _picks.size() >= _count


## 키보드용: 되돌리기 / 시작
func undo() -> void:
	if _busy or _picks.is_empty():
		return
	_picks.pop_back()
	_used_last = false
	_play("flip", 0.8)
	_refresh()


func start() -> void:
	if _busy or not is_complete():
		return
	_play("turn")
	finished.emit(_picks.duplicate(), _used_last)


## 카드를 눌렀어요: 살짝 커졌다 작아진 뒤 그 자리에 정해져요.
func pick(id: String) -> void:
	if _busy or is_complete() or id in _picks or not _cards.has(id):
		return
	_busy = true
	_play("flip", 1.25)
	var card: Button = _cards[id]
	card.pivot_offset = card.size / 2.0
	var tween := create_tween()
	tween.tween_property(card, "scale", Vector2.ONE * 1.18, POP_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(card, "scale", Vector2.ONE, POP_TIME).set_trans(Tween.TRANS_SINE)
	await tween.finished
	_picks.append(id)
	_used_last = false
	_busy = false
	_refresh()


func _use_last() -> void:
	if _busy or not has_usable_last():
		return
	_picks.clear()
	for id in _last:
		_picks.append(id)
	_used_last = true
	_play("deal")
	_refresh()


func _play(sound_name: String, pitch := 1.0) -> void:
	if sounds != null:
		sounds.play(sound_name, pitch)


# ---------- 화면 만들기 ----------

func _build() -> void:
	_header = _make_label("", 50, Rect2(0, 0, 1000, 120), GOLD)
	_header.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_header)

	# 고르는 화면: 남자 줄(위) / 여자 줄(아래) / 정한 순서
	_pick_box = Control.new()
	_pick_box.size = PANEL_SIZE
	add_child(_pick_box)
	_add_row(Characters.males(), 125.0)
	_add_row(Characters.females(), 410.0)
	_strip = HBoxContainer.new()
	_strip.alignment = BoxContainer.ALIGNMENT_CENTER
	_strip.add_theme_constant_override("separation", 14)
	_strip.position = Vector2(0, 695)
	_strip.size = Vector2(1000, 95)
	_pick_box.add_child(_strip)

	# 다 고른 뒤 화면: 나란히 보여 주고 시작
	_confirm_box = Control.new()
	_confirm_box.size = PANEL_SIZE
	add_child(_confirm_box)
	_confirm_row = HBoxContainer.new()
	_confirm_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_confirm_row.add_theme_constant_override("separation", 18)
	_confirm_row.position = Vector2(0, 125)
	_confirm_row.size = Vector2(1000, 400)
	_confirm_box.add_child(_confirm_row)
	_holes_note = _make_label("", 32, Rect2(0, 525, 1000, 44), Color(1, 0.8, 0.5))
	_confirm_box.add_child(_holes_note)
	_start_button = _make_button("시작!", 84, Color(0.12, 0.5, 0.25), Rect2(250, 580, 500, 190))
	_start_button.pressed.connect(start)
	_confirm_box.add_child(_start_button)

	# 맨 아래 줄: 되돌리기 / 지난번 그대로 / 처음으로
	_undo_button = _make_button("↶ 되돌리기", 30, Color(0.25, 0.3, 0.45), Rect2(10, 802, 290, 72))
	_undo_button.pressed.connect(undo)
	add_child(_undo_button)
	_last_button = _make_button("지난번 캐릭터 그대로", 30, Color(0.55, 0.3, 0.15), Rect2(320, 802, 380, 72))
	_last_button.pressed.connect(_use_last)
	add_child(_last_button)
	_back_button = _make_button("처음으로", 30, Color(0.3, 0.3, 0.32), Rect2(720, 802, 270, 72))
	_back_button.pressed.connect(func():
		_play("flip", 0.8)
		cancelled.emit())
	add_child(_back_button)


## 카드 4장을 가운데 정렬로 한 줄 놓아요.
func _add_row(list: Array[Dictionary], y: float) -> void:
	var total := list.size() * CARD_SIZE.x + (list.size() - 1) * CARD_GAP
	var x := (PANEL_SIZE.x - total) / 2.0
	for c in list:
		var card := _make_card(c)
		card.position = Vector2(x, y)
		_pick_box.add_child(card)
		_cards[c["id"]] = card
		x += CARD_SIZE.x + CARD_GAP


## 얼굴 그림 + 이름이 있는 카드 버튼
func _make_card(c: Dictionary) -> Button:
	var button := Button.new()
	button.size = CARD_SIZE
	button.focus_mode = Control.FOCUS_NONE
	var bg := Color(0.13, 0.2, 0.4) if not c["female"] else Color(0.4, 0.16, 0.3)
	_style(button, bg, c["color"], 6)
	var face := TextureRect.new()
	face.texture = Characters.texture_of(c["id"])
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.position = Vector2(20, 16)
	face.size = Vector2(175, 175)
	button.add_child(face)
	var label := _make_label(c["name"], 46, Rect2(0, 198, CARD_SIZE.x, 60), Color.WHITE)
	button.add_child(label)
	button.pressed.connect(pick.bind(c["id"]))
	return button


func _make_label(text: String, font_size: int, rect: Rect2, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("outline_size", 8)
	label.add_theme_color_override("font_outline_color", Color(0.15, 0.08, 0, 0.8))
	label.position = rect.position
	label.size = rect.size
	return label


func _make_button(text: String, font_size: int, bg: Color, rect: Rect2) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", font_size)
	_style(button, bg, GOLD, 4)
	button.position = rect.position
	button.size = rect.size
	return button


## 버튼 모양: 둥근 모서리 + 테두리. 못 누르는 버튼(disabled)은 흐리게.
func _style(button: Button, bg: Color, border: Color, border_width: int) -> void:
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = bg.lightened(0.12) if state == "hover" else (bg.lightened(0.25) if state == "pressed" else bg)
		style.border_color = border
		style.set_border_width_all(border_width)
		style.set_corner_radius_all(26)
		style.shadow_color = Color(0, 0, 0, 0.5)
		style.shadow_size = 8
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", Color(1, 0.97, 0.88))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.5))
	button.add_theme_constant_override("outline_size", 6)
	button.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))


# ---------- 화면 바꾸기 ----------

func _refresh() -> void:
	var done := is_complete()
	_pick_box.visible = not done
	_confirm_box.visible = done
	_undo_button.disabled = _picks.is_empty()
	_last_button.visible = _picks.is_empty() and has_usable_last()
	if done:
		_header.text = "모두 정했어요! 이대로 시작할까요?"
		_holes_note.text = "지난번처럼 %d홀로 시작해요" % _last_holes if _used_last and _last_holes in Tournament.OPTIONS else ""
		_fill_confirm()
		return
	_header.text = "%d번 플레이어, 캐릭터를 골라 주세요!" % (_picks.size() + 1)
	for id in _cards:
		var card: Button = _cards[id]
		var taken: bool = id in _picks
		card.disabled = taken  # 이미 고른 캐릭터는 못 눌러요
		card.modulate = Color(1, 1, 1, 0.3) if taken else Color.WHITE
	_fill_strip()


## 정한 순서 줄: 고른 자리는 얼굴, 아직인 자리는 번호
func _fill_strip() -> void:
	_clear(_strip)
	for i in range(_count):
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(90, 90)
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(18)
		style.set_border_width_all(4 if i == _picks.size() else 2)
		style.border_color = GOLD if i == _picks.size() else Color(1, 1, 1, 0.3)
		style.bg_color = Color(0, 0, 0, 0.35)
		slot.add_theme_stylebox_override("panel", style)
		_strip.add_child(slot)
		if i < _picks.size():
			var face := TextureRect.new()
			face.texture = Characters.texture_of(_picks[i])
			face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			slot.add_child(face)
		else:
			var num := _make_label("%d번" % (i + 1), 28, Rect2(), Color(1, 1, 1, 0.55))
			num.size_flags_vertical = Control.SIZE_EXPAND_FILL
			slot.add_child(num)


## 다 고른 뒤: 1번 자리부터 나란히 (번호 · 얼굴 · 이름)
func _fill_confirm() -> void:
	_clear(_confirm_row)
	var card_w := minf(230.0, (PANEL_SIZE.x - 18.0 * (_count - 1)) / _count)
	for i in range(_count):
		var id := _picks[i]
		var box := VBoxContainer.new()
		box.custom_minimum_size = Vector2(card_w, 0)
		box.add_theme_constant_override("separation", 6)
		_confirm_row.add_child(box)
		box.add_child(_flow_label("%d번 플레이어" % (i + 1), 30, Color(0.85, 0.95, 0.85)))
		var frame := PanelContainer.new()
		frame.custom_minimum_size = Vector2(card_w, card_w)
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.1, 0.14, 0.12, 0.9)
		style.border_color = Characters.color_of(id)
		style.set_border_width_all(6)
		style.set_corner_radius_all(30)
		frame.add_theme_stylebox_override("panel", style)
		var face := TextureRect.new()
		face.texture = Characters.texture_of(id)
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		frame.add_child(face)
		box.add_child(frame)
		box.add_child(_flow_label(Characters.name_of(id), 48, Color.WHITE))


func _flow_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("outline_size", 8)
	label.add_theme_color_override("font_outline_color", Color(0.15, 0.08, 0, 0.8))
	return label


func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()
