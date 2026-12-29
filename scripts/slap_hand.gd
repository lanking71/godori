class_name SlapHand
extends Sprite2D
## 화투를 쥔 진짜 같은 손 그림이에요. (그림 출처: assets/ui/HAND_SOURCES.md)
## 두 장을 겹쳐 써요: 패 뒤 = 팔·손등·검지, 패 앞 = 엄지와 그 그림자. 그래서 정말 패를 집은 것처럼 보여요.
## 자리는 큰 패(가로 308 × 세로 484)의 가운데가 (0, 0) 이에요.

const BACK := preload("res://assets/ui/hand_back.png")
const FRONT := preload("res://assets/ui/hand_front.png")
## 그림의 왼쪽 위 모서리가 놓이는 자리 (손 그림을 다시 만들면 같이 바꿔요)
const BACK_AT := Vector2(25, -381)
const FRONT_AT := Vector2(39, -174)


func _init(thumb: bool) -> void:
	centered = false
	texture = FRONT if thumb else BACK
	offset = FRONT_AT if thumb else BACK_AT
	# 크기를 바꾸며 움직여도 가장자리가 깨끗하게
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
