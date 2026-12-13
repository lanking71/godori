class_name Celebration
extends CanvasLayer
## 한 판이 끝나면 2번 모니터에 크게 띄우는 "최종 우승자를 축하합니다!" 연출이에요.
## 빙글빙글 도는 빛줄기 + 쏟아지는 꽃종이 + 통통 튀는 큰 글씨.
## R(새 판)이나 M(인원 고르기)을 누르면 사라져요.

## 화면 크기 (가로 1920×1080, 세로 1080×1920). main 이 fit_screen 으로 알려줘요.
var SCREEN := Vector2(1920, 1080)
const COLORS := [Color(1, 0.82, 0.3), Color(1, 0.35, 0.35), Color(0.4, 0.85, 1),
		Color(0.6, 1, 0.5), Color(1, 0.6, 0.9), Color(1, 1, 1)]

var _dim: ColorRect
var _rays: Node2D
var _confetti: Node2D
var _title: Label
var _name: Label
var _sub: Label
var _hint: Label
## 우승한 캐릭터 얼굴들 (비기면 나란히)
var _faces: HBoxContainer
var _has_faces := false
var _pieces: Array[Dictionary] = []
var _time := 0.0


func _ready() -> void:
	layer = 8
	visible = false
	_build()


## 축하 연출을 시작해요.
## title = 위쪽 글씨, big = 가운데 큰 글씨 ("곰돌이 우승!"), sub = 아래 글씨 (족보)
## character_ids = 우승한 캐릭터들 (얼굴과 이름을 나란히 보여 줘요. 비어 있으면 얼굴 없이)
func celebrate(title: String, big: String, sub: String, character_ids: Array = []) -> void:
	_title.text = title
	_name.text = big
	_sub.text = sub
	_fill_faces(character_ids)
	_layout()
	visible = true
	_time = 0.0
	_spawn_confetti(220)
	# 처음엔 투명 → 나타나요
	_dim.modulate.a = 0.0
	_rays.modulate.a = 0.0
	for label in [_title, _name, _sub]:
		label.modulate.a = 0.0
	_name.scale = Vector2(0.2, 0.2)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_dim, "modulate:a", 1.0, 0.4)
	tween.tween_property(_rays, "modulate:a", 1.0, 0.8)
	tween.tween_property(_title, "modulate:a", 1.0, 0.5)
	tween.tween_property(_name, "modulate:a", 1.0, 0.3).set_delay(0.3)
	tween.tween_property(_name, "scale", Vector2.ONE, 0.7).set_delay(0.3) \
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(_sub, "modulate:a", 1.0, 0.5).set_delay(0.8)
	# 얼굴은 하나씩 통통 튀어나와요
	for i in range(_faces.get_child_count()):
		var item: Control = _faces.get_child(i)
		item.modulate.a = 0.0
		item.scale = Vector2.ONE * 0.2
		tween.tween_property(item, "modulate:a", 1.0, 0.2).set_delay(0.2 + 0.15 * i)
		tween.tween_property(item, "scale", Vector2.ONE, 0.7).set_delay(0.2 + 0.15 * i) \
			.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func dismiss() -> void:
	visible = false
	_pieces.clear()


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	_rays.rotation += delta * 0.25
	# 이름이 살짝 숨쉬듯 커졌다 작아져요
	if _time > 1.0:
		var pulse := 1.0 + 0.04 * sin(_time * 4.0)
		_name.scale = Vector2(pulse, pulse)
	# 꽃종이: 떨어지고, 흔들리고, 돌아요. 바닥에 닿으면 다시 위로.
	for piece in _pieces:
		piece["pos"] += piece["vel"] * delta
		piece["pos"].x += sin(_time * piece["sway"] + piece["phase"]) * 40.0 * delta
		piece["rot"] += piece["spin"] * delta
		if piece["pos"].y > SCREEN.y + 30:
			piece["pos"] = Vector2(randf() * SCREEN.x, -30)
	_confetti.queue_redraw()
	# 10초가 지나면 꽃종이를 조금씩 줄여요
	if _time > 10.0 and _pieces.size() > 60:
		_pieces.pop_back()


func _spawn_confetti(count: int) -> void:
	_pieces.clear()
	for i in range(count):
		_pieces.append({
			"pos": Vector2(randf() * SCREEN.x, -randf() * SCREEN.y),
			"vel": Vector2(randf_range(-40, 40), randf_range(180, 380)),
			"rot": randf() * TAU, "spin": randf_range(-6, 6),
			"sway": randf_range(1, 3), "phase": randf() * TAU,
			"size": Vector2(randf_range(10, 22), randf_range(6, 12)),
			"color": COLORS[i % COLORS.size()],
		})


func _draw_confetti() -> void:
	for piece in _pieces:
		_confetti.draw_set_transform(piece["pos"], piece["rot"], Vector2.ONE)
		var size: Vector2 = piece["size"]
		_confetti.draw_rect(Rect2(-size / 2, size), piece["color"])
	_confetti.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)


func _draw_rays() -> void:
	# 가운데에서 퍼지는 금빛 빛줄기 16개
	for i in range(16):
		var a := TAU * i / 16.0
		var w := 0.09
		var points := PackedVector2Array([Vector2.ZERO,
			Vector2(cos(a - w), sin(a - w)) * 2400, Vector2(cos(a + w), sin(a + w)) * 2400])
		_rays.draw_colored_polygon(points, Color(1, 0.85, 0.35, 0.10 if i % 2 == 0 else 0.05))
	for r in [260.0, 200.0, 150.0]:
		_rays.draw_circle(Vector2.ZERO, r, Color(1, 0.85, 0.4, 0.06))


