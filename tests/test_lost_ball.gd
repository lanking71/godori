extends SceneTree
## 볼트래커가 공을 놓쳤을 때(LOST)와 같은 결과가 두 번 올 때를 시험해요.
## 실행: godot --headless -s res://tests/test_lost_ball.gd

var passed := 0
var failed := 0
var lost := 0
var cancelled := 0
var stops := 0


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  실패: ", label)


func _initialize() -> void:
	var client := GolfTrackerClient.new()
	var source := InputSource.new()
	client.log_enabled = false
	client.mapping = MatMapping.new(Vector2(1920, 1080))
	client.mapping.set_mat_mm(Vector2(4420, 1920))
	source.add_child(client)
	source.ball_lost.connect(func(_s): lost += 1)
	source.ball_track_cancelled.connect(func(_s): cancelled += 1)
	source.ball_stopped.connect(func(_p, _s): stops += 1)
	client.handle_line('{"cmd":"RESULT","reason":"LOST","stop":[4350,900],"ts":1}')
	check(lost == 1, "먼 끝에서 사라지면 매트 밖")
	client.handle_line('{"cmd":"RESULT","reason":"LOST","stop":[2500,1850],"ts":2}')
	check(lost == 2, "옆 끝에서 사라져도 매트 밖")
	client.handle_line('{"cmd":"RESULT","reason":"LOST","stop":[2200,900],"ts":3}')
	check(lost == 2 and cancelled == 1, "한가운데에서 놓친 공은 세지 않고 길만 지워요")
	client.handle_line('{"cmd":"RESULT","reason":"STOP","stop":[3000,900],"ts":4}')
	client.handle_line('{"cmd":"RESULT","reason":"STOP","stop":[3000,900],"ts":4}')
	check(stops == 1, "똑같은 결과가 두 번 오면 한 번만")
	source.blocked = true
	client.handle_line('{"cmd":"RESULT","reason":"LOST","stop":[4350,900],"ts":5}')
	check(lost == 2 and cancelled == 2, "공을 안 받을 때는 길만 지워요")
	source.free()
	print("통과 %d개, 실패 %d개" % [passed, failed])
	if failed == 0:
		print("모두 통과!")
	quit(1 if failed > 0 else 0)
