class_name ResultCards
extends CanvasLayer
## 홀이 끝난 뒤의 스코어카드(위에서 쿵 떨어져요)와, 마지막 우승 화면(트로피 + 도는 햇살 + 폭죽 + 꽃가루).
## 게임 규칙은 몰라도 돼요. 아래처럼 "표 데이터(Dictionary)" 만 넘겨요.
##
## 스코어카드 show_card({
##   "title": "3번 홀 결과 · 아마추어", "holes": 9, "score_title": "점수",
##   "players": [{"name": "펭귄", "color": Color, "face": "penguin",
##                "cells": ["3", "4", ""],        # 홀마다 칸에 쓸 글 (아직 안 한 홀은 "")
##                "wins": [0],                    # 홀 승자인 홀 번호(0부터) → 금색 동그라미
##                "winner": true,                 # 이번 홀 1등이면 줄이 반짝
##                "score": "2"}]})                # 맨 오른쪽 점수
## 홀 동점은 player.tied, 마지막 동점은 아래 표의 tie를 true로 보내요.
## 우승 화면 show_champion({
##   "subtitle": "아마추어 · 9홀", "title": "우승!",   # title 이 없으면 우승자 수에 따라 "우승!" / "공동 우승!"
##   "winners": [{"name": "펭귄", "color": Color, "face": "penguin"}],
##   "lines": ["펭귄 5점", "문어 3점"], "footer": "새 기록이에요!"})

const CARD_WIDTH := 1020.0

var screen := Vector2(1080, 1920)
var data: Dictionary = {}
var mode := ""  ## "" 없음, "card" 스코어카드, "champion" 우승
var drop := 1.0          ## 카드가 내려온 정도 (0 = 화면 위, 1 = 제자리)
var particles := Particles.new()
var _dim := ColorRect.new()
var _board := Node2D.new()
var _time := 0.0
var _next_firework := 0.0
var _tween: Tween


func _init() -> void:
	layer = 7  # 아래 버튼(9)은 이 위에 보여요
	visible = false
	_dim.color = Color(0.02, 0.03, 0.03)  # 점수표와 우승 화면 뒤로 무대가 비치지 않게 해요
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.size = Vector2(2000, 2000)
	add_child(_dim)
	_board.draw.connect(_draw_board)
	add_child(_board)
	add_child(particles)


func fit(new_screen: Vector2) -> void:
	screen = new_screen
	_board.queue_redraw()


func show_card(card: Dictionary) -> void:
	_open("card", card)
	if Fx.on() and is_inside_tree():
		drop = 0.0
		_tween = create_tween()
		_tween.tween_property(self, "drop", 1.0, 0.7).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func show_champion(champion: Dictionary) -> void:
	_open("champion", champion)


func _open(new_mode: String, new_data: Dictionary) -> void:
	hide_now()
	data = new_data
	mode = new_mode
	visible = true
	drop = 1.0
	_next_firework = 0.0
	_board.queue_redraw()


func hide_now() -> void:
	if _tween:
		_tween.kill()
		_tween = null
	mode = ""
	visible = false
	particles.clear()


func _process(delta: float) -> void:
	if mode == "":
		return
	if Fx.on():
		_time += delta
		if mode == "champion" and not data.get("tie", false):
			_next_firework -= delta
			if _next_firework <= 0.0:
				_next_firework = 0.6 / maxf(Fx.amount(), 0.1)
				particles.firework(Vector2(randf_range(0.12, 0.88) * screen.x, randf_range(0.08, 0.4) * screen.y), int(30 * minf(Fx.amount(), 1.5)))
				particles.confetti(screen.x, int(18 * Fx.amount()))
	_board.queue_redraw()


func _text(at: Vector2, width: float, text: String, size: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	_board.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, width, size, 8, Color.BLACK)
	_board.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, width, size, color)


func _draw_board() -> void:
	if mode == "card":
		_draw_card()
	elif mode == "champion":
		_draw_champion()


