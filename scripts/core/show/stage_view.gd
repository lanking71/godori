class_name StageView
extends Control
## 매트에서 목표가 있는 곳만 크게 보여 줘요. 모든 자리는 mm로 받아요.

const APPROACH := 0.35
const BEHIND_MM := 60.0
const SIDE_MM := 30.0
const TAIL_MM := 850.0
const RING_SECONDS := 0.48
const HOLD_SECONDS := 1.5
const FADE_SECONDS := 0.35
const SKY := Color(0.23, 0.8, 1.0)

var game: MatGame
var path := PackedVector2Array()
var hit_center := Vector2.ZERO
var _hit := false
var _stopped := false
var _age := 0.0


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func available() -> bool:
	return game != null and game.mapping != null and game.stage_area().has_area()


## 출발 쪽에 결과 칸을 더한 다음, 전체를 같은 비율로 줄여요.
func mm_scale() -> float:
	var target := game.stage_area().size
	return minf(size.x / (target.y + 2 * SIDE_MM), size.y / (target.x * (1.0 + APPROACH) + BEHIND_MM))


func at(mm: Vector2) -> Vector2:
	var area := game.stage_area()
	var direction := 1.0 if game.mapping.start_circle().x < game.mapping.mat_mm.x / 2 else -1.0
	var offset := (mm - area.get_center()) * direction
	var shift := (BEHIND_MM - area.size.x * APPROACH) / 2.0
	return size / 2.0 + Vector2(offset.y, shift - offset.x) * mm_scale()


## 목표의 아래쪽 끝부터 공이 들어오는 길까지가 결과 글자 자리예요.
func result_area() -> Rect2:
	var area := game.stage_area()
	var top := maxf(at(area.position).y, at(area.end).y)
	return Rect2(0, top, size.x, size.y - top)


func start_ball() -> void:
	clear_ball()


func move_ball(mm: Vector2) -> void:
	if _stopped:
		clear_ball()
	if path.is_empty() or path[-1] != mm:
		path.append(mm)
		queue_redraw()


func set_path(points_mm: PackedVector2Array) -> void:
	start_ball()
	path = points_mm.duplicate()


func finish_ball(mm: Vector2, hit: bool, hit_mm: Vector2) -> void:
	if not available() or (not hit and not Rect2(Vector2.ZERO, size).has_point(at(mm))):
		clear_ball()
		return
	move_ball(mm)
	_stopped = true
	_hit = hit
	hit_center = hit_mm
	_age = 0.0
	queue_redraw()


func clear_ball() -> void:
	path.clear()
	_hit = false
	_stopped = false
	_age = 0.0
	queue_redraw()


func ring_visible() -> bool:
	return _hit and _age < RING_SECONDS and Fx.on()


func _process(delta: float) -> void:
	if _stopped:
		_age += delta
		if _age >= HOLD_SECONDS + FADE_SECONDS:
			clear_ball()
	if visible:
		queue_redraw()


func _draw() -> void:
	if not available():
		return
	var frame := Rect2(Vector2.ZERO, size)
	draw_rect(frame, Color("06141c"))
	game.draw_target(self, self)
	if not path.is_empty():
		_draw_ball(frame)
	draw_rect(frame.grow(-1), ShowTheme.current.accent, false, 2.0)


func _draw_ball(frame: Rect2) -> void:
	var head := at(path[-1])
	var mode := Fx.level()
	if not frame.has_point(head):
		if not _stopped and head.y >= size.y and mode != "off":
			for i in range(1, 8):
				draw_circle(Vector2(head.x, size.y), i * 9, Color(SKY, 0.08))
		return
	var fade := clampf(1.0 - (_age - HOLD_SECONDS) / FADE_SECONDS, 0.0, 1.0)
	var radius := maxf(6, 22 * mm_scale())
	_draw_tail(radius, fade, mode)
	if mode != "off":
		for i in range(1, 6):
			draw_circle(head, radius * (1 + 0.4 * i), Color(SKY, 0.12 * fade))
		draw_circle(head, radius * 1.2, Color(Color.GOLD, fade), true, -1, true)
	draw_circle(head, radius, Color(Color.WHITE, fade), true, -1, true)
	if ring_visible():
		var t := _age / RING_SECONDS
		var center := at(hit_center)
		var reach := radius * (2 + 7 * t)
		draw_arc(center, reach, 0, TAU, 64, Color(1, 0.88, 0.3, 1 - t), 6, true)
		var count := 24 if mode == "fancy" else 10
		for i in count:
			_glint(center + Vector2.from_angle(TAU * i / count) * reach, 1 - t)


## 공부터 거꾸로 걸어서 가까운 길만 그려요. 긴 선은 나눠서 조금씩 가늘게 해요.
func _draw_tail(radius: float, fade: float, mode: String) -> void:
	var head := path[-1]
	var distance := 0.0
	var spacing := 42.0 if mode == "fancy" else 108.0
	var next_light := spacing / 5.0
	for i in range(path.size() - 2, -1, -1):
		var point := path[i]
		var length := head.distance_to(point)
		if length < 1.0 and i > 0:
			continue
		while length > 0.0 and distance < TAIL_MM:
			var step := minf(24, minf(length, TAIL_MM - distance))
			var tip := head.move_toward(point, step)
			var a := at(head)
			var b := at(tip)
			var strength := 1.0 - (distance + step / 2) / TAIL_MM
			if mode == "off":
				draw_line(a, b, Color(1, 1, 1, 0.65 * fade), 4, true)
			else:
				var width := radius * strength
				draw_line(a, b, Color(SKY, 0.35 * strength * fade), width * 3, true)
				draw_line(a, b, Color(Color.WHITE.lerp(Color.GOLD, strength), strength * fade), width * 1.3, true)
				if next_light <= distance + step:
					var spot := a.lerp(b, (next_light - distance) / step)
					_glint(spot + Vector2.from_angle(next_light) * width * 1.7, strength * fade)
					next_light += spacing
			head = tip
			distance += step
			length -= step
		if distance >= TAIL_MM:
			break


func _glint(center: Vector2, strength: float) -> void:
	for axis in [Vector2.RIGHT, Vector2.DOWN]:
		var arm: Vector2 = axis * 8 * strength
		draw_line(center - arm, center + arm, Color(1, 0.98, 0.78, strength), 2, true)
