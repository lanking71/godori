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
## 앞면 그림 파일. 파일이 없으면 글자로 보여줘요.
@export var image_path: String = ""

## 뒷면 그림 파일. 없으면 테두리 있는 녹색 뒷면을 보여줘요.
const BACK_IMAGE_PATH := "res://assets/cards/back.png"

## 광 패에 붙이는 "光" 표시 (빨간 동그라미 + 흰 글씨)
const GWANG_MARK_PATH := "res://assets/ui/gwang_mark.png"
## 광 패의 그림 이름. (11월·12월 패는 지금 게임에 없지만, 넣게 되면 같이 붙어요)
const GWANG_IMAGES := ["01_1", "03_1", "08_1", "11_1", "12_1"]
## 光 표시 지름 (패 폭에 대한 비율). 작은 패(매트, 점수판, 족보 보기)는 잘 보이게 크게, 모니터 큰 패는 작게.
const GWANG_SIZE_SMALL := 1.0 / 3.0
const GWANG_SIZE_BIG := 0.2
## 이 패에 쓸 光 표시 크기. 큰 패를 만드는 곳은 add_child 하기 전에 GWANG_SIZE_BIG 으로 바꿔요.
var gwang_size := GWANG_SIZE_SMALL

## 카드의 원래 크기 배율. 매트 크기에 맞춰 Deck 이 정해줘요. (뒤집기 연출이 여기로 돌아와요)
var base_scale := Vector2.ONE
## 누가 가져가려고 뒤집은 패인지 (패를 돌리는 동안에는 잠깐 모두 true)
var is_face_up := false
## "계속 보기"일 때: 아무도 안 가져간 패도 앞면이 보여요. 그래도 is_face_up 은 false 라서 공으로 가져갈 수 있어요
var stays_open := false
## 가져가서 매트에서 사라진 패인지
var is_removed := false
## 지금 뒤집는 중인지 (뒤집는 도중에 또 누르면 무시해요)
var is_flipping := false
var _fade: Tween
## 그림을 붙잡아 두는 상자 (매번 다시 불러오지 않게)
static var _pictures := {}

@onready var back: ColorRect = $Back
@onready var front: ColorRect = $Front
@onready var month_label: Label = $Front/MonthLabel
@onready var name_label: Label = $Front/NameLabel
@onready var owner_label: Label = $Front/OwnerLabel
@onready var art: TextureRect = $Front/Art
@onready var back_art: TextureRect = $Back/BackArt
@onready var back_mark: ColorRect = $Back/BackMark


func _ready() -> void:
	month_label.text = "%d월" % month
	name_label.text = card_name
	owner_label.text = ""
	_load_images()
	_show_back()


## 그림 파일이 있으면 그림을 쓰고, 없으면 글자 카드 그대로 둬요.
func _load_images() -> void:
	var front_texture := _load_texture(image_path)
	if front_texture:
		art.texture = front_texture
		art.visible = true
		month_label.visible = false
		name_label.visible = false
	add_gwang_mark(art if front_texture else front, image_path, gwang_size)
	var back_texture := _load_texture(BACK_IMAGE_PATH)
	if back_texture:
		back_art.texture = back_texture
		back_art.visible = true
		back_mark.visible = false


static func is_gwang_image(path: String) -> bool:
	return path.get_file().get_basename() in GWANG_IMAGES


## 패 그림(card_face) 위 왼쪽 아래 구석에 光 표시를 얹어요. 광이 아니면 숨겨요.
## 그림 파일은 안 고치고 위에 그려요. 패의 자식이라서 같이 움직이고 같이 커져요.
## 매트 패, 모니터 큰 패, 족보 연출, 족보 보기, 점수판이 모두 이 함수를 써요.
static func add_gwang_mark(card_face: Control, path: String, diameter := GWANG_SIZE_SMALL) -> void:
	var mark := card_face.get_node_or_null("GwangMark") as TextureRect
	if not is_gwang_image(path) or not ResourceLoader.exists(GWANG_MARK_PATH):
		if mark:
			mark.visible = false
		return
	if mark == null:
		mark = TextureRect.new()
		mark.name = "GwangMark"
		mark.texture = load(GWANG_MARK_PATH)
		mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mark.stretch_mode = TextureRect.STRETCH_SCALE
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # 작아도 매끈하게
		# 패 크기에 대한 비율로 놓아요: 지름 = 패 폭 × diameter, 빨간 테두리 안쪽 왼쪽 아래
		mark.anchor_left = 0.07
		mark.anchor_right = 0.07 + diameter
		mark.anchor_bottom = 0.955
		mark.anchor_top = 0.955 - diameter * CARD_SIZE.x / CARD_SIZE.y
		card_face.add_child(mark)
	mark.visible = true


