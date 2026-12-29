class_name GolfTrackerClient
extends Node
## golf_traker(볼트래커 비전 엔진)에 접속해서 공 결과를 받아오는 담당이에요.
## golf_traker 는 고치지 않아요. 문서(PROTOCOL.md v2.6) 그대로 받기만 해요.
##
##   - TCP 로 접속 (기본 127.0.0.1:9000). 메시지 = JSON 한 줄 + 줄바꿈
##   - HELLO  : 매트 크기(mat_w_mm, mat_h_mm)를 받아요
##   - STATUS : state 가 TRACKING 이면 x, y 가 굴러가는 공의 지금 위치(mm)예요 → 궤적을 그려요
##   - RESULT : points 에 공이 지나간 길 전체가 있어요 (있으면 궤적을 정확하게 다시 그려요)
##              reason 이 STOP / HOLE_IN 이면 stop [x_mm, y_mm] 자리에 공이 멈춘 거예요
##              LOST 면 매트 밖으로 나간 거예요
##   - 매트의 다른 공이 섞인 점은 ShotFilter 로 버리고, STATUS / RESULT 는 ShotLog 로 파일에 남겨요
##   - 명령은 보내지 않아요 (ALIGN, SET_ADDR 를 보내면 엔진 설정이 바뀔 수 있어서요)
##
## 반드시 InputSource 노드의 자식으로 넣어 주세요.

## 연결 상태가 바뀌면 하는 방송 (2번 모니터에 보여줘요)
signal connection_changed(connected: bool, text: String)

@export var enabled: bool = true
## golf_traker 가 켜진 컴퓨터 주소 (같은 컴퓨터면 127.0.0.1)
@export var host: String = "127.0.0.1"
## golf_traker 통신 포트 (golf_traker 설정 protocol.port, 기본 9000)
@export var port: int = 9000
## 끊겼을 때 다시 접속을 시도하는 간격 (초)
@export var retry_seconds: float = 2.0

## mm → 매트 화면 픽셀 번역기. main 이 넣어줘요.
var mapping: MatMapping = MatMapping.new()

## STATUS / RESULT 원본 줄을 남기는 기록장
var shot_log := ShotLog.new()
@export var log_enabled: bool = true
## 다른 공 점 거르기. 거리(mm)는 설정 파일의 [tracker] max_jump_mm, near_mm 로 바꿔요.
var filter := ShotFilter.new()

## 낙장 확인용: 마지막 퍼팅에서 볼트래커가 보낸 멈춤 자리와 마지막으로 본 자리 (mm, 모르면 -1)
var last_engine_stop := Vector2(-1, -1)
var last_seen_mm := Vector2(-1, -1)

## 마지막으로 본 자리가 매트 끝에서 이만큼 안이면 매트 밖으로 나간 공이에요 (mm)
const EDGE_MM := 200.0
const LOST_NOTICE := "볼트래커가 공을 놓쳤어요. 다시 쳐 주세요"
var _last_result_ts := -1.0  ## 마지막에 받은 결과의 시각

var _tcp := StreamPeerTCP.new()
var _buffer := PackedByteArray()
var _connected := false
var _retry_timer := 0.0


func _ready() -> void:
	filter.max_jump = _setting_mm("max_jump_mm", ShotFilter.DEFAULT_MAX_JUMP)
	filter.near = _setting_mm("near_mm", ShotFilter.DEFAULT_NEAR)
	if log_enabled:
		shot_log.open()  # 켜자마자 파일을 만들어요 (볼트래커가 없어도 첫 줄은 남아요)
	if enabled:
		_connect_now()
		# 처음 상태: 아직 연결 전이라는 것을 화면에 알려요
		connection_changed.emit.call_deferred(false, "golf_traker 기다리는 중 (%s:%d) · 볼트래커를 켜 주세요" % [host, port])


## [tracker] 의 거리 값을 읽어요. 없으면 설정 파일에서 보고 고칠 수 있게 기본값을 적어 둬요.
func _setting_mm(key: String, default: float) -> float:
	var value = SettingsStore.get_value("tracker", key, null)
	if value == null:
		SettingsStore.set_values("tracker", {key: default})
	elif (value is float or value is int) and value > 0:
		return float(value)
	return default


func is_connected_to_tracker() -> bool:
	return _connected


## 연결을 끊고 다시 붙지 않아요. (런처로 돌아갈 때, 다음 게임이 볼트래커에 바로 붙게)
func close() -> void:
	enabled = false
	_connected = false
	_tcp.disconnect_from_host()


func _exit_tree() -> void:
	_tcp.disconnect_from_host()