## 스코어카드: 18홀이면 OUT / IN 두 줄. 홀 승자 칸은 금색 동그라미, 이번 홀 1등 줄은 반짝.
func _draw_card() -> void:
	var theme := ShowTheme.current
	var players: Array = data.get("players", [])
	var holes := int(data.get("holes", 9))
	var blocks := 2 if holes > 9 else 1
	var count := players.size()
	var row := 80.0
	var block_height := 60.0 + count * row + 30.0
	var size := Vector2(CARD_WIDTH, 140.0 + blocks * block_height)
	var factor := minf(1.0, minf((screen.x - 20.0) / size.x, (screen.y - 180.0) / size.y))
	# 아래 버튼 자리(약 160)를 빼고 남은 곳의 가운데. drop 이 작으면 화면 위에 있어요.
	var origin := (screen - Vector2(0, 160) - size * factor) / 2.0
	origin.y = lerpf(-size.y * factor - 20.0, origin.y, drop)
	_board.draw_set_transform(origin, 0.0, Vector2(factor, factor))
	var gold := theme.accent
	var blue := Color(0.7, 0.85, 1.0)
	_board.draw_rect(Rect2(Vector2.ZERO, size), theme.bottom.darkened(0.4))
	_board.draw_rect(Rect2(Vector2.ZERO, size), gold, false, 6.0)
	_text(Vector2(0, 82), size.x, str(data.get("title", "")), 58, gold)
	var glow := 0.3 + 0.2 * sin(_time * 7.0)
	for block in blocks:
		var y := 120.0 + block * block_height
		_text(Vector2(10, y + 36), 190, "" if blocks == 1 else ["OUT", "IN"][block], 30, blue)
		for c in 9:
			if block * 9 + c < holes:
				_text(Vector2(200 + c * 76, y + 36), 76, str(block * 9 + c + 1), 30, blue)
		_text(Vector2(890, y + 36), 120, str(data.get("score_title", "점수")), 30, gold)
		for n in count:
			var player: Dictionary = players[n]
			var color: Color = player.get("color", Color.WHITE)
			var top := y + 55.0 + n * row
			var tied: bool = player.get("tied", false)
			var winner: bool = player.get("winner", false) and not tied
			_board.draw_rect(Rect2(14, top, size.x - 28, row - 8), Color(1.0, 0.75, 0.2, glow) if winner else (Color(0.45, 0.72, 1, 0.24) if tied else Color(1, 1, 1, 0.07)))
			ShowFace.draw(_board, str(player.get("face", "")), Vector2(46, top + 38), 20.0, "happy" if winner else "idle", _time,
				Transform2D(0.0, Vector2(factor, factor), 0.0, origin), color)
			_text(Vector2(76, top + (32 if tied else 48)), 135, str(player.get("name", "")), 30, color)
			if tied:
				_text(Vector2(76, top + 62), 135, "동점", 24, blue)
			var cells: Array = player.get("cells", [])
			var wins: Array = player.get("wins", [])
			for c in 9:
				var h := block * 9 + c
				if h >= holes or h >= cells.size() or str(cells[h]) == "":
					continue
				var x := 200.0 + c * 76
				if h in wins:
					_board.draw_circle(Vector2(x + 38, top + 36), 32, Color(0.75, 0.45, 0.05))
				_text(Vector2(x, top + 47), 76, str(cells[h]), 30, Color.WHITE)
			if block == 0 or blocks == 1:
				_text(Vector2(890, top + 52), 120, str(player.get("score", "")), 44, gold)
	_board.draw_set_transform(Vector2.ZERO)