## 다른 화면(정면 무대, 선수 카드, 규칙 창)에 패 그림을 그려요. path 가 "" 이면 뒷면이에요.
## 光 표시도 매트의 패와 같은 자리에 그려요.
static func draw_picture(canvas: CanvasItem, box: Rect2, path: String) -> void:
	var file := path if path != "" else BACK_IMAGE_PATH
	if not _pictures.has(file):
		_pictures[file] = _load_texture(file)
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if _pictures[file] != null:
		canvas.draw_texture_rect(_pictures[file], box, false)
	else:  # 그림이 없으면 매트의 패처럼 색으로 그려요
		canvas.draw_rect(box, Color(0.98, 0.95, 0.88) if path != "" else Color(0.03, 0.3, 0.1))
		if path == "":
			canvas.draw_rect(box.grow(-box.size.x * 0.09), Color(0.2, 0.68, 0.28))
	if is_gwang_image(path) and ResourceLoader.exists(GWANG_MARK_PATH):
		if not _pictures.has(GWANG_MARK_PATH):
			_pictures[GWANG_MARK_PATH] = load(GWANG_MARK_PATH)
		var side := box.size.x * GWANG_SIZE_SMALL
		canvas.draw_texture_rect(_pictures[GWANG_MARK_PATH],
			Rect2(box.position.x + box.size.x * 0.07, box.position.y + box.size.y * 0.955 - side, side, side), false)


## 게임이 꺼질 때 붙잡아 둔 그림을 놓아 줘요.
static func forget_pictures() -> void:
	_pictures.clear()


static func _load_texture(path: String) -> Texture2D:
	if path == "" or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


## 이 점(화면 좌표)이 카드 위에 있는지 알려줘요.
## 마우스 클릭이든 골프공이든, 같은 방법으로 "어느 카드 위인지" 확인할 거예요.
## margin = 카드 둘레에 더 넓혀 줄 여유 (카드 그림 크기 단위). 공이 패 가장자리에 걸쳐도 인정해요.
func contains_point(global_point: Vector2, margin := 0.0) -> bool:
	if is_flipping or is_removed:
		return false
	var local_point := to_local(global_point)
	return Rect2(-CARD_SIZE / 2, CARD_SIZE).grow(margin).has_point(local_point)


## 카드를 뒤집어요: 가로로 납작해졌다가(1 → 0) 앞면으로 바꾸고 다시 넓어져요(0 → 1).
func flip() -> void:
	if is_face_up or is_flipping:
		return
	is_flipping = true
	var tween := create_tween()
	if stays_open:  # 이미 앞면이니까 뒤집지 않고 통! 하고 커졌다 돌아와요
		is_face_up = true
		tween.tween_method(func(k: float): _set_scale_factor(k, k), 1.0, 1.12, HALF_FLIP_TIME)
		tween.tween_method(func(k: float): _set_scale_factor(k, k), 1.12, 1.0, HALF_FLIP_TIME)
		tween.tween_callback(_on_flip_finished)
		return
	# 크기는 늘 "그때의 원래 크기(base_scale) × 배율" 로 정해요. (도중에 크기가 바뀌어도 비율이 안 깨져요)
	tween.tween_method(_set_flip_width, 1.0, 0.0, HALF_FLIP_TIME)
	tween.tween_callback(_show_front)
	tween.tween_method(_set_flip_width, 0.0, 1.0, HALF_FLIP_TIME)
	tween.tween_callback(_on_flip_finished)


## 앞면 → 뒷면으로 엎어요. (패를 다 돌리고 몇 초 보여준 다음에 써요)
## 공으로 뒤집은 게 아니니까 "나 뒤집혔어!" 방송은 하지 않아요.
func flip_down() -> void:
	if not is_face_up or is_flipping:
		return
	is_flipping = true
	var tween := create_tween()
	tween.tween_method(_set_flip_width, 1.0, 0.0, HALF_FLIP_TIME)
	tween.tween_callback(_show_back)
	tween.tween_method(_set_flip_width, 0.0, 1.0, HALF_FLIP_TIME)
	tween.tween_callback(func():
		is_flipping = false
		scale = base_scale)


## "계속 보기": 앞면을 보여 둔 채로, 아직 아무도 안 가져간 패로 만들어요.
func keep_open() -> void:
	stays_open = true
	is_face_up = false


