class_name TurnHeader
extends CanvasLayer
## 모니터의 "차례 카드" 층이에요: 캐릭터 크게 + 이름표(선수색 테두리) + "○○ 차례예요!"(1.8초)
## + 이번 차례 결과 칸 + 합 + 모두의 점수 줄. 차례가 바뀌면 옆에서 쓱 들어와요(0.55초).
## 세로 화면은 위아래로, 가로 화면은 왼쪽 카드 + 오른쪽 점수 줄로 놓아요. (fit)
## 캐릭터 그리기는 ShowFace.drawer 로 게임이 바꿔 끼워요.
##
## show_turn() 에 넘기는 값 (Dictionary, 없는 칸은 비워 둬도 돼요):
##   face   캐릭터 이름표 (ShowFace 가 알아봐요)        name  선수 이름
##   color  선수 색                                    sub   맨 위 줄 (예: "3번 홀 / 9홀 · 아마추어")
##   hint   카드 아래 한 줄 (예: "남은 기회 2번")        cell_count  결과 칸 수 (0 이면 칸과 합을 안 그려요)
##   cells  칸에 쓸 글 목록                             sum   합 글자
##   turn_score  가로 화면 왼쪽 아래 빨간 칸의 "이번 홀 점수" (없으면 칸도 없어요)
##   rows   모두의 점수 줄: [{name, color, text, chips: [{color, stripe}]}]    active  지금 차례 줄 번호

signal info_changed

const INTRO_SECONDS := 1.8
const SLIDE_SECONDS := 0.55

var area := Rect2(40, 170, 1000, 870)
var wide := false
var info: Dictionary = {}
var pose := "idle"
var slide := 1.0          ## 0 = 화면 밖, 1 = 제자리
var count := CountUp.new()
var _pose_left := 0.0
var _intro_left := 0.0
var _time := 0.0
var motion_time: float:
	get:
		return _time if Fx.on() else 0.0
var _board := Node2D.new()
var _tween: Tween


func _init() -> void:
	layer = 2
	_board.draw.connect(_draw_board)
	add_child(_board)


## 자리를 정해요. 가로가 아주 길면 가로 화면 모양으로 그려요.
func fit(rect: Rect2) -> void:
	area = rect
	wide = rect.size.x > rect.size.y * 1.5
	_board.position = rect.position
	_board.queue_redraw()


