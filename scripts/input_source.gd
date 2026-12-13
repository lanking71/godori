class_name InputSource
extends Node
## "공이 멈췄어요" 신호를 한 곳에 모으는 우체국이에요.
## 마우스 시뮬레이터든 golf_traker 든
## 모두 report_ball_stop() 으로 알려주면, 여기서 ball_stopped 방송을 해요.
## 게임(main)은 이 방송만 들으면 돼서, 누가 보냈는지 몰라도 괜찮아요.

## 공이 멈췄다는 방송. point = 멈춘 자리 (1번 매트 화면 좌표), source = 누가 알려줬는지
signal ball_stopped(point: Vector2, source: String)
## 엔진이 알려준 멈춤 자리 (받든 안 받든 항상). 매트 맞추기 확인용이에요.
## mm = golf_traker 가 보낸 mm 자리 (마우스면 (-1, -1)), accepted = 게임이 받았는지
signal stop_seen(point: Vector2, mm: Vector2, accepted: bool)
## 공이 매트 밖으로 나갔다는 방송
signal ball_lost(source: String)
## 공이 굴러가기 시작했다는 방송 (궤적을 새로 그려요)
signal ball_track_started(source: String)
## 굴러가는 공의 지금 위치 (1번 매트 화면 좌표). 초당 최대 30번 와요.
signal ball_moved(point: Vector2, source: String)
## 공이 지나간 길 전체 (결과가 나올 때 한 번). 실시간 점보다 더 정확해요.
signal ball_path(points: PackedVector2Array, source: String)
## 퍼팅이 아니었어요 (공 자리만 고침). 그리던 궤적을 지워요.
signal ball_track_cancelled(source: String)
## 안내 문구 방송 (예: "공이 굴러가요…"). 2번 모니터에 보여줘요.
signal notice(text: String)

## false 로 하면 잠시 공 신호를 받지 않아요. (예: 카드가 뒤집히는 연출 중)
var accepting := true
## true 면 (족보 보기 화면이 열려 있을 때 등) accepting 과 상관없이 공 신호를 받지 않아요.
## 연출이 끝나면서 accepting 을 다시 켜도 이 값이 막아 줘요.
var blocked := false


func report_ball_stop(point: Vector2, source: String, mm := Vector2(-1, -1)) -> void:
	stop_seen.emit(point, mm, accepting and not blocked)
	if not accepting or blocked:
		return
	print("[InputSource] %s: 공이 (%d, %d) 에서 멈췄어요" % [source, point.x, point.y])
	ball_stopped.emit(point, source)


func report_ball_lost(source: String) -> void:
	if not accepting or blocked:
		return
	print("[InputSource] %s: 공이 매트 밖으로 나갔어요" % source)
	ball_lost.emit(source)


## 궤적 방송들은 accepting 과 상관없이 항상 보내요. (그림만 그리니까요)
func report_track_started(source: String) -> void:
	ball_track_started.emit(source)


func report_ball_moved(point: Vector2, source: String) -> void:
	ball_moved.emit(point, source)


func report_ball_path(points: PackedVector2Array, source: String) -> void:
	ball_path.emit(points, source)


func report_track_cancelled(source: String) -> void:
	ball_track_cancelled.emit(source)


func report_notice(text: String) -> void:
	notice.emit(text)
