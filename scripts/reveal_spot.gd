class_name RevealSpot
extends Node2D
## 2번 모니터에서 뽑힌 패를 크게 보여주는 자리예요. 손이 패를 들어 올렸다가 "딱!" 하고 내리쳐요.

## 연출이 끝나면 하는 방송
signal reveal_finished
## 패가 바닥에 딱! 닿는 순간 (소리와 화면 흔들기를 여기에 맞춰요)
signal slapped
## 닿기 SOUND_LEAD 초 전. 소리 파일이 "사락" 하고 시작해서 0.28초 뒤에 "탁!" 하니까 조금 먼저 틀어요
signal slap_soon

const CARD_SCENE := preload("res://scenes/card.tscn")
## 큰 카드는 매트 카드보다 몇 배 크게 보여줄지
const BIG_SCALE := 2.2
## 미끄러져 들어오는 시간 (초)
const SLIDE_TIME := 0.45
## 손이 패를 들어 올리는 시간과 내리치는 시간 (초)
const LIFT_TIME := 0.32
const SLAP_TIME := 0.08
## 들어 올린 뒤 잠깐 멈추는 시간 (초)
const PAUSE_TIME := 0.08
## slap.ogg 를 튼 뒤 "탁!" 이 나올 때까지의 시간 (초). 소리 파일을 바꾸면 같이 맞춰요
const SOUND_LEAD := 0.28
## 내리친 뒤 손이 패를 누르고 있는 시간 (초)
const HOLD_TIME := 0.32

var _current: Card
var _tween: Tween
## 손 + 패 묶음
var _rig: Node2D
## 내리친 뒤 바람 고리가 퍼진 정도 (0 = 방금, 1 = 끝)
var _impact := 1.0
var _impact_drawn := 1.0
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


## 뽑힌 패를 크게 보여줘요.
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

	card.scale = Vector2.ONE * BIG_SCALE
	if Fx.on():
		_slap(card)
	else:  # F2 연출 세기 "끄기": 손 없이 옆에서 미끄러져 들어와요
		_slide(card)


## 손이 패를 쥐고 들어 올렸다가 → 딱! 내리치고 → 손만 빠져요.
## 손과 패를 한 묶음(_rig)으로 움직여서 패의 가로·세로 비율은 그대로예요.
func _slap(card: Card) -> void:
	_rig = Node2D.new()
	add_child(_rig)
	var hand := SlapHand.new(false)
	var thumb := SlapHand.new(true)
	_rig.add_child(hand)
	card.reparent(_rig, false)
	_rig.add_child(thumb)
	_rig.position = Vector2(900, 380)
	_rig.rotation = 0.6
	_rig.scale = Vector2.ONE * 1.1
	_tween = create_tween()
	# 1) 들어 올리기: 화면 쪽으로 가까워지니까 커져요
	_tween.tween_property(_rig, "position", Vector2(130, -120), LIFT_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_rig, "rotation", 0.45, LIFT_TIME)
	_tween.parallel().tween_property(_rig, "scale", Vector2.ONE * 1.4, LIFT_TIME)
	_tween.parallel().tween_callback(slap_soon.emit).set_delay(LIFT_TIME + PAUSE_TIME + SLAP_TIME - SOUND_LEAD)
	_tween.tween_interval(PAUSE_TIME)
	# 2) 딱!
	_tween.tween_property(_rig, "position", Vector2.ZERO, SLAP_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.parallel().tween_property(_rig, "rotation", 0.0, SLAP_TIME)
	_tween.parallel().tween_property(_rig, "scale", Vector2.ONE * 0.94, SLAP_TIME).set_ease(Tween.EASE_IN)
	_tween.tween_callback(func():
		_impact = 0.0
		slapped.emit())
	# 3) 눌렸다가 돌아오고, 손만 빠져요
	_tween.tween_property(_rig, "scale", Vector2.ONE, 0.1)
	_tween.parallel().tween_property(self, "_impact", 1.0, 0.4)
	for part: SlapHand in [hand, thumb]:
		_tween.parallel().tween_property(part, "position", Vector2(760, 560), 0.3).set_delay(HOLD_TIME) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_tween.parallel().tween_property(part, "modulate:a", 0.0, 0.12).set_delay(HOLD_TIME + 0.18)
	_tween.tween_callback(reveal_finished.emit)


func _process(_delta: float) -> void:
	if _impact < 1.0 or _impact_drawn < 1.0:
		_impact_drawn = _impact
		queue_redraw()


## 내리친 순간 패 뒤에서 퍼지는 바람 고리와 빛줄기
func _draw() -> void:
	if _impact >= 1.0:
		return
	var left := 1.0 - _impact
	draw_arc(Vector2.ZERO, 250.0 + 230.0 * _impact, 0, TAU, 72, Color(1, 0.95, 0.75, 0.7 * left), 20.0 * left, true)
	for i in 18:
		var way := Vector2.from_angle(TAU * i / 18.0 + 0.1)
		var from := 270.0 + 150.0 * _impact
		draw_line(way * from, way * (from + (110.0 if i % 2 else 170.0) * left), Color(1, 0.85, 0.35, left), 12.0 * left, true)


## 카드를 왼쪽 화면 밖에서 가운데로 좌악~ 미끄러뜨려요.
func _slide(card: Card) -> void:
	card.position = Vector2(-1500, 0)
	card.rotation = -0.35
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
	if _rig:
		_rig.queue_free()
		_rig = null
	_impact = 1.0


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
