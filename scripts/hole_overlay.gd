class_name HoleOverlay
extends CanvasLayer
## 홀이 끝나면 스코어카드를 크게 보여 주는 화면이에요.
## 정해진 시간(기본 5초)이 지나면 finished 방송을 하고 사라져요. (자동으로 다음 홀로)
## 가로(1920×1080) / 세로(1080×1920) 모두 맞춰요. 축하 화면(Celebration) 바로 아래 층이에요.

## 보여 주는 시간이 다 됐어요
signal finished

const GOLD := Color(1, 0.82, 0.35)

var SCREEN := Vector2(1080, 1920)
var _dim := ColorRect.new()
var _title := Label.new()
var _sub := Label.new()
var _reason := Label.new()
var _card := ScoreCard.new()
var _count := Label.new()
var _left := 0.0
var _active := false
var _tail := ""
var _tournament: Tournament
var _players: Array = []


func _ready() -> void:
	layer = 7
	visible = false
	_dim.color = Color(0.02, 0.05, 0.04, 0.94)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)
	_style_label(_title, 72, GOLD)
	_style_label(_sub, 44, Color(1, 0.97, 0.88))
	_style_label(_count, 36, Color(0.75, 0.9, 0.8))
	_style_label(_reason, 34, Color(1, 0.85, 0.4))
	add_child(_title)
	add_child(_sub)
	add_child(_reason)
	add_child(_card)
	add_child(_count)


## 결과를 보여 줘요.
## title = 큰 제목 ("3홀 결과"), sub = 설명 ("곰돌이 승리!"), tail = 아래 글씨 앞부분 ("다음 홀까지")
func show_result(title: String, sub: String, t: Tournament, players: Array,
		seconds := 5.0, tail := "다음 홀까지", highlight := true, reason := "") -> void:
	_card.show_current = highlight  # 방금 끝난 홀을 금색으로 (최종 결과에서는 안 해요)
	_title.text = title
	_sub.text = sub
	_reason.text = reason  # "왜 이겼나" 한 줄 (없으면 빈 글씨)
	_tail = tail
	_tournament = t
	_players = players
	_left = seconds
	_active = true
	visible = true
	_layout()
	_update_count()
	_dim.modulate.a = 0.0
	_card.modulate.a = 0.0
	_card.scale = Vector2.ONE * 0.9
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_dim, "modulate:a", 1.0, 0.3)
	tween.tween_property(_card, "modulate:a", 1.0, 0.4)
	tween.tween_property(_card, "scale", Vector2.ONE, 0.5) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func dismiss() -> void:
	_active = false
	visible = false


func fit_screen(screen: Vector2) -> void:
	SCREEN = screen
	_dim.size = screen
	if visible:
		_layout()


func _process(delta: float) -> void:
	if not _active:
		return
	_left -= delta
	_update_count()
	if _left <= 0.0:
		_active = false
		visible = false
		finished.emit()


func _update_count() -> void:
	_count.text = "%s %d초" % [_tail, maxi(ceili(_left), 0)] if _tail != "" else ""


## 제목 → 큰 스코어카드 → 남은 시간 순서로, 화면 가운데에 놓아요.
func _layout() -> void:
	_dim.size = SCREEN
	var landscape := SCREEN.x > SCREEN.y
	var width := minf(SCREEN.x - 80.0, 1700.0)
	var lh := 56.0 if landscape else 50.0
	if _tournament != null and _tournament.holes_total <= ScoreCard.COLUMNS:
		lh = 70.0 if landscape else 62.0  # 9홀은 줄이 하나라 더 크게
	_card.setup(_tournament, _players, width, lh)
	_card.pivot_offset = _card.size / 2.0
	var total_h := 90.0 + 70.0 + (52.0 if _reason.text != "" else 0.0) + _card.size.y + 30.0 + 60.0
	var top := maxf((SCREEN.y - total_h) / 2.0, 20.0)
	_place(_title, Rect2(0, top, SCREEN.x, 90))
	_place(_sub, Rect2(40, top + 92, SCREEN.x - 80, 60))
	var extra := 52.0 if _reason.text != "" else 0.0  # 이긴 이유 한 줄 자리
	_place(_reason, Rect2(40, top + 150, SCREEN.x - 80, 48))
	_card.position = Vector2((SCREEN.x - width) / 2.0, top + 170 + extra)
	_place(_count, Rect2(0, top + 170 + extra + _card.size.y + 24, SCREEN.x, 56))
	_reason.add_theme_font_size_override("font_size", 34 if landscape else 28)
	_title.add_theme_font_size_override("font_size", 72 if landscape else 60)
	_sub.add_theme_font_size_override("font_size", 44 if landscape else 36)


func _place(control: Control, rect: Rect2) -> void:
	control.position = rect.position
	control.size = rect.size


func _style_label(label: Label, font_size: int, color: Color) -> void:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("outline_size", 10)
	label.add_theme_color_override("font_outline_color", Color(0.2, 0.1, 0))
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
