class_name SeatBoard
extends CanvasLayer
## 가로 화면의 기본 모양이에요. 볼링 화면이 기준이고 모든 게임이 같이 써요.
##   양쪽 = 선수 카드 4장 (사람이 없는 카드는 이름 없이 흐리게)   가운데 = 목표
##   왼쪽 아래 = "현재 ○○ 차례"와 이번 홀 점수         오른쪽 아래 = 멀리건 (쓰는 게임만)
## 보여 줄 값은 게임의 show_turn()에서 와요. 게임 때문에 이 파일을 고치지 않아요.

const STAGE := Rect2(430, 122, 1060, 812)
const SEATS := 4
const CARD_X := 40.0
const CARD_WIDTH := 572.0
const CENTER_WIDTH := 648.0  ## 두 카드 사이에서 목표를 그리는 폭
const ROW_GAP := 30.0
const STRIP := 124.0         ## 맨 아래 두 칸의 높이
const HEAD := 88.0           ## 카드 안 이름 줄의 높이
const NUMBER_WIDTH := 58.0
const RESULT_FONT := 62
const BLUE := Color(0.62, 0.84, 1.0)
const GREY := Color(0.5, 0.6, 0.72)
const RED := Color(0.72, 0.0, 0.08)
const INK := Color(0.05, 0.05, 0.1)

var header: TurnHeader
## 결과를 직접 그린 뒤 true를 돌려주면 기본 글자를 건너뛰어요.
var drawer := Callable()
var stage := STAGE
var view := StageView.new()
var _board := Node2D.new()
var _bold := FontVariation.new()
var _shown := ""
var _burst := 9.0


func _init() -> void:
	layer = 2
	_bold.base_font = ThemeDB.fallback_font
	_bold.variation_embolden = 0.7
	add_child(view)
	view.hide()
	_board.draw.connect(_draw_board)
	add_child(_board)


## 두 카드 사이의 자리예요. 목표, 결과 글자, 작은 경기장이 모두 이 안에 들어가요.
func center() -> Rect2:
	return Rect2(stage.get_center().x - CENTER_WIDTH / 2.0, stage.position.y, CENTER_WIDTH, stage.size.y)


## 난이도나 창 크기가 바뀌면 새로 맞춰요.
func fit_stage() -> void:
	var show_target := visible and view.available()
	if view.visible and not show_target:
		view.clear_ball()
	view.visible = show_target
	if show_target and view.get_rect() != center():
		view.position = center().position
		view.size = center().size


func _process(delta: float) -> void:
	_burst += delta
	var score := turn_score()
	if score != _shown:
		_burst = 0.0 if score not in ["", "0"] else 9.0
		_shown = score
	if visible:
		fit_stage()
		_board.queue_redraw()


# ---------- 게임이 보낸 값 ----------

func seats() -> Array:
	return header.info.get("seats", [])


func active() -> int:
	var index := int(header.info.get("active", -1))
	return index if index >= 0 and index < mini(SEATS, seats().size()) else -1


func is_active(index: int) -> bool:
	return index >= 0 and index == active()


func turn_text() -> String:
	return "" if active() < 0 else "현재 %s 차례" % seats()[active()].get("name", "")


## 이번 홀에서 얻은 점수. 점수가 없는 게임은 안 보내면 빨간 칸도 없어요.
func turn_score() -> String:
	return str(header.info.get("turn_score", ""))


func mulligan_total() -> int:
	return clampi(int(header.info.get("mulligan_total", 0)), 0, 3)


func mulligan_left() -> int:
	return clampi(int(header.info.get("mulligan_left", 0)), 0, mulligan_total())


func first_hole() -> int:
	return 9 if header.info.get("holes", 9) == 18 and header.info.get("hole", 0) >= 9 else 0


func results(player: int, hole: int) -> Array:
	var cells: Array = seats()[player].get("cells", [])
	return cells[hole] if hole >= 0 and hole < cells.size() else []