func _trophy(at: Vector2, s: float) -> void:
	var gold := Color(1.0, 0.8, 0.2)
	var shade := Color(0.8, 0.55, 0.08)
	for side in [-1.0, 1.0]:  # 손잡이
		_board.draw_arc(at + Vector2(side * s * 0.62, -s * 0.42), s * 0.3, 0, TAU, 32, shade, s * 0.11, true)
	var cup := PackedVector2Array([at + Vector2(-s * 0.62, -s * 0.8), at + Vector2(s * 0.62, -s * 0.8)])
	for i in 13:
		var a := PI * i / 12.0
		cup.append(at + Vector2(cos(a) * s * 0.62, -s * 0.42 + sin(a) * s * 0.62))
	_board.draw_colored_polygon(cup, gold)
	_board.draw_rect(Rect2(at + Vector2(-s * 0.1, s * 0.15), Vector2(s * 0.2, s * 0.35)), shade)
	_board.draw_rect(Rect2(at + Vector2(-s * 0.42, s * 0.48), Vector2(s * 0.84, s * 0.16)), gold)
	_board.draw_rect(Rect2(at + Vector2(-s * 0.55, s * 0.64), Vector2(s * 1.1, s * 0.22)), Color(0.35, 0.18, 0.08))
	_board.draw_rect(Rect2(at + Vector2(-s * 0.4, -s * 0.72), Vector2(s * 0.1, s * 0.55)), Color(1, 1, 1, 0.4))


func _draw_champion() -> void:
	var tie: bool = data.get("tie", false)
	var accent := Color(0.7, 0.88, 1.0) if tie else ShowTheme.current.accent
	var tall := screen.y > screen.x
	var winners: Array = data.get("winners", [])
	var title := str(data.get("title", ""))
	if tie:
		title = "동점"
	elif title == "":
		title = "우승!" if winners.size() <= 1 else "공동 우승!"
	var h := screen.y
	_text(Vector2(0, h * 0.09), screen.x, str(data.get("subtitle", "")), 40, Color(0.75, 0.9, 1.0))
	var pulse := 1.0 if tie else 1.0 + 0.04 * sin(_time * 5.0)
	_text(Vector2(0, h * 0.21), screen.x, title, int((150 if tall else 100) * pulse), accent)
	if not tie:
		var cup_at := Vector2(screen.x / 2.0, h * 0.37)
		var s := h * (0.085 if tall else 0.11)
		for i in 12:
			var angle := TAU * i / 12.0 + _time * 0.4
			_board.draw_colored_polygon(PackedVector2Array([cup_at, cup_at + Vector2.from_angle(angle - 0.1) * s * 3.0,
				cup_at + Vector2.from_angle(angle + 0.1) * s * 3.0]), Color(1, 0.85, 0.3, 0.12))
		_trophy(cup_at, s)
	if not winners.is_empty():
		var slot := screen.x / winners.size()
		var r := minf(slot * 0.2, h * 0.07)
		for n in winners.size():
			var winner: Dictionary = winners[n]
			var color: Color = winner.get("color", Color.WHITE)
			var at := Vector2(slot * (n + 0.5), h * (0.42 if tie else (0.57 if tall else 0.56)))
			ShowFace.draw(_board, str(winner.get("face", "")), at, r, "idle" if tie else "happy", 0.0 if tie else _time, Transform2D.IDENTITY, color)
			_text(Vector2(slot * n, at.y + r * 1.9), slot, str(winner.get("name", "")), int(maxf(34.0, minf(56.0, minf(r * 0.7, slot / 9.0)))), color)
			if tie and (winner.has("win") or winner.has("score")):
				var points := str(winner.get("score", "%s WIN" % winner.get("win", 0)))
				_text(Vector2(slot * n, at.y + r * 1.9 + 60), slot, points, 40, accent)
	var lines: Array = data.get("lines", [])
	var line_text := "   ".join(lines.map(func(line): return str(line)))
	_text(Vector2(0, h * (0.8 if tall else 0.79)), screen.x, line_text, 40, Color(0.75, 0.9, 1.0))
	_text(Vector2(0, h * (0.86 if tall else 0.86)), screen.x, str(data.get("footer", "")), 48, accent)
