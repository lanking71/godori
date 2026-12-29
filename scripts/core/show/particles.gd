class_name Particles
extends Node2D
## 폭죽, 꽃가루, 번개, 화면 번쩍, 금빛 폭발을 그리는 판.

var items: Array = []
var _bolts: Array = []   ## [점들, 남은 시간]
var _flash := Color(0, 0, 0, 0)
var _flash_area := Vector2.ZERO
var _rings: Array = []   ## [가운데, 지난 시간]


func clear() -> void:
	items.clear()
	_bolts.clear()
	_rings.clear()
	_flash.a = 0.0
	queue_redraw()


func _add(kind: String, at: Vector2, velocity: Vector2, color: Color, life: float, size: float, gravity: float) -> void:
	items.append({"kind": kind, "at": at, "v": velocity, "color": color, "life": life, "max": life,
		"size": size, "g": gravity, "spin": randf_range(-8.0, 8.0), "angle": randf() * TAU})


func firework(at: Vector2, count: int, color := Color.TRANSPARENT) -> void:
	if count <= 0:
		return
	var tint := color if color.a > 0.0 else Color.from_hsv(randf(), 0.65, 1.0)
	for i in count:
		_add("spark", at, Vector2.from_angle(TAU * i / count) * randf_range(180, 520), tint, randf_range(0.7, 1.3), 9, 320)


func confetti(width: float, count: int) -> void:
	for i in count:
		_add("paper", Vector2(randf() * width, randf_range(-500, -20)), Vector2(randf_range(-60, 60), randf_range(180, 380)),
			Color.from_hsv(randf(), 0.7, 1.0), 6.0, randf_range(10, 18), 40)


## 번개
func lightning(screen: Vector2, count: int) -> void:
	for i in count:
		var x := randf_range(0.08, 0.92) * screen.x
		var points := PackedVector2Array([Vector2(x, 0)])
		var y := 0.0
		while y < screen.y * 0.6:
			y += randf_range(80, 160)
			x += randf_range(-90, 90)
			points.append(Vector2(x, y))
		_bolts.append([points, 0.25 + i * 0.09])


## 화면 전체가 한 번 번쩍
func flash(screen: Vector2, color: Color, strength := 0.55) -> void:
	_flash = Color(color, strength)
	_flash_area = screen


## 가운데에서 터지는 금빛 폭발
func burst(at: Vector2, count: int) -> void:
	_rings.append([at, 0.0])
	for i in count:
		_add("spark", at, Vector2.from_angle(randf() * TAU) * randf_range(150, 900),
			Color(1.0, randf_range(0.65, 0.95), 0.2), randf_range(0.5, 1.2), randf_range(7, 14), 250)


func busy() -> bool:
	return not items.is_empty() or not _bolts.is_empty() or not _rings.is_empty() or _flash.a > 0.0


func _process(delta: float) -> void:
	if not busy():
		return
	for p in items:
		p["life"] -= delta
		p["v"].y += p["g"] * delta
		p["at"] += p["v"] * delta
		p["angle"] += p["spin"] * delta
	items = items.filter(func(p): return p["life"] > 0.0)
	for bolt in _bolts:
		bolt[1] -= delta
	_bolts = _bolts.filter(func(b): return b[1] > 0.0)
	for ring in _rings:
		ring[1] += delta
	_rings = _rings.filter(func(r): return r[1] < 0.8)
	_flash.a = maxf(0.0, _flash.a - delta * 1.4)
	queue_redraw()


func _draw() -> void:
	if _flash.a > 0.0:
		draw_rect(Rect2(Vector2.ZERO, _flash_area), _flash)
	var gold := ShowTheme.current.accent
	for ring in _rings:
		var t: float = ring[1] / 0.8
		for i in 3:
			draw_arc(ring[0], 60.0 + 620.0 * t + i * 45.0, 0, TAU, 64, Color(gold, (1.0 - t) * 0.8), 18.0 - i * 5.0, true)
	for bolt in _bolts:
		if bolt[1] < 0.25:  # 차례로 번쩍
			draw_polyline(bolt[0], Color(1, 0.1, 0.15, 0.45), 32.0, true)
			draw_polyline(bolt[0], Color(1, 0.7, 0.65), 8.0, true)
	for p in items:
		var color: Color = p["color"]
		color.a = clampf(p["life"] / p["max"] * 2.0, 0.0, 1.0)
		var at: Vector2 = p["at"]
		var size: float = p["size"]
		if p["kind"] == "spark":
			draw_line(at, at - p["v"] * 0.05, color, size * 0.6)
			draw_circle(at, size * 0.55, color)
		else:
			draw_set_transform(at, p["angle"], Vector2(1.0, absf(sin(p["angle"] * 1.7)) + 0.15))
			draw_rect(Rect2(-size / 2.0, -size / 3.0, size, size * 0.66), color)
			draw_set_transform(Vector2.ZERO)