# ---------- 자리 ----------

func player_rect(index: int) -> Rect2:
	if index < 0 or index >= SEATS:
		return Rect2()
	var height := (stage.size.y - STRIP - ROW_GAP * 2.0) / 2.0
	return Rect2(_side(index % 2 == 1), stage.position.y + (height + ROW_GAP) * (index / 2), CARD_WIDTH, height)


func strip_rect(right: bool) -> Rect2:
	return Rect2(_side(right), stage.end.y - STRIP, CARD_WIDTH, STRIP)


func _side(right: bool) -> float:
	return stage.get_center().x * 2.0 - CARD_X - CARD_WIDTH if right else CARD_X


func table_rect(index: int) -> Rect2:
	var box := player_rect(index)
	return Rect2(box.position + Vector2(12, HEAD), box.size - Vector2(24, HEAD + 12))


func hole_rect(index: int, i: int) -> Rect2:
	var table := table_rect(index)
	return Rect2(table.position + Vector2(i % 3, i / 3) * table.size / 3.0, table.size / 3.0)


# ---------- 그리기 ----------

## 긴 글자는 옆 칸을 가리지 않게 줄여요.
static func fit_text(font: Font, text: String, width: float, maximum: int) -> int:
	var size := maximum
	while size > 1 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
		size -= 1
	return size


func _text(rect: Rect2, text: String, maximum: int, color: Color, align := HORIZONTAL_ALIGNMENT_CENTER, bold := false) -> void:
	var font: Font = _bold if bold else ThemeDB.fallback_font
	var size := fit_text(font, text, rect.size.x, maximum)
	_board.draw_string(font, Vector2(rect.position.x, rect.get_center().y + size * 0.36), text, align, rect.size.x, size, color)


static func _panel(fill: Color, border: Color, width: int, radius := 18) -> StyleBoxFlat:
	var panel := StyleBoxFlat.new()
	panel.bg_color = fill
	panel.border_color = border
	panel.set_border_width_all(width)
	panel.set_corner_radius_all(radius)
	return panel


func _draw_old_stage() -> void:
	var draw_stage: Callable = header.info.get("draw_stage", Callable())
	if not view.available() and draw_stage.is_valid():
		draw_stage.call(_board, center())


func _draw_board() -> void:
	_draw_old_stage()
	for i in SEATS:
		_draw_card(i)
	if active() >= 0:
		_draw_turn(strip_rect(false))
	if mulligan_total() > 0:
		_draw_mulligan(strip_rect(true))