## 새 차례: 캐릭터가 옆에서 쓱 들어오고 "○○ 차례예요!" 가 1.8초 보여요.
func show_turn(new_info: Dictionary) -> void:
	info = new_info
	info_changed.emit()
	pose = "idle"
	_pose_left = 0.0
	count.stop()
	_intro_left = INTRO_SECONDS if str(info.get("name", "")) != "" else 0.0
	slide = 1.0
	if _tween:
		_tween.kill()
		_tween = null
	if Fx.on() and is_inside_tree():
		slide = 0.0
		_tween = create_tween()
		_tween.tween_property(self, "slide", 1.0, SLIDE_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_board.queue_redraw()


## 차례는 그대로, 글자와 점수만 새로 고쳐요
func update_info(new_info: Dictionary) -> void:
	info = new_info
	info_changed.emit()
	_board.queue_redraw()


## 잠깐 다른 표정 (happy, sad, head)
func react(new_pose: String, seconds := 2.4) -> void:
	pose = new_pose
	_pose_left = seconds


## 점수가 하나씩 날아와 합에 더해져요
func count_up(values: Array, seconds: float) -> void:
	count.start(self, values, seconds)


func clear() -> void:
	info = {}
	info_changed.emit()
	count.stop()
	_board.queue_redraw()


func is_empty() -> bool:
	return str(info.get("name", "")) == "" and info.get("rows", []).is_empty()


func intro_seconds_left() -> float:
	return _intro_left


func _process(delta: float) -> void:
	_time += delta
	_intro_left = maxf(0.0, _intro_left - delta)
	if _pose_left > 0.0:
		_pose_left -= delta
		if _pose_left <= 0.0:
			pose = "idle"
	if visible and not info.is_empty():
		_board.queue_redraw()


# ---------- 그리기 ----------

func _text(at: Vector2, width: float, text: String, size: int, color: Color, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	var font := ThemeDB.fallback_font
	_board.draw_string_outline(font, at, text, align, width, size, 10, Color.BLACK)
	_board.draw_string(font, at, text, align, width, size, color)


func _draw_board() -> void:
	if info.is_empty():
		return
	var theme := ShowTheme.current
	var width := 900.0 if wide else area.size.x
	var color: Color = info.get("color", theme.player_color(0))
	var name_text := str(info.get("name", ""))
	_text(Vector2(0, 44), width, str(info.get("sub", "")), 40, theme.accent)
	var cell_top := 0.0
	var sum_y := 0.0
	if name_text != "":
		cell_top = _draw_card(width, color, name_text)
	if int(info.get("cell_count", 0)) > 0:
		sum_y = _draw_cells(width, cell_top if cell_top > 0.0 else 100.0, color)
	_draw_rows(width)


## 캐릭터와 이름표. 돌려주는 값: 이 아래에서 결과 칸이 시작하는 y
func _draw_card(width: float, color: Color, name_text: String) -> float:
	var r := 80.0 if wide else 95.0
	var face := Vector2(r * 1.6, 70.0 + r * 1.1)
	face.x -= (1.0 - slide) * (face.x + r * 2.5)
	var motion := _time if Fx.on() else 0.0
	ShowFace.draw(_board, str(info.get("face", "")), face, r, pose, motion, Transform2D.IDENTITY, color)
	var tag := Rect2(face.x + r * 1.5, face.y - r * 0.85, width - r * 3.4, r * 1.1)
	var box := StyleBoxFlat.new()
	box.bg_color = color.darkened(0.65)
	box.border_color = color
	box.set_border_width_all(5)
	box.set_corner_radius_all(20)
	_board.draw_style_box(box, tag)
	_text(tag.position + Vector2(0, tag.size.y * 0.72), tag.size.x, name_text, 60, Color.WHITE)
	var line_y := tag.end.y + 56.0
	if _intro_left > 0.0:
		var pulse := 1.0 + (0.04 * sin(_time * 10.0) if Fx.on() else 0.0)
		_text(Vector2(tag.position.x, line_y), tag.size.x, "%s 차례예요!" % name_text, int(46 * pulse), Color(1, 0.86, 0.3))
	else:
		_text(Vector2(tag.position.x, line_y), tag.size.x, str(info.get("hint", "")), 40, Color(0.85, 0.92, 1.0))
	return face.y + r * 1.0 + 40.0


## 이번 차례 결과 칸 + 합. 돌려주는 값: 합 글자의 y
func _draw_cells(width: float, top: float, color: Color) -> float:
	var cells: Array = info.get("cells", [])
	var n := int(info.get("cell_count", 0))
	var gap := 24.0
	var slot_w := minf(300.0, (width - 40.0 - gap * (n - 1)) / n)
	var slot_h := 110.0 if wide else 140.0
	var left := (width - (slot_w * n + gap * (n - 1))) / 2.0
	var filled := cells.size()
	for i in n:
		var slot := Rect2(left + i * (slot_w + gap), top, slot_w, slot_h)
		_board.draw_rect(slot, Color(0, 0, 0, 0.45))
		_board.draw_rect(slot, color if i == filled else Color(1, 1, 1, 0.25), false, 6.0)
		if i < filled:
			_text(slot.position + Vector2(0, slot_h * 0.68), slot_w, str(cells[i]), 72, Color.WHITE)
		else:
			_text(slot.position + Vector2(0, slot_h * 0.66), slot_w, str(i + 1), 56, Color(1, 1, 1, 0.3))
	var sum_y := top + slot_h + (74.0 if wide else 88.0)
	var counting := count.running()
	var sum_text := str(info.get("sum", ""))
	if counting:
		sum_text = "합 %d" % count.shown_sum()
	_text(Vector2(0, sum_y), width, sum_text, 92 if counting else 72, ShowTheme.current.accent)
	if counting:  # 날아가는 점수
		for i in count.values.size():
			var t := clampf(count.t - i, 0.0, 1.0)
			if t > 0.0 and t < 1.0:
				var from := Vector2(left + (i % n) * (slot_w + gap) + slot_w / 2.0, top + slot_h / 2.0)
				var at := from.lerp(Vector2(width / 2.0, sum_y - 30.0), t * t)
				_board.draw_circle(at, 62.0 - 18.0 * t, Color(0.85, 0.5, 0.05, 0.95))
				_text(at + Vector2(-80, 18), 160, "+%d" % count.values[i], 48, Color.WHITE)
	return sum_y


## 모두의 점수 줄 (지금 차례 줄은 선수색으로 칠해요). 가로 화면에서는 오른쪽에.
func _draw_rows(card_width: float) -> void:
	var rows: Array = info.get("rows", [])
	if rows.is_empty():
		return
	var active := int(info.get("active", -1))
	var x := 960.0 if wide else 0.0
	var w := area.size.x - x
	var y0 := 24.0 if wide else (area.size.y - rows.size() * 64.0 - 6.0)
	for i in rows.size():
		var row: Dictionary = rows[i]
		var row_color: Color = row.get("color", Color.WHITE)
		var rect := Rect2(x, y0 + i * 64.0, w, 58.0)
		_board.draw_rect(rect, Color(row_color, 0.32) if i == active else Color(1, 1, 1, 0.07))
		if i == active:
			_board.draw_rect(rect, row_color, false, 3.0)
		_text(rect.position + Vector2(16, 44), 260, str(row.get("name", "")), 40, row_color, HORIZONTAL_ALIGNMENT_LEFT)
		var chips: Array = row.get("chips", [])
		var chip_x := rect.position.x + 290.0
		var room := int((w - 290.0 - 200.0) / 34.0)
		for c in mini(chips.size(), maxi(room, 0)):
			_draw_chip(Vector2(chip_x + c * 34.0 + 15.0, rect.position.y + 29.0), chips[c])
		_text(Vector2(rect.end.x - 190.0, rect.position.y + 44), 176, str(row.get("text", "")), 40, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)


## 작은 공 그림 하나 (색 + 줄무늬)
func _draw_chip(at: Vector2, chip: Dictionary) -> void:
	var color: Color = chip.get("color", Color.WHITE)
	_board.draw_circle(at, 15.0, Color.BLACK)
	_board.draw_circle(at, 13.0, color)
	if chip.get("stripe", false):
		_board.draw_rect(Rect2(at.x - 13.0, at.y - 5.0, 26.0, 10.0), Color.WHITE)
		_board.draw_arc(at, 13.0, 0, TAU, 24, Color.BLACK, 1.5)
	_board.draw_circle(at + Vector2(-4, -4), 3.0, Color(1, 1, 1, 0.6))