func _process(delta: float) -> void:
	if not enabled:
		return
	_tcp.poll()
	var status := _tcp.get_status()
	if status == StreamPeerTCP.STATUS_CONNECTED:
		if not _connected:
			_connected = true
			_log_only("# 볼트래커 연결됨 (%s:%d)" % [host, port])
			connection_changed.emit(true, "golf_traker 연결됨 (%s:%d)" % [host, port])
		_read_available()
	elif status == StreamPeerTCP.STATUS_CONNECTING:
		pass
	else:
		if _connected:
			_connected = false
			_log_only("# 볼트래커 연결 끊김")
			connection_changed.emit(false, "golf_traker 연결 끊김. 다시 접속하는 중…")
		_retry_timer -= delta
		if _retry_timer <= 0.0:
			_connect_now()


func _connect_now() -> void:
	_retry_timer = retry_seconds
	_buffer.clear()
	_tcp.disconnect_from_host()
	_tcp.connect_to_host(host, port)


func _read_available() -> void:
	var count := _tcp.get_available_bytes()
	if count <= 0:
		return
	var got := _tcp.get_partial_data(count)
	if got[0] != OK:
		return
	_buffer.append_array(got[1])
	# 줄바꿈(\n, 10번)이 나올 때마다 한 줄씩 잘라서 읽어요.
	var newline := _buffer.find(10)
	while newline != -1:
		var line := _buffer.slice(0, newline).get_string_from_utf8().strip_edges()
		_buffer = _buffer.slice(newline + 1)
		if not line.is_empty():
			handle_line(line)
		newline = _buffer.find(10)


## 메시지 한 줄을 읽어요. 테스트에서도 바로 부를 수 있어요.
func handle_line(line: String) -> void:
	var msg = JSON.parse_string(line)
	if not (msg is Dictionary):
		push_warning("[golf_traker] 읽을 수 없는 메시지: %s" % line)
		return
	var input_source := get_parent() as InputSource
	if msg.get("cmd", "") in ["STATUS", "RESULT"]:
		_log_only(line)
	match msg.get("cmd", ""):
		"HELLO":
			if msg.get("start_zone") is Dictionary:
				mapping.start_zone = msg["start_zone"]
			# 홀컵 위치 (캘리브레이션이 안 됐으면 mm 가 null 이라서 빼요)
			mapping.holes = []
			mapping.holes_total = 0
			if msg.get("holes") is Array:
				mapping.holes_total = msg["holes"].size()
				for hole in msg["holes"]:
					if hole is Dictionary and hole.get("x_mm") != null and hole.get("y_mm") != null:
						mapping.holes.append(hole)
			if msg.get("mat_w_mm") != null and msg.get("mat_h_mm") != null:
				mapping.set_mat_mm(Vector2(float(msg["mat_w_mm"]), float(msg["mat_h_mm"])))
			else:
				mapping.changed.emit()
			var text := "golf_traker 연결됨 · 매트 %d×%dmm" % [mapping.mat_mm.x, mapping.mat_mm.y]
			if msg.get("sim", false):
				text += " · 시뮬레이터"
			if not msg.get("calibrated", true):
				text += " · 캘리브레이션 필요!"
			if msg.get("start_zone") == null:
				text += " · 시작 위치 등록 필요!"
			connection_changed.emit(true, text)
		"INIT":
			if msg.get("event", "") == "AUTO" and input_source:
				input_source.report_notice("공이 준비됐어요. 퍼팅하세요!")
		"STATUS":
			if msg.get("state", "") in ["READY", "ARMED"]:
				filter.reset()
			if msg.get("state", "") == "TRACKING" and input_source:
				var x = msg.get("x")
				var y = msg.get("y")
				if x != null and y != null:
					last_seen_mm = Vector2(float(x), float(y))
					var t = msg.get("t")
					var taken := filter.push(Vector2(float(x), float(y)), float(t) if t != null else -1.0)
					if taken.is_empty():
						_note("버린 점 (%.0f, %.0f): 굴러오던 방향·속도와 안 맞음" % [float(x), float(y)])
					for mm in taken:
						input_source.report_ball_moved(mapping.mm_to_pixel(mm), "golf_traker")
		"TRACK":
			if msg.get("event", "") == "START" and input_source:
				filter.reset()
				last_seen_mm = Vector2(-1, -1)
				last_engine_stop = Vector2(-1, -1)
				input_source.report_track_started("golf_traker")
				input_source.report_notice("공이 굴러가요…")
			elif msg.get("event", "") == "CANCEL" and input_source:
				input_source.report_track_cancelled("golf_traker")
				input_source.report_notice("다시 놓았어요. 퍼팅하세요!")
		"CAMERA":
			if input_source:
				if msg.get("event", "") == "LOST":
					input_source.report_notice("golf_traker 카메라가 안 보여요!")
				else:
					input_source.report_notice("golf_traker 카메라가 다시 보여요")
		"RESULT":
			# GET_RESULT 에 대한 응답(result 필드 있음)은 지난 결과라서 무시해요.
			if msg.has("result"):
				return
			# 똑같은 결과가 두 번 오면 한 번만 세요. (멀리건으로 무른 공이 다시 들어오지 않게)
			var ts := float(msg["ts"]) if msg.get("ts") != null else -1.0
			if ts >= 0.0 and ts == _last_result_ts:
				return
			_last_result_ts = ts
			_handle_result(msg, input_source)
			filter.reset()