func _draw_card(index: int) -> void:
	var box := player_rect(index)
	var pos := box.position
	var seated := index < seats().size()
	var now := is_active(index)
	var border := Color.GOLD if now else (Color(0.36, 0.46, 0.57) if seated else Color(0.3, 0.37, 0.46, 0.7))
	_board.draw_style_box(_panel(Color(0.07, 0.13, 0.22) if now else Color(0.06, 0.08, 0.14), border, 6 if now else 2), box)
	if seated:
		var player: Dictionary = seats()[index]
		var half: bool = header.info.get("holes", 9) == 18
		ShowFace.draw(_board, player.get("face", ""), pos + Vector2(58, 50), 27, header.pose if now else "idle",
			header.motion_time, Transform2D.IDENTITY, player.get("color", ShowTheme.current.player_color(index)))
		_text(Rect2(pos + Vector2(112, 18), Vector2(200 if half else 290, 58)), str(player.get("name", "")), 44, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
		if half:
			_text(Rect2(pos + Vector2(314, 18), Vector2(90, 58)), "전반" if first_hole() == 0 else "후반", 28, BLUE)
		_text(Rect2(box.end.x - 164, pos.y + 18, 148, 58), "%d WIN" % player.get("win", 0), 40, Color.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		_board.draw_arc(pos + Vector2(58, 46), 28, 0, TAU, 48, Color(GREY, 0.6), 2.0, true)
	_draw_table(index, seated, now)


func _draw_table(index: int, seated: bool, now: bool) -> void:
	var table := table_rect(index)
	var line := Color(0.62, 0.74, 0.88, 0.75 if seated else 0.3)
	_board.draw_rect(table, Color(0.02, 0.04, 0.09, 0.75))
	for i in 9:
		var hole := first_hole() + i
		_draw_hole(hole_rect(index, i), hole + 1, results(index, hole) if seated else [], seated,
			now and hole == int(header.info.get("hole", -1)))
	for k: int in [1, 2]:
		var at := table.position + table.size * k / 3.0
		_board.draw_line(Vector2(at.x, table.position.y), Vector2(at.x, table.end.y), line, 1.5)
		_board.draw_line(Vector2(table.position.x, at.y), Vector2(table.end.x, at.y), line, 1.5)
	_board.draw_rect(table, Color(0.75, 0.85, 0.96, 1.0 if seated else 0.4), false, 2.5)


## 홀 번호는 칸을 통째로 칠하고, 옆에 그 홀의 결과를 써요.
func _draw_hole(box: Rect2, number: int, values: Array, seated: bool, now: bool) -> void:
	var tile := Rect2(box.position + Vector2(2, 2), Vector2(NUMBER_WIDTH - 4, box.size.y - 4))
	_board.draw_rect(tile, (Color.GOLD if now else BLUE) if seated else Color(0.2, 0.27, 0.36))
	_text(tile, str(number), mini(42, int(box.size.y * 0.55)), Color.BLACK if seated else GREY, HORIZONTAL_ALIGNMENT_CENTER, true)
	var area := Rect2(box.position + Vector2(NUMBER_WIDTH, 0), box.size - Vector2(NUMBER_WIDTH, 0))
	if values.is_empty() or (drawer.is_valid() and drawer.call(_board, area, values)):
		return
	var width := area.size.x / values.size()
	for i in values.size():
		var slot := Rect2(area.position + Vector2(width * i, 0), Vector2(width, area.size.y))
		if i > 0:
			_board.draw_line(slot.position + Vector2(0, 14), Vector2(slot.position.x, slot.end.y - 14), Color(1, 1, 1, 0.3), 1.5)
		_text(slot.grow_individual(-7, 0, -7, 0), str(values[i]), mini(RESULT_FONT, int(box.size.y * 0.72)), Color.WHITE)


## 왼쪽 아래: 손가락 + "현재 ○○ 차례" + 이번 홀 점수
func _draw_turn(box: Rect2) -> void:
	var time := header.motion_time  # 연출 끄기면 멈춘 그림
	for i in 4:  # 밖으로 번지는 빛
		_board.draw_style_box(_panel(Color(1, 0.8, 0.1, 0.125 + 0.025 * sin(time * 4.0)), Color.WHITE, 0, 22 + i * 4), box.grow(3 + i * 3))
	_board.draw_style_box(_panel(Color(1.0, 0.86, 0.0), Color.WHITE, 4, 20), box)
	_draw_hand(Vector2(box.position.x + 65 + 4.0 * sin(time * 5.0), box.get_center().y))
	var plate := Rect2(box.end.x - 138, box.position.y + 11, 126, box.size.y - 22)
	var scored := turn_score() != ""
	var left := box.position.x + 124
	_text(Rect2(left, box.position.y, (plate.position.x - 12 if scored else box.end.x - 24) - left, box.size.y), turn_text(), 44, INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	if scored:
		_board.draw_style_box(_panel(RED, RED, 0, 14), plate)
		var pop := 1.0 + 0.25 * (maxf(0.0, 1.0 - _burst / 0.35) if Fx.on() else 0.0)
		_text(plate, turn_score(), int(92 * pop), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)
	if not Fx.on():
		return
	var around := (box.size.x + box.size.y) * 2.0
	for i in 14:
		_star(_on_border(box, fmod(around * i / 14.0 + time * 40.0, around)), 6.0 + 9.0 * absf(sin(time * 3.0 + i * 1.7)), Color(1, 1, 0.85))
	if scored and _burst < 0.9:
		var t := _burst / 0.9
		for i in 26:
			var far := (60.0 + (i * 37 % 90)) * (1.0 - pow(1.0 - t, 3.0))
			_star(plate.get_center() + Vector2.from_angle(TAU * i / 26.0) * far * Vector2(1.5, 1.0), 15.0 - 13.0 * t,
				[Color.WHITE, Color(1, 0.9, 0.3), Color(0.4, 0.95, 1.0)][i % 3])


## 오른쪽 아래: 고른 수만큼만 동그라미를 그려요. 쓴 것은 빈 동그라미가 돼요.
func _draw_mulligan(box: Rect2) -> void:
	_board.draw_style_box(_panel(Color(0.06, 0.08, 0.14), Color(0.36, 0.46, 0.57), 2), box)
	_text(Rect2(box.position + Vector2(24, 0), Vector2(270, box.size.y)), "MULLIGAN", 48, Color.GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	for i in mulligan_total():
		var at := Vector2(box.end.x - 56 - (mulligan_total() - 1 - i) * 86, box.get_center().y)
		var left := i < mulligan_left()
		if left:
			_board.draw_circle(at, 37, Color.GOLD, true, -1, true)
		else:
			_board.draw_arc(at, 36, 0, TAU, 48, Color(GREY, 0.7), 2.5, true)
		_text(Rect2(at - Vector2(37, 37), Vector2(74, 74)), str(i + 1), 50, INK if left else Color(GREY, 0.7), HORIZONTAL_ALIGNMENT_CENTER, true)


## 네모 둘레를 따라 d만큼 간 자리
static func _on_border(box: Rect2, d: float) -> Vector2:
	if d < box.size.x:
		return box.position + Vector2(d, 0)
	d -= box.size.x
	if d < box.size.y:
		return Vector2(box.end.x, box.position.y + d)
	d -= box.size.y
	if d < box.size.x:
		return box.end - Vector2(d, 0)
	return Vector2(box.position.x, box.end.y - (d - box.size.x))


func _star(at: Vector2, r: float, color: Color) -> void:
	var star := PackedVector2Array()
	for i in 8:
		star.append(at + Vector2.from_angle(TAU * i / 8.0 - PI / 2.0) * (r if i % 2 == 0 else r * 0.3))
	_board.draw_colored_polygon(star, color)


## 오른쪽을 가리키는 손 (글꼴에 손 그림이 없는 PC에서도 보이게 직접 그려요)
func _draw_hand(at: Vector2) -> void:
	for outline in [true, false]:
		var g := 4.0 if outline else 0.0
		var skin := INK if outline else Color.WHITE
		_capsule(at + Vector2(-8, -12), at + Vector2(38, -12), 9.0 + g, skin)   # 집게손가락
		_capsule(at + Vector2(-20, -10), at + Vector2(-2, -29), 8.0 + g, skin)  # 엄지
		_capsule(at + Vector2(-20, 2), at + Vector2(-20, 14), 18.0 + g, skin)   # 손바닥
		for i in 3:
			_capsule(at + Vector2(-10, 4 + i * 13), at + Vector2(12 - i * 3, 4 + i * 13), 7.0 + g, skin)
	for i in 3:
		_board.draw_line(at + Vector2(-8, -2 + i * 13), at + Vector2(14 - i * 3, -2 + i * 13), INK, 3.0, true)
	_board.draw_style_box(_panel(RED, RED, 0, 4), Rect2(at + Vector2(-48, -18), Vector2(14, 50)))


func _capsule(a: Vector2, b: Vector2, r: float, color: Color) -> void:
	_board.draw_line(a, b, color, r * 2.0, true)
	_board.draw_circle(a, r, color, true, -1, true)
	_board.draw_circle(b, r, color, true, -1, true)
