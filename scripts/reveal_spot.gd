class_name RevealSpot
extends Node2D
## 2번 모니터에서 뽑힌 패를 크게 "좌악~" 미끄러져 나오게 보여주는 자리예요.

## 연출이 끝나면 하는 방송
signal reveal_finished

const CARD_SCENE := preload("res://scenes/card.tscn")
## 큰 카드는 매트 카드보다 몇 배 크게 보여줄지
const BIG_SCALE := 2.2
## 미끄러져 들어오는 시간 (초)
const SLIDE_TIME := 0.45

var _current: Card
var _tween: Tween
## 큰 카드 위에 "누구 패인지" 보여 주는 얼굴 + 이름
var _who := VBoxContainer.new()
var _who_face := TextureRect.new()
var _who_name := Label.new()
var _who_tween: Tween
## 가로 화면에서는 선수 카드가 누구 차례인지 알려 줘서 얼굴을 안 그려요
var show_who := true


func _ready() -> void:
	# 큰 카드의 왼쪽에: 위에 얼굴, 아래에 이름
	_who.alignment = BoxContainer.ALIGNMENT_CENTER
	_who.add_theme_constant_override("separation", 6)
	_who.size = Vector2(290, 240)
	_who.position = Vector2(-470, -120)
	_who.pivot_offset = Vector2(145, 120)
	_who_face.custom_minimum_size = Vector2(130, 130)
	_who_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_who_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_who.add_child(_who_face)
	_who_name.add_theme_font_size_override("font_size", 60)
	_who_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_who_name.add_theme_color_override("font_color", Color.WHITE)
	_who_name.add_theme_constant_override("outline_size", 14)
	_who_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_who.add_child(_who_name)
	_who.visible = false
	add_child(_who)


## 카드를 왼쪽 화면 밖에서 가운데로 좌악~ 미끄러뜨려요.
func reveal(source: Card, owner_name: String, character_id := "") -> void:
	clear()
	var card: Card = CARD_SCENE.instantiate()
	card.month = source.month
	card.is_special = source.is_special
	card.card_name = source.card_name
	card.image_path = source.image_path
	card.gwang_size = Card.GWANG_SIZE_BIG
	add_child(card)
	card.show_face_up()
	_current = card
	if show_who:
		_show_who(owner_name, character_id)

	card.position = Vector2(-1500, 0)
	card.rotation = -0.35
	card.scale = Vector2.ONE * BIG_SCALE
	_tween = create_tween()
	var tween := _tween
	tween.set_parallel(true)
	tween.tween_property(card, "position", Vector2.ZERO, SLIDE_TIME) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(card, "rotation", 0.0, SLIDE_TIME) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	# 도착하면 살짝 커졌다가 돌아와요. (통통)
	tween.chain().tween_property(card, "scale", Vector2.ONE * BIG_SCALE * 1.08, 0.08)
	tween.chain().tween_property(card, "scale", Vector2.ONE * BIG_SCALE, 0.12)
	tween.chain().tween_callback(reveal_finished.emit)


## 보여주던 큰 카드를 치워요.
func clear() -> void:
	if _tween:
		_tween.kill()
		_tween = null
	if _who_tween:
		_who_tween.kill()
		_who_tween = null
	_who.visible = false
	if _current:
		_current.queue_free()
		_current = null


## 카드 위에 얼굴 + 이름을 띄워요. 통 튀어나와요.
func _show_who(owner_name: String, character_id: String) -> void:
	var texture := Characters.texture_of(character_id) if character_id != "" else null
	_who_face.texture = texture
	_who_face.visible = texture != null
	_who_name.text = owner_name
	var color := Characters.color_of(character_id) if texture != null else Color(0.2, 0.3, 0.2)
	_who_name.add_theme_color_override("font_outline_color", color.darkened(0.45))
	_who.visible = true
	_who.scale = Vector2.ONE * 0.3
	_who_tween = create_tween()
	_who_tween.tween_property(_who, "scale", Vector2.ONE, 0.5) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