## 지금 화면에 앞면이 보이는지 (정면 무대가 매트와 똑같이 그릴 때 봐요)
func shows_front() -> bool:
	return front.visible


## 패 더미(from)에서 제자리(to)까지 휙 날아가요. 날아가는 도중에 빙글 뒤집혀서 앞면이 보여요.
## 사람이 화투패를 한 장씩 "쫘악" 돌리는 모습이에요.
func fly_in(from: Vector2, to: Vector2, to_rotation_deg: float, seconds: float) -> Tween:
	is_flipping = true  # 날아가는 동안에는 공이 멈춰도 이 패로 치지 않아요
	position = from
	rotation_degrees = to_rotation_deg + randf_range(-160.0, -100.0)  # 손에서 비스듬히 나가요
	scale = base_scale * 1.15
	z_index = 100  # 날아가는 패가 다른 패보다 위에 보이게
	# 위치·회전은 함께 (parallel), 처음엔 빠르고 끝에서 사르르 멈춰요 (EASE_OUT)
	var move := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	move.tween_property(self, "position", to, seconds)
	move.tween_property(self, "rotation_degrees", to_rotation_deg, seconds)
	# 크기는 따로: 반쯤 날았을 때 납작해졌다가(뒤집기) 앞면으로 원래 크기가 돼요
	# (늘 "원래 크기 × 배율" 이라서 가로·세로 비율이 깨지지 않아요)
	var turn := create_tween()
	turn.tween_method(func(f: float): _set_scale_factor(lerpf(1.15, 0.0, f), lerpf(1.15, 1.1, f)),
		0.0, 1.0, seconds * 0.5)
	turn.tween_callback(_show_front)
	turn.tween_method(func(f: float): _set_scale_factor(lerpf(0.0, 1.0, f), lerpf(1.1, 1.0, f)),
		0.0, 1.0, seconds * 0.5)
	turn.tween_callback(func():
		is_flipping = false
		scale = base_scale
		z_index = 0)
	return turn


## 뒤집는 도중의 가로 배율 (1 = 원래, 0 = 납작). 세로는 원래 크기 그대로예요.
func _set_flip_width(k: float) -> void:
	_set_scale_factor(k, 1.0)


## 크기를 "원래 크기(base_scale) × 배율" 로 정해요. 비율은 base_scale 이 지켜요.
func _set_scale_factor(kx: float, ky: float) -> void:
	scale = Vector2(base_scale.x * kx, base_scale.y * ky)


## 이 카드를 가져간 사람 이름을 카드 아래에 써요.
func set_owner_name(owner_name: String) -> void:
	owner_label.text = owner_name


## 연출 없이 바로 앞면을 보여줘요. (2번 모니터의 큰 카드에서 써요)
func show_face_up() -> void:
	is_flipping = false
	scale = base_scale
	_show_front()


## 족보가 좋을 때 매트의 이 패가 반짝 빛나요 (프로젝터에는 이 정도만 보여 줘요)
func glow(times: int = 3) -> void:
	if is_removed or not front.visible:
		return
	var tween := create_tween()
	for _i in range(times):
		tween.tween_property(front, "modulate", Color(1.7, 1.55, 1.0), 0.12)
		tween.tween_property(front, "modulate", Color.WHITE, 0.18)


## 다 쓴 패를 흐리게 해요 (true) / 다시 밝게 해요 (false).
## 흐린 패에 공이 멈추면 "이미 뒤집힌 패" 로 다시 쳐요.
func set_dimmed(dimmed: bool) -> void:
	var target := Color(0.35, 0.35, 0.35, 0.35) if dimmed else Color.WHITE
	create_tween().tween_property(self, "modulate", target, 0.6)


## 가져간 패를 매트에서 사라지게 해요. 사라진 자리에 공이 멈추면 "빈 곳" 이에요.
func remove_from_mat() -> void:
	if is_removed:
		return
	is_removed = true
	_fade = create_tween()
	_fade.tween_property(self, "modulate:a", 0.0, 0.5)
	_fade.tween_callback(hide)


## 멀리건: 가져갔던 패를 제자리에 다시 놓고 엎어요. ("계속 보기"면 앞면 그대로)
func return_to_mat() -> void:
	if _fade:
		_fade.kill()
	is_removed = false
	visible = true
	modulate = Color.WHITE
	if stays_open:
		keep_open()
	else:
		flip_down()


## 시험할 때 쓰려고 만든 기능: 카드를 바로 다시 덮어요.
func reset() -> void:
	is_flipping = false
	is_removed = false
	visible = true
	modulate = Color.WHITE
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
