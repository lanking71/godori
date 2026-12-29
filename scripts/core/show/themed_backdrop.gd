class_name ThemedBackdrop
extends MonitorBackdrop
## 2번 모니터의 배경 (다트·볼링 모니터처럼 화려한 바탕).
## 그리는 순서: 위 밝고 아래 어두운 그라데이션 → 장소 무늬(_draw_pattern) → 천천히 흔들리는 색 조명 4개
##   → 반짝 불빛 방울 30개 → 무대 상자 → 맥박 뛰는 네온 테두리.
## 색은 모두 ShowTheme.current 에서 와요. 장소 무늬는 theme.pattern 이름으로 고르거나,
## 이 클래스를 상속해서 _draw_pattern() 을 덮어써요.

const DOTS := 30

var _time := 0.0


func _process(delta: float) -> void:
	if Fx.on():
		_time += delta
		queue_redraw()


func _draw() -> void:
	var theme := ShowTheme.current
	var w := SCREEN.x
	var h := SCREEN.y
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), SCREEN, Vector2(0, h)]),
		PackedColorArray([theme.top, theme.top, theme.bottom, theme.bottom]))
	_draw_pattern()
	_draw_lights(theme)
	_draw_dots(theme)
	_draw_stage(theme)


## 장소 무늬. 게임이 덮어쓰면 이 안에서 마음대로 그려요 (SCREEN, STAGE, _time 을 쓸 수 있어요).
func _draw_pattern() -> void:
	match ShowTheme.current.pattern:
		"bricks":
			_pattern_bricks()
		"lane":
			_pattern_lane()
		"billiard":
			_pattern_billiard()
		"plain":
			pass
		_:
			_pattern_felt()


## 초록 펠트: 무대 뒤의 은은한 빛 (동그라미 여러 겹)
func _pattern_felt() -> void:
	var glow := ShowTheme.current.glow
	var center := STAGE.get_center()
	for i in range(12):
		draw_circle(center, 520.0 - i * 38.0, Color(glow, 0.03))


## 벽돌 벽 + 나무 판자 허리벽 (다트 바)
func _pattern_bricks() -> void:
	var w := SCREEN.x
	var h := SCREEN.y
	var wall := h * 0.72
	var row := 0
	for y in range(0, int(wall), 44):
		var shift := 60.0 if row % 2 else 0.0
		var column := 0
		for x in range(-60, int(w) + 60, 120):
			var tone := 0.055 + 0.04 * float((column * 7 + row * 5) % 4) / 4.0
			draw_rect(Rect2(x + shift, y, 114, 39), Color(0.75, 0.3, 0.2, tone))
			column += 1
		row += 1
	draw_rect(Rect2(0, wall, w, h - wall), Color(0.14, 0.075, 0.035))
	for x in range(0, int(w), 90):
		draw_line(Vector2(x, wall), Vector2(x, h), Color(0, 0, 0, 0.45), 4.0)
	draw_line(Vector2(0, wall), Vector2(w, wall), Color(ShowTheme.current.accent, 0.6), 8.0)


## 멀리 뻗는 원근 레인 + 가장자리 네온 (볼링장)
func _pattern_lane() -> void:
	var w := SCREEN.x
	var h := SCREEN.y
	var far_y := h * 0.22
	var lane := PackedVector2Array([Vector2(w * 0.38, far_y), Vector2(w * 0.62, far_y), Vector2(w * 1.02, h), Vector2(-w * 0.02, h)])
	var far := Color(0.1, 0.06, 0.05)
	var near := Color(0.24, 0.13, 0.07)
	draw_polygon(lane, PackedColorArray([far, far, near, near]))
	for i in range(1, 8):
		draw_line(lane[0].lerp(lane[1], i / 8.0), lane[3].lerp(lane[2], i / 8.0), Color(0, 0, 0, 0.3), 3.0)
	for side in [[0, 3], [1, 2]]:
		draw_line(lane[side[0]], lane[side[1]], Color(ShowTheme.current.neon, 0.25), 14.0, true)
		draw_line(lane[side[0]], lane[side[1]], Color(ShowTheme.current.neon.lightened(0.4), 0.8), 3.0, true)


## 당구장: 짙은 나무 벽 + 가운데 초록 펠트 빛 + 당구대 위 노란 등 3개
func _pattern_billiard() -> void:
	var w := SCREEN.x
	var h := SCREEN.y
	for x in range(0, int(w), 110):
		draw_rect(Rect2(x, 0, 104, h), Color(0.2, 0.1, 0.05, 0.35 if (x / 110) % 2 == 0 else 0.22))
		draw_line(Vector2(x, 0), Vector2(x, h), Color(0, 0, 0, 0.4), 3.0)
	var center := STAGE.get_center()
	for i in range(10):
		draw_circle(center, 560.0 - i * 50.0, Color(ShowTheme.current.glow, 0.035))
	for i in 3:
		var at := Vector2(w * (0.2 + 0.3 * i), h * 0.1)
		var lamp := Color(1.0, 0.88, 0.4)
		draw_line(Vector2(at.x, -10), at - Vector2(0, 14), Color(0, 0, 0, 0.6), 4.0)
		draw_rect(Rect2(at.x - 120, at.y - 14, 240, 26), Color(lamp, 0.55))
		draw_rect(Rect2(at.x - 120, at.y - 14, 240, 26), Color(lamp, 0.9), false, 3.0)
		draw_polygon(PackedVector2Array([at + Vector2(-120, 12), at + Vector2(120, 12), at + Vector2(260, h * 0.55), at + Vector2(-260, h * 0.55)]),
			PackedColorArray([Color(lamp, 0.12), Color(lamp, 0.12), Color(lamp, 0.0), Color(lamp, 0.0)]))


func _draw_lights(theme: ShowTheme) -> void:
	var w := SCREEN.x
	var h := SCREEN.y
	for i in 4:
		var from := Vector2(w * (0.14 + 0.24 * i), -20)
		var aim := from.x + sin(_time * 0.35 + i * 1.7) * w * 0.2
		var color := theme.light_color(i)
		draw_polygon(PackedVector2Array([from, Vector2(aim - w * 0.12, h * 0.8), Vector2(aim + w * 0.12, h * 0.8)]),
			PackedColorArray([Color(color, 0.17), Color(color, 0.0), Color(color, 0.0)]))
		draw_circle(from + Vector2(0, 36), 17, color)
		draw_circle(from + Vector2(0, 36), 38, Color(color, 0.2))


func _draw_dots(theme: ShowTheme) -> void:
	for i in DOTS:
		var at := Vector2(fposmod(i * 397.3, SCREEN.x), fposmod(i * 211.7, SCREEN.y * 0.9) + 10)
		var bright := 0.5 + 0.5 * sin(_time * (0.6 + (i % 5) * 0.25) + i)
		draw_circle(at, 5.0 + 9.0 * bright, Color(theme.light_color(i), 0.03 + 0.07 * bright))


func _draw_stage(theme: ShowTheme) -> void:
	var stage := StyleBoxFlat.new()
	stage.bg_color = Color(0, 0, 0, theme.stage_dark)
	stage.border_color = Color(theme.accent, 0.6)
	stage.set_border_width_all(2)
	stage.set_corner_radius_all(24)
	draw_style_box(stage, STAGE)
	var pulse := 0.75 + 0.25 * sin(_time * 2.0)
	var frame := Rect2(Vector2(14, 14), SCREEN - Vector2(28, 28))
	draw_rect(frame, Color(theme.neon, 0.18 * pulse), false, 14.0)
	draw_rect(frame, Color(theme.neon.lightened(0.4), 0.8 * pulse), false, 3.0)
