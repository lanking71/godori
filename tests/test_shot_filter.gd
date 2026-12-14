extends SceneTree
## 매트의 다른 공 점을 걸러내는 기능의 자동 테스트예요. 설정·기록은 임시 폴더에서만 써요.
## 실행: godot --headless -s res://tests/test_shot_filter.gd

var passed := 0
var failed := 0


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  실패: ", label)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var tmp := ProjectSettings.globalize_path("user://").path_join("_test_shot_%d" % Time.get_ticks_msec())
	SettingsStore.configure(tmp.path_join("settings"), tmp.path_join("user"))
	_test_filter()
	await _test_client(tmp)
	SettingsStore._remove_dir(tmp)
	SettingsStore.reset()
	print("통과 %d개, 실패 %d개" % [passed, failed])
	if failed == 0:
		print("모두 통과!")
	quit(1 if failed > 0 else 0)


func _points(list: Array) -> PackedVector2Array:
	return PackedVector2Array(list)


func _test_filter() -> void:
	var roll := [Vector2(400, 950), Vector2(600, 950), Vector2(780, 950), Vector2(900, 950)]
	var other := Vector2(1500, 300)
	var end := ShotFilter.clean(_points(roll + [other, other, other, other, other]), 300.0)
	check(end == _points(roll), "끝에 섞인 가만히 있는 다른 공은 버려요 %s" % str(end))
	var middle := ShotFilter.clean(_points([roll[0], roll[1], other, other, roll[2], roll[3]]), 300.0)
	check(middle == _points(roll), "중간에 잠깐 튄 점도 버려요")
	check(ShotFilter.clean(_points(roll), 300.0) == _points(roll), "정상 궤적은 그대로")
	# 카메라가 공을 놓쳤다가 멀리서 다시 찾음: 계속 굴러가면 인정
	var gap := [Vector2(400, 950), Vector2(600, 950), Vector2(1200, 950), Vector2(1350, 950), Vector2(1480, 950), Vector2(1580, 950)]
	check(ShotFilter.clean(_points(gap), 300.0) == _points(gap), "놓쳤다가 계속 굴러가면 다시 인정")
	check(ShotFilter.clean(_points(roll + [Vector2(1300, 950)]), 500.0).size() == 5, "거리 값을 키우면 그만큼 인정")


func _test_client(tmp: String) -> void:
	var source := InputSource.new()
	var client := GolfTrackerClient.new()
	client.enabled = false
	client.shot_log.folder = tmp.path_join("logs")
	SettingsStore.set_values("tracker", {"max_jump_mm": 250.0})
	source.add_child(client)
	root.add_child(source)
	await process_frame
	check(client.filter.max_jump == 250.0, "거리 값을 설정에서 읽어요")
	var got := {"stop": Vector2(-1, -1), "path": PackedVector2Array(), "moved": 0}
	source.stop_seen.connect(func(_p, mm, _a): got["stop"] = mm)
	source.ball_path.connect(func(path, _s): got["path"] = path)
	source.ball_moved.connect(func(_p, _s): got["moved"] += 1)

	client.handle_line('{"cmd":"TRACK","event":"START"}')
	var lines := []
	for x in [400, 600, 780, 900]:
		lines.append('{"cmd":"STATUS","state":"TRACKING","x":%d,"y":950}' % x)
	for i in range(10):
		lines.append('{"cmd":"STATUS","state":"TRACKING","x":1500,"y":300}')
	for line in lines:
		client.handle_line(line)
	check(got["moved"] == 4, "실시간 점도 다른 공은 버려요 (%d)" % got["moved"])
	var result := '{"cmd":"RESULT","reason":"STOP","stop":[1500,300],"fields":["x","y","t"],"points":[[400,950,0],[600,950,0.1],[780,950,0.2],[900,950,0.3],[1500,300,0.4],[1500,300,0.5]]}'
	client.handle_line(result)
	check(got["stop"] == Vector2(900, 950), "멈춘 자리는 걸러낸 궤적 끝 %s" % str(got["stop"]))
	check(got["path"].size() == 4, "궤적도 4점")

	client.handle_line('{"cmd":"RESULT","reason":"STOP","stop":[910,952],"fields":["x","y"],"points":[[400,950],[600,950],[780,950],[900,950]]}')
	check(got["stop"] == Vector2(910, 952), "가까우면 stop 값을 그대로")
	client.handle_line('{"cmd":"RESULT","reason":"HOLE_IN","stop":[4257,996],"fields":["x","y"],"points":[[400,950],[600,950]]}')
	check(got["stop"] == Vector2(4257, 996), "홀인은 컵 자리를 믿어요")

	var path := client.shot_log.path_for(Time.get_date_string_from_system())
	var text := FileAccess.get_file_as_string(path)
	check(path.get_file().begins_with("궤적_"), "파일 이름 " + path.get_file())
	check(text.contains(lines[0]) and text.contains(result), "STATUS·RESULT 원본 줄이 그대로 남아요")
	check(text.contains("# 멈춘 자리"), "고친 내용도 남아요")
	check(not text.contains('"TRACK"'), "다른 메시지는 안 남겨요")
	source.queue_free()
