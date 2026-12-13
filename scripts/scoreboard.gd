class_name Scoreboard
extends VBoxContainer
## 2번 모니터 오른쪽의 점수판이에요.
## 사람마다 한 줄: 이름 · 가진 패 2장(작은 그림) · 족보 이름과 점수
## 지금 치는 사람 줄은 금색 테두리, 우승한 사람 줄은 금색 바탕에 ★

const GOLD := Color(1.0, 0.82, 0.35)
const ROW_BG := Color(0.05, 0.16, 0.11, 0.85)
const THUMB_SIZE := Vector2(76, 116)

var _rows: Array[Dictionary] = []


func _ready() -> void:
	add_theme_constant_override("separation", 14)


## 점수판을 다시 그려요.
## game = GameManager, result = 한 판이 끝났을 때 결과 (아직이면 빈 사전)
func refresh(game: GameManager, result: Dictionary = {}) -> void:
	if _rows.size() != game.players.size():
		_rebuild(game.players.size())
	var finished: bool = not result.is_empty() and not result.get("redeal", false)
	for i in range(game.players.size()):
		var player: Dictionary = game.players[i]
		var row := _rows[i]
		var cards: Array = player["cards"]
		for slot in range(2):
			_set_thumb(row["thumbs"][slot], cards[slot] if slot < cards.size() else null)
		var is_current := i == game.current_index and not game.is_finished
		var is_winner: bool = finished and i in result.get("winners", [])
		# 족보 글자
		var hand_text := ""
		var detail := ""
		if finished:
			var hand: Dictionary = result["results"][i]
			hand_text = hand["name"]
			detail = "족보 점수 %d" % hand["score"] if hand["score"] >= 0 else "패가 모자라요"
			if is_winner:
				detail = "★ 이겼어요 ★"
		elif cards.size() >= 2:
			var hand := game.hand_of(i)
			hand_text = hand.get("name", "")
			detail = "족보 점수 %d" % hand.get("score", 0)
		elif is_current:
			hand_text = "치는 중…"
			detail = "가진 패 %d / 2 · 기회 %d/%d" % [cards.size(), game.tries_left(), GameManager.MAX_TRIES]
		elif int(player.get("slots", 0)) >= 2:
			hand_text = "패 %d장" % cards.size()
			detail = "기회를 다 써서 족보 없음"
		else:
			hand_text = "기다리는 중"
			detail = ""
		row["hand"].text = hand_text
		row["detail"].text = detail
		row["name"].text = player["name"]
		var character_id: String = player.get("character", "")
		var face: TextureRect = row["face"]
		face.texture = Characters.texture_of(character_id) if character_id != "" else null
		face.visible = face.texture != null
		var color := Characters.color_of(character_id) if character_id != "" else Color(1, 1, 1, 0.12)
		_style_row(row, is_current, is_winner, finished, color)


func _rebuild(count: int) -> void:
	for child in get_children():
		child.queue_free()
	_rows.clear()
	for i in range(count):
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(0, 124)
		add_child(panel)
		var margin := MarginContainer.new()
		for side in ["left", "right", "top", "bottom"]:
			margin.add_theme_constant_override("margin_" + side, 8)
		margin.add_theme_constant_override("margin_left", 18)
		panel.add_child(margin)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 14)
		margin.add_child(line)

		# 작은 얼굴 + 이름
		var face := TextureRect.new()
		face.custom_minimum_size = Vector2(92, 92)
		face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		line.add_child(face)
		var name_label := Label.new()
		name_label.custom_minimum_size = Vector2(124, 0)
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_label.add_theme_font_size_override("font_size", 36)
		line.add_child(name_label)

		var thumbs: Array = []
		for slot in range(2):
			var thumb := _make_thumb()
			line.add_child(thumb)
			thumbs.append(thumb)

		var texts := VBoxContainer.new()
		texts.alignment = BoxContainer.ALIGNMENT_CENTER
		texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(texts)
		var hand := Label.new()
		hand.add_theme_font_size_override("font_size", 40)
		hand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		texts.add_child(hand)
		var detail := Label.new()
		detail.add_theme_font_size_override("font_size", 22)
		detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		texts.add_child(detail)
		_rows.append({"panel": panel, "face": face, "name": name_label, "thumbs": thumbs, "hand": hand, "detail": detail})


func _make_thumb() -> Control:
	var frame := PanelContainer.new()
	frame.custom_minimum_size = THUMB_SIZE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.35)
	style.border_color = Color(1, 1, 1, 0.25)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	frame.add_theme_stylebox_override("panel", style)
	var picture := TextureRect.new()
	picture.name = "Picture"
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	frame.add_child(picture)
	var text := Label.new()
	text.name = "Text"
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.add_theme_font_size_override("font_size", 22)
	text.add_theme_color_override("font_color", Color(0.6, 0.1, 0.1))
	frame.add_child(text)
	return frame


func _set_thumb(thumb: Control, card) -> void:
	var picture: TextureRect = thumb.get_node("Picture")
	var text: Label = thumb.get_node("Text")
	var style: StyleBoxFlat = thumb.get_theme_stylebox("panel")
	if card == null:
		picture.texture = null
		text.text = ""
		style.bg_color = Color(0, 0, 0, 0.35)
		return
	var path: String = card.image_path
	picture.texture = load(path) if path != "" and ResourceLoader.exists(path) else null
	text.text = "" if picture.texture else "%d월" % card.month
	style.bg_color = Color(0.98, 0.95, 0.88)


func _style_row(row: Dictionary, is_current: bool, is_winner: bool, finished: bool, color: Color) -> void:
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(14)
	style.bg_color = ROW_BG
	style.border_color = color  # 테두리는 캐릭터 대표 색
	style.set_border_width_all(4)
	var text_color := Color(0.92, 0.95, 0.92)
	if is_current:
		style.set_border_width_all(8)
		style.shadow_color = Color(color.r, color.g, color.b, 0.55)
		style.shadow_size = 14
	if is_winner:
		style.bg_color = Color(0.55, 0.38, 0.05, 0.95)
		style.set_border_width_all(8)
		style.shadow_color = Color(1, 0.85, 0.3, 0.6)
		style.shadow_size = 18
		text_color = Color(1, 0.97, 0.85)
	elif finished:
		text_color = Color(0.7, 0.75, 0.7)
	row["panel"].add_theme_stylebox_override("panel", style)
	row["name"].add_theme_color_override("font_color", GOLD if (is_current or is_winner) else text_color)
	row["hand"].add_theme_color_override("font_color", text_color)
	row["detail"].add_theme_color_override("font_color", GOLD if is_winner else Color(0.7, 0.8, 0.72))