func _build() -> void:
	_dim = ColorRect.new()
	_dim.size = SCREEN
	_dim.color = Color(0.02, 0.05, 0.04, 0.9)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)

	_rays = Node2D.new()
	_rays.position = Vector2(SCREEN.x / 2, 560)
	_rays.draw.connect(_draw_rays)
	add_child(_rays)

	_title = _make_label(64, Color(1, 0.88, 0.45), Vector2(0, 230), Vector2(SCREEN.x, 110))
	_name = _make_label(190, Color.WHITE, Vector2(0, 400), Vector2(SCREEN.x, 260))
	_name.pivot_offset = Vector2(SCREEN.x / 2, 130)
	_name.add_theme_color_override("font_outline_color", Color(0.75, 0.5, 0.05))
	_name.add_theme_constant_override("outline_size", 24)
	_sub = _make_label(54, Color(1, 0.95, 0.8), Vector2(0, 690), Vector2(SCREEN.x, 90))
	_hint = _make_label(26, Color(0.8, 0.85, 0.8, 0.8), Vector2(0, 960), Vector2(SCREEN.x, 50))
	_hint.text = ""  # 다시 하기 버튼이 따로 있어요

	_faces = HBoxContainer.new()
	_faces.alignment = BoxContainer.ALIGNMENT_CENTER
	_faces.add_theme_constant_override("separation", 28)
	_faces.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_faces)

	_confetti = Node2D.new()
	_confetti.draw.connect(_draw_confetti)
	add_child(_confetti)


## 가로 / 세로 화면에 맞게 글씨 자리를 옮겨요.
func fit_screen(screen: Vector2) -> void:
	SCREEN = screen
	_dim.size = screen
	_rays.position = Vector2(screen.x / 2, screen.y / 2.0 + 20)
	for label in [_title, _name, _sub, _hint]:
		label.size.x = screen.x
	_hint.position.y = screen.y - 120
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_layout()


## 얼굴이 있으면 위에서부터 [제목 · 얼굴 · 큰 글씨 · 족보], 없으면 [제목 · 큰 글씨 · 족보]
func _layout() -> void:
	var mid := SCREEN.y / 2.0
	var landscape := SCREEN.x > SCREEN.y
	var base_font := 190 if landscape else 150  # 세로 화면은 폭이 좁아서 조금 작게
	if _has_faces:
		_title.position.y = mid - 440
		_faces.position = Vector2(0, mid - 330)
		_faces.size = Vector2(SCREEN.x, 300)
		_name.position.y = mid - 10
		_name.size.y = 170
		_sub.position.y = mid + 180
		base_font = 130 if landscape else 110
	else:
		_title.position.y = mid - 310
		_name.position.y = mid - 140
		_name.size.y = 260
		_sub.position.y = mid + 150
	_name.pivot_offset = Vector2(SCREEN.x / 2, _name.size.y / 2.0)
	# 글씨가 길면 한 줄에 들어오게 줄여요
	var chars := maxi(_name.text.length(), 1)
	_name.add_theme_font_size_override("font_size", mini(base_font, int((SCREEN.x - 100.0) / (chars * 1.05))))


## 우승한 캐릭터들의 얼굴 + 이름을 만들어요.
func _fill_faces(ids: Array) -> void:
	for child in _faces.get_children():
		_faces.remove_child(child)
		child.queue_free()
	_has_faces = false
	var face_size := 200.0 if ids.size() <= 2 else 170.0
	for id in ids:
		var texture := Characters.texture_of(str(id))
		if texture == null:
			continue
		_has_faces = true
		var item := VBoxContainer.new()
		item.custom_minimum_size = Vector2(face_size + 20.0, face_size + 70.0)
		item.pivot_offset = item.custom_minimum_size / 2.0
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var frame := Panel.new()
		frame.custom_minimum_size = Vector2(face_size, face_size)
		frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.05, 0.1, 0.08, 0.9)
		style.border_color = Characters.color_of(str(id))
		style.set_border_width_all(8)
		style.set_corner_radius_all(40)
		style.shadow_color = Color(1, 0.85, 0.3, 0.6)
		style.shadow_size = 20
		frame.add_theme_stylebox_override("panel", style)
		var face := TextureRect.new()
		face.texture = texture
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		face.set_anchors_preset(Control.PRESET_FULL_RECT)
		face.offset_left = 10
		face.offset_top = 10
		face.offset_right = -10
		face.offset_bottom = -10
		frame.add_child(face)
		item.add_child(frame)
		var label := Label.new()
		label.text = Characters.name_of(str(id))
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 48)
		label.add_theme_color_override("font_color", Color.WHITE)
		label.add_theme_constant_override("outline_size", 12)
		label.add_theme_color_override("font_outline_color", Color(0.4, 0.25, 0.02))
		item.add_child(label)
		_faces.add_child(item)


func _make_label(size: int, color: Color, pos: Vector2, box: Vector2) -> Label:
	var label := Label.new()
	label.position = pos
	label.size = box
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	label.add_theme_constant_override("shadow_offset_x", 4)
	label.add_theme_constant_override("shadow_offset_y", 5)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label
