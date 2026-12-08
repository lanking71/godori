class_name Card
extends Node2D
## 화투패 한 장이에요.
## 처음에는 뒷면이 보이고, flip() 을 부르면 빙그르 뒤집혀서 앞면이 보여요.

## 카드가 다 뒤집히면 "나 뒤집혔어!" 하고 알려주는 방송(시그널)이에요.
signal flipped(card: Card)

## 카드 크기 (가로 140, 세로 220 픽셀)
const CARD_SIZE := Vector2(140, 220)
## 반쪽 뒤집는 데 걸리는 시간 (초)
const HALF_FLIP_TIME := 0.15

## 몇 월 패인지 (1 ~ 10)
@export var month: int = 1
## 광이나 열끗 같은 "좋은 패"인지
@export var is_special: bool = true
## 앞면에 보여줄 이름
@export var card_name: String = "1월 광"

## 카드의 원래 크기 배율. 매트 크기에 맞춰 Deck 이 정해줘요. (뒤집기 연출이 여기로 돌아와요)
var base_scale := Vector2.ONE
## 지금 앞면이 보이는지
var is_face_up := false
## 지금 뒤집는 중인지 (뒤집는 도중에 또 누르면 무시해요)
var is_flipping := false

@onready var back: ColorRect = $Back
@onready var front: ColorRect = $Front
@onready var month_label: Label = $Front/MonthLabel
@onready var name_label: Label = $Front/NameLabel
@onready var owner_label: Label = $Front/OwnerLabel


func _ready() -> void:
	month_label.text = "%d월" % month
	name_label.text = card_name
	owner_label.text = ""
	_show_back()


## 이 점(화면 좌표)이 카드 위에 있는지 알려줘요.
## 마우스 클릭이든 골프공이든, 같은 방법으로 "어느 카드 위인지" 확인할 거예요.
func contains_point(global_point: Vector2) -> bool:
	if is_flipping:
		return false
	var local_point := to_local(global_point)
	return Rect2(-CARD_SIZE / 2, CARD_SIZE).has_point(local_point)


## 카드를 뒤집어요: 가로로 납작해졌다가(1 → 0) 앞면으로 바꾸고 다시 넓어져요(0 → 1).
func flip() -> void:
	if is_face_up or is_flipping:
		return
	is_flipping = true
	var tween := create_tween()
	tween.tween_property(self, "scale:x", 0.0, HALF_FLIP_TIME)
	tween.tween_callback(_show_front)
	tween.tween_property(self, "scale:x", base_scale.x, HALF_FLIP_TIME)
	tween.tween_callback(_on_flip_finished)


## 이 카드를 가져간 사람 이름을 카드 아래에 써요.
func set_owner_name(owner_name: String) -> void:
	owner_label.text = owner_name


## 연출 없이 바로 앞면을 보여줘요. (2번 모니터의 큰 카드에서 써요)
func show_face_up() -> void:
	is_flipping = false
	scale = base_scale
	_show_front()


## 시험할 때 쓰려고 만든 기능: 카드를 바로 다시 덮어요.
func reset() -> void:
	is_flipping = false
	scale = base_scale
	_show_back()


func _show_back() -> void:
	is_face_up = false
	back.visible = true
	front.visible = false


func _show_front() -> void:
	is_face_up = true
	back.visible = false
	front.visible = true


func _on_flip_finished() -> void:
	is_flipping = false
	flipped.emit(self)