## LOST 일 때, 공이 정말 매트 밖으로 나갔는지. 출발하는 쪽 끝은 공을 놓는 곳이라 빼요.
func left_mat(last_seen: Vector2) -> bool:
	if last_seen.x < 0.0:
		return false
	var mat := mapping.mat_mm
	var far_end := last_seen.x > mat.x - EDGE_MM if mapping.start_circle().x < mat.x / 2.0 else last_seen.x < EDGE_MM
	return far_end or last_seen.y < EDGE_MM or last_seen.y > mat.y - EDGE_MM


func _handle_result(msg: Dictionary, input_source: InputSource) -> void:
	if input_source == null:
		return
	var times: Array = []
	var raw := _result_points(msg, times)
	var clean := ShotFilter.clean(raw, filter.max_jump, filter.near, times)
	if clean.size() < raw.size():
		_note("RESULT 점 %d개 중 %d개를 버림" % [raw.size(), raw.size() - clean.size()])
	if clean.size() >= 2:
		var path := PackedVector2Array()
		for point in clean:
			path.append(mapping.mm_to_pixel(point))
		input_source.report_ball_path(path, "golf_traker")
	var reason: String = msg.get("reason", "")
	if reason == "LOST":
		if not input_source.accepting or input_source.blocked:
			input_source.report_track_cancelled("golf_traker")
			return
		var seen = msg.get("stop")
		var last := clean[-1] if not clean.is_empty() else (filter.accepted[-1] if not filter.accepted.is_empty() else Vector2(-1, -1))
		if seen is Array and seen.size() >= 2 and seen[0] != null and seen[1] != null:
			last = Vector2(float(seen[0]), float(seen[1]))
		if not left_mat(last):  # 매트 한가운데에서 사라진 공은 기계가 놓친 거예요
			_note("매트 안에서 놓침 (%.0f, %.0f) · 세지 않음" % [last.x, last.y])
			input_source.report_track_cancelled("golf_traker")
			input_source.report_notice(LOST_NOTICE)
			return
		input_source.report_ball_lost("golf_traker")
		return
	var stop = msg.get("stop")
	if not (stop is Array and stop.size() >= 2 and stop[0] != null and stop[1] != null):
		push_warning("[golf_traker] 멈춘 자리가 없는 RESULT: %s" % str(msg))
		return
	var mm := Vector2(float(stop[0]), float(stop[1]))
	last_engine_stop = mm
	# 멈춘 자리가 걸러낸 궤적 끝에서 조금이라도 멀면(흔들림 near 의 1.5배) 다른 공이에요 → 궤적 끝을 써요. (홀인은 컵 자리를 믿어요)
	var trail := clean if not clean.is_empty() else filter.accepted
	if reason != "HOLE_IN" and not trail.is_empty() and trail[-1].distance_to(mm) > filter.near * 1.5:
		_note("멈춘 자리 (%.0f, %.0f) 대신 궤적 끝 (%.0f, %.0f) 을 씀" % [mm.x, mm.y, trail[-1].x, trail[-1].y])
		mm = trail[-1]
	input_source.report_ball_stop(mapping.mm_to_pixel(mm), "golf_traker", mm)


## 게임이 덧붙이는 설명 줄 (낙장 확인 등)
func note(text: String) -> void:
	_note(text)


## 걸러낸 일을 화면(출력 창)과 기록 파일에 남겨요.
func _note(text: String) -> void:
	print("[golf_traker] " + text)
	_log_only("# " + text)


func _log_only(line: String) -> void:
	if log_enabled:
		shot_log.write(line)


## RESULT 의 points ([x, y, t, dist, speed] 목록)를 매트 mm 목록으로 바꿔요.
## times 에는 점마다의 경과 초를 담아 줘요 (fields 에 t 가 있을 때).
func _result_points(msg: Dictionary, times: Array) -> PackedVector2Array:
	var path := PackedVector2Array()
	var points = msg.get("points")
	if not (points is Array):
		return path
	var fields = msg.get("fields", ["x", "y"])
	var xi := 0
	var yi := 1
	if fields is Array and fields.has("x") and fields.has("y"):
		xi = fields.find("x")
		yi = fields.find("y")
	var ti: int = fields.find("t") if fields is Array else -1
	for p in points:
		if p is Array and p.size() > maxi(xi, yi) and p[xi] != null and p[yi] != null:
			path.append(Vector2(float(p[xi]), float(p[yi])))
			times.append(float(p[ti]) if ti >= 0 and p.size() > ti and p[ti] != null else -1.0)
	return path
