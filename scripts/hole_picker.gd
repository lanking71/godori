class_name HolePicker
extends Control
## "몇 홀을 할까요?" 화면이에요. (캐릭터를 다 고르고 "시작!"을 누르면 나와요)
## 9홀 / 18홀 카드를 누르면 바로 시작해요. 크기는 인원 고르기 화면과 같은 1000 × 877 이에요.

## 홀 수를 골랐어요 (9 또는 18)
signal chosen(holes: int)
## "뒤로" : 캐릭터 확인 화면으로
signal back
## "처음으로" : 인원 고르기로
signal cancelled

const PANEL_SIZE := Vector2(1000, 877)
const GOLD := Color(1, 0.85, 0.4)
const POP_TIME := 0.11
const NOTES := {
	9: "짧게 9홀",
	18: "길게 18홀\n(전반 9 + 후반 9)",
}
const COLORS := {9: Color(0.1, 0.45, 0.3), 18: Color(0.12, 0.35, 0.6)}

var sounds: SoundBoard

var _busy := false
var _cards: Dictionary = {}  # 홀 수 → Button
var _faces: HBoxContainer
var _last_tag: Label


func _ready() -> void:
	custom_minimum_size = PANEL_SIZE
	size = PANEL_SIZE
	_build()


## 화면을 열어요. ids = 고른 캐릭터들(위에 작게 보여 줘요), last_holes = 지난번 홀 수 (0이면 없음)
func open(ids: Array, last_holes := 0) -> void:
	_busy = false
	visible = true
	for child in _faces.get_children():
		_faces.remove_child(child)
		child.queue_free()
	for id in ids:
		var face := TextureRect.new()
		face.texture = Characters.texture_of(str(id))
		face.custom_minimum_size = Vector2(84, 84)
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_faces.add_child(face)
	_last_tag.visible = last_holes in Tournament.OPTIONS
	if _last_tag.visible:
		var card: Button = _cards[last_holes]
		_last_tag.position = card.position + Vector2(0, -44)
		_last_tag.size = Vector2(card.size.x, 40)


func pick(holes: int) -> void:
	if _busy or not _cards.has(holes):
		return
	_busy = true
	_play("flip", 1.25)
	var card: Button = _cards[holes]
	card.pivot_offset = card.size / 2.0
	var tween := create_tween()
	tween.tween_property(card, "scale", Vector2.ONE * 1.1, POP_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(card, "scale", Vector2.ONE, POP_TIME).set_trans(Tween.TRANS_SINE)
	await tween.finished
	_play("turn")
	_busy = false
	chosen.emit(holes)


func _play(sound_name: String, pitch := 1.0) -> void:
	if sounds != null:
		sounds.play(sound_name, pitch)


func _build() -> void:
	var header := _label("몇 홀을 할까요?", 64, Rect2(0, 0, 1000, 110), GOLD)
	add_child(header)
	_faces = HBoxContainer.new()
	_faces.alignment = BoxContainer.ALIGNMENT_CENTER
	_faces.add_theme_constant_override("separation", 12)
	_faces.position = Vector2(0, 120)
	_faces.size = Vector2(1000, 90)
	add_child(_faces)

	var x := 70.0
	for holes in Tournament.OPTIONS:
		var card := Button.new()
		card.position = Vector2(x, 290)
		card.size = Vector2(410, 360)
		card.focus_mode = Control.FOCUS_NONE
		_style(card, COLORS[holes], GOLD, 6)
		card.add_child(_label("%d홀" % holes, 120, Rect2(0, 40, 410, 170), Color.WHITE))
		card.add_child(_label(NOTES[holes], 34, Rect2(0, 215, 410, 120), Color(0.9, 1, 0.92)))
		card.pressed.connect(pick.bind(holes))
		add_child(card)
		_cards[holes] = card
		x += 410.0 + 40.0

	_last_tag = _label("지난번에 했어요", 28, Rect2(), Color(1, 0.8, 0.5))
	_last_tag.visible = false
	add_child(_last_tag)

	var back_button := _button("← 뒤로", Rect2(10, 802, 290, 72), Color(0.25, 0.3, 0.45))
	back_button.pressed.connect(func():
		_play("flip", 0.8)
		back.emit())
	add_child(back_button)
	var home_button := _button("처음으로", Rect2(720, 802, 270, 72), Color(0.3, 0.3, 0.32))
	home_button.pressed.connect(func():
		_play("flip", 0.8)
		cancelled.emit())
	add_child(home_button)


func _label(text: String, font_size: int, rect: Rect2, color: Color) -> Label:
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


func _button(text: String, rect: Rect2, bg: Color) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 30)
	_style(button, bg, GOLD, 4)
	button.position = rect.position
	button.size = rect.size
	return button


func _style(button: Button, bg: Color, border: Color, border_width: int) -> void:
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = bg.lightened(0.12) if state == "hover" else (bg.lightened(0.25) if state == "pressed" else bg)
		style.border_color = border
		style.set_border_width_all(border_width)
		style.set_corner_radius_all(30)
		style.shadow_color = Color(0, 0, 0, 0.5)
		style.shadow_size = 8
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", Color(1, 0.97, 0.88))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_constant_override("outline_size", 6)
	button.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
