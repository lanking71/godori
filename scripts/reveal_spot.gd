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


## 카드를 왼쪽 화면 밖에서 가운데로 좌악~ 미끄러뜨려요.
func reveal(source: Card, owner_name: String) -> void:
	clear()
	var card: Card = CARD_SCENE.instantiate()
	card.month = source.month
	card.is_special = source.is_special
	card.card_name = source.card_name
	card.image_path = source.image_path
	add_child(card)
	card.show_face_up()
	card.set_owner_name(owner_name)
	_current = card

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
	if _current:
		_current.queue_free()
		_current = null
