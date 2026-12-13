class_name ScoreCard
extends Control
## 골프 스코어카드예요. (2번 모니터 위쪽, 홀이 끝나면 크게도 보여 줘요)
##
##   9홀 :  [ 1 2 3 4 5 6 7 8 9 | 합계 ]
##   18홀:  [ 1 ~ 9  | OUT ]  → 윗줄 (전반)
##          [ 10 ~ 18 | IN  ]  → 아랫줄 (후반)   맨 끝에 TOTAL
## 캐릭터마다 한 칸(얼굴 + 이름), 지금 홀 칸은 금색, 지금 1등에게는 왕관.
## 글자는 직접 그려요(_draw). 점수는 Tournament 에서 읽어요.

const GOLD := Color(1, 0.82, 0.35)
const COLUMNS := 9  # 한 줄에 홀 9칸

var tournament: Tournament
## game.players (이름, 캐릭터 id)
var players: Array = []
## 한 줄 높이 (픽셀). 위쪽에 작게 놓을 땐 30 안팎, 크게 보여 줄 땐 55 안팎.
var line_h := 30.0
## 지금 홀을 금색으로 보여 줄지 (결과 화면에서는 방금 끝난 홀이에요)
var show_current := true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## 점수표를 준비해요. width 는 가로 길이, lh 는 한 줄 높이. 세로 길이는 알아서 맞춰요.
func setup(t: Tournament, game_players: Array, width: float, lh: float) -> void:
	tournament = t
	players = game_players
	line_h = lh
	custom_minimum_size = Vector2(width, needed_height())
	size = custom_minimum_size
	queue_redraw()


## 점수만 바뀌었을 때 다시 그려요.
func refresh() -> void:
	queue_redraw()


func two_lines() -> bool:
	return tournament != null and tournament.holes_total > COLUMNS


## 필요한 세로 길이 (머리줄 + 사람 수만큼의 칸)
func needed_height() -> float:
	var lines := 2 if two_lines() else 1
	return lines * line_h + 6.0 + players.size() * (lines * line_h + 6.0)


func _draw() -> void:
	if tournament == null or players.is_empty():
		return
	var font := get_theme_default_font()
	var lines := 2 if two_lines() else 1
	var name_w := line_h * 5.2
	var tot_w := line_h * 2.6
	var sub_w := line_h * 2.2 if lines == 2 else 0.0
	var cell_w := (size.x - name_w - tot_w - sub_w) / COLUMNS
	var x_sub := name_w + COLUMNS * cell_w
	var x_tot := x_sub + sub_w
	var fs_head := int(line_h * 0.55)
	var fs_cell := int(line_h * 0.7)
	var fs_name := int(line_h * 0.62)
	var current_hole := tournament.hole if show_current else -1

	# ---- 머리줄: 홀 번호, OUT / IN, TOTAL ----
	for line in range(lines):
		var y := line * line_h
		for c in range(COLUMNS):
			var h := line * COLUMNS + c + 1
			var cell := Rect2(name_w + c * cell_w + 1, y + 1, cell_w - 2, line_h - 2)
			var is_now := h == current_hole
			draw_rect(cell, Color(GOLD.r, GOLD.g, GOLD.b, 0.9) if is_now else Color(1, 1, 1, 0.12))
			_text(font, cell, str(h), fs_head, Color(0.2, 0.12, 0) if is_now else Color(0.85, 0.92, 0.85))
		if lines == 2:
			_text(font, Rect2(x_sub, y, sub_w, line_h), "OUT" if line == 0 else "IN", fs_head, Color(0.7, 0.85, 1))
	_text(font, Rect2(x_tot, 0, tot_w, lines * line_h), "TOTAL" if lines == 2 else "합계", fs_head, GOLD)

	# ---- 사람마다 한 칸 ----
	var leaders := tournament.leaders()
	var y := lines * line_h + 6.0
	var block_h := lines * line_h
	for i in range(players.size()):
		var id: String = players[i].get("character", "")
		var color := Characters.color_of(id) if id != "" else Color(1, 1, 1, 0.5)
		var is_leader: bool = i in leaders
		var box := StyleBoxFlat.new()
		box.bg_color = Color(color.r * 0.3, color.g * 0.3, color.b * 0.3, 0.55)
		box.border_color = color
		box.set_border_width_all(3 if is_leader else 2)
		box.set_corner_radius_all(int(line_h * 0.4))
		draw_style_box(box, Rect2(0, y, size.x, block_h))

		# 얼굴 + 이름
		var face_size := minf(block_h - 6.0, line_h * 1.7)
		var face_rect := Rect2(6, y + (block_h - face_size) / 2.0, face_size, face_size)
		var texture := Characters.texture_of(id) if id != "" else null
		if texture != null:
			draw_texture_rect(texture, face_rect, false)
		var name_rect := Rect2(face_rect.end.x + 4, y, name_w - face_rect.end.x - 4, block_h)
		_text(font, name_rect, players[i]["name"], fs_name, GOLD if is_leader else Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
		if is_leader:
			_crown(face_rect)

		# 홀 칸: 이기면 1, 졌으면 -, 아직이면 빈칸
		for line in range(lines):
			var ly := y + line * line_h
			var sub_sum := 0
			for c in range(COLUMNS):
				var h := line * COLUMNS + c + 1
				var cell := Rect2(name_w + c * cell_w + 1, ly + 1, cell_w - 2, line_h - 2)
				var value: int = tournament.points[i][h - 1]
				sub_sum += maxi(value, 0)
				draw_rect(cell, Color(1, 1, 1, 0.07), false, 1.0)  # 약한 칸 선
				if h == current_hole:
					draw_rect(cell, Color(GOLD.r, GOLD.g, GOLD.b, 0.28))
					draw_rect(cell, GOLD, false, 2.0)
				if value == 1:
					_text(font, cell, "1", fs_cell, GOLD)
				elif value == 0:
					_text(font, cell, "-", fs_cell, Color(1, 1, 1, 0.35))
			if lines == 2:
				_text(font, Rect2(x_sub, ly, sub_w, line_h), str(sub_sum), fs_cell, Color(0.8, 0.9, 1))
		_text(font, Rect2(x_tot, y, tot_w, block_h), str(tournament.total_of(i)), int(line_h * 0.95), GOLD)
		y += block_h + 6.0


## 글씨를 칸 안에 놓아요 (가로 가운데 / 세로 가운데)
func _text(font: Font, rect: Rect2, text: String, font_size: int, color: Color,
		align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	var pos := Vector2(rect.position.x + (4.0 if align == HORIZONTAL_ALIGNMENT_LEFT else 0.0),
		rect.position.y + rect.size.y / 2.0 + font_size * 0.36)
	draw_string(font, pos, text, align, rect.size.x, font_size, color)


## 얼굴 위에 금색 왕관
func _crown(face: Rect2) -> void:
	var w := face.size.x * 0.62
	var h := face.size.y * 0.4
	var o := Vector2(face.position.x + (face.size.x - w) / 2.0, face.position.y - h * 0.62)
	var points := PackedVector2Array([
		o + Vector2(0, h), o + Vector2(0, h * 0.25), o + Vector2(w * 0.25, h * 0.6),
		o + Vector2(w * 0.5, 0), o + Vector2(w * 0.75, h * 0.6), o + Vector2(w, h * 0.25),
		o + Vector2(w, h)])
	draw_colored_polygon(points, GOLD)
	draw_polyline(points + PackedVector2Array([points[0]]), Color(0.45, 0.28, 0.02), 2.0)
	draw_circle(o + Vector2(w * 0.5, h * 0.05), h * 0.12, Color(1, 0.4, 0.4))
