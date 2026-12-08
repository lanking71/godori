class_name MouseSimulator
extends Node2D
## 골프공 대신 마우스로 시험하는 도구예요.
## 왼쪽 클릭한 자리 = 공이 멈춘 자리로 생각하고 InputSource 에게 알려줘요.
## 반드시 InputSource 노드의 자식으로 넣어 주세요.

## 끄면 클릭해도 공 신호를 보내지 않아요. (진짜 골프공을 쓸 때 끄면 돼요)
@export var enabled: bool = true


func _unhandled_input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		var input_source := get_parent() as InputSource
		if input_source:
			# 클릭 위치를 게임 화면 좌표로 바꿔요.
			var point: Vector2 = get_canvas_transform().affine_inverse() * event.position
			input_source.report_ball_stop(point, "마우스")
			get_viewport().set_input_as_handled()
