class_name TrackerReceiver
extends Node
## golf_traker 가 보내는 UDP 쪽지를 받는 우편함이에요.
## 쪽지 모양 (JSON):  {"type": "ball_stop", "x": 812, "y": 455}
##   x, y 는 1번 매트 화면 그림(1920×1080) 기준 픽셀 위치예요.
## 쪽지를 받으면 부모인 InputSource 에게 "공이 멈췄어요" 라고 알려줘요.
## 반드시 InputSource 노드의 자식으로 넣어 주세요.

## 켜고 끄기
@export var enabled: bool = true
## 우편함 번호 (golf_traker 도 같은 번호로 보내야 해요)
@export var port: int = 4242
## 127.0.0.1 = 같은 컴퓨터에서 오는 쪽지만 받아요. 다른 컴퓨터에서 받으려면 "*"
@export var bind_address: String = "127.0.0.1"

var _udp := PacketPeerUDP.new()


func _ready() -> void:
	if not enabled:
		return
	var err := _udp.bind(port, bind_address)
	if err == OK:
		print("[TrackerReceiver] %s:%d 에서 golf_traker 쪽지를 기다려요" % [bind_address, port])
	else:
		push_warning("[TrackerReceiver] %d번 우편함을 열 수 없어요 (오류 %d). 다른 프로그램이 쓰고 있는지 확인해 주세요." % [port, err])


func _exit_tree() -> void:
	_udp.close()


func _process(_delta: float) -> void:
	if not _udp.is_bound():
		return
	while _udp.get_available_packet_count() > 0:
		var text := _udp.get_packet().get_string_from_utf8()
		_handle_message(text)


## 쪽지 한 장을 읽어요. 테스트에서도 바로 부를 수 있어요.
func _handle_message(text: String) -> void:
	var data = JSON.parse_string(text)
	if not (data is Dictionary):
		push_warning("[TrackerReceiver] 읽을 수 없는 쪽지예요: %s" % text)
		return
	match data.get("type", ""):
		"ball_stop":
			if not (data.has("x") and data.has("y")):
				push_warning("[TrackerReceiver] x, y 가 없는 쪽지예요: %s" % text)
				return
			var point := Vector2(float(data["x"]), float(data["y"]))
			var input_source := get_parent() as InputSource
			if input_source:
				input_source.report_ball_stop(point, "golf_traker")
		"ball_move":
			pass  # 굴러가는 중 위치. 나중에 공 자국 그릴 때 써요.
		_:
			push_warning("[TrackerReceiver] 모르는 종류의 쪽지예요: %s" % text)
