class_name TurnBanner
extends Control
## 지금 차례인 캐릭터의 큰 얼굴이에요. (2번 모니터 위쪽, 차례 글씨 옆)
## 대표 색 테두리가 둘러져 있고, 차례가 바뀌면 통 튀어나와요.

var _frame := Panel.new()
var _face := TextureRect.new()
var _tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_frame)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_face.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["offset_left", "offset_top"]:
		_face.set(side, 8)
	for side in ["offset_right", "offset_bottom"]:
		_face.set(side, -8)
	add_child(_face)
	visible = false


## 얼굴 크기(정사각형)와 자리를 정해요.
func place(pos: Vector2, face_size: float) -> void:
	position = pos
	size = Vector2(face_size, face_size)
	pivot_offset = size / 2.0


## 이 캐릭터의 얼굴을 보여 줘요. 그림이 없으면 숨겨요.
func show_character(id: String) -> void:
	var texture := Characters.texture_of(id)
	visible = texture != null
	if not visible:
		return
	_face.texture = texture
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.1, 0.08, 0.9)
	style.border_color = Characters.color_of(id)
	style.set_border_width_all(8)
	style.set_corner_radius_all(28)
	style.shadow_color = Characters.color_of(id)
	style.shadow_color.a = 0.5
	style.shadow_size = 14
	_frame.add_theme_stylebox_override("panel", style)


## 통! 하고 튀어나와요.
func pop() -> void:
	if not visible:
		return
	if _tween:
		_tween.kill()
	pivot_offset = size / 2.0
	scale = Vector2.ONE * 0.2
	_tween = create_tween()
	_tween.tween_property(self, "scale", Vector2.ONE, 0.5) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
