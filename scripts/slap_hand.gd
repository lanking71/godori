class_name SlapHand
extends Node2D
## 화투를 쥔 손 그림이에요. 그림 파일 없이 코드로 그려요.
## 두 장을 겹쳐 써요: 패 뒤 = 팔·손바닥·네 손가락, 패 앞 = 엄지. 그래서 정말 패를 쥔 것처럼 보여요.
## 자리는 큰 패(가로 308 × 세로 484)의 가운데가 (0, 0) 이에요.

const SKIN := Color("ffd2ad")
const SHADE := Color("e8a67c")
const LINE := Color("5b2f1c")
const SLEEVE := Color("b3122a")

var _thumb := false


func _init(thumb: bool) -> void:
	_thumb = thumb


func _draw() -> void:
	if _thumb:
		_shape([[Vector2(178, 214), Vector2(96, 128), 37.0], [Vector2(96, 128), Vector2(64, 62), 31.0]])
		draw_circle(Vector2(60, 52), 17.0, SKIN.lightened(0.45), true, -1, true)  # 손톱
		return
	# 소매와 팔
	_capsule(Vector2(330, 470), Vector2(560, 800), 118.0, LINE)
	_capsule(Vector2(330, 470), Vector2(560, 800), 110.0, SLEEVE)
	# 손바닥과 네 손가락 (손가락 끝이 패 왼쪽으로 살짝 나와요)
	var parts := [[Vector2(200, 290), Vector2(270, 390), 92.0]]
	for i in 4:
		parts.append([Vector2(150, 190 + i * 38), Vector2(-172 + i * 14, 6 + i * 62), 32.0 - i * 1.5])
	_shape(parts)
	for i in 3:  # 손가락 사이 선
		draw_line(Vector2(150, 209 + i * 38), Vector2(-150 + i * 14, 38 + i * 62), SHADE, 5.0, true)


func _shape(parts: Array) -> void:
	for part in parts:
		_capsule(part[0], part[1], part[2] + 7.0, LINE)
	for part in parts:
		_capsule(part[0], part[1], part[2], SKIN)


func _capsule(a: Vector2, b: Vector2, r: float, color: Color) -> void:
	draw_line(a, b, color, r * 2.0, true)
	draw_circle(a, r, color, true, -1, true)
	draw_circle(b, r, color, true, -1, true)
