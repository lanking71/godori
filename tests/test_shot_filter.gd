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
	_test_prediction()
	_test_dropout()
	await _test_client(tmp)
	await process_frame  # 기록 파일이 닫힌 뒤에 지워요
	_remove_all(tmp)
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
	check(ShotFilter.clean(_points(roll), 300.0) == _points(roll), "정상 궤적은 그대로")
	# 카메라가 공을 놓쳤다가 멀리서 다시 찾음: 계속 굴러가면 인정
	var gap := [Vector2(400, 950), Vector2(600, 950), Vector2(1200, 950), Vector2(1350, 950), Vector2(1480, 950), Vector2(1580, 950)]
	check(ShotFilter.clean(_points(gap), 300.0) == _points(gap), "놓쳤다가 계속 굴러가면 다시 인정")
	var launch := [Vector2(400, 950), Vector2(800, 950)]
	check(ShotFilter.clean(_points(launch), 300.0).size() == 1 and ShotFilter.clean(_points(launch), 500.0).size() == 2, "출발 거리 값을 키우면 그만큼 인정")


## 진짜 공처럼 느려지며 멈추는 길 (초당 30번). 반환 [점들, 시각들]
func _roll(to: Vector2, frames := 45, bend := 150.0) -> Array:
	var from := Vector2(375, 956)
	var side := (to - from).orthogonal().normalized()
	var points := [from]
	var times := [0.0]
	for i in range(1, frames + 1):
		var k := 1.0 - pow(1.0 - float(i) / frames, 2)
		points.append(from.lerp(to, k) + side * bend * 4.0 * k * (1.0 - k))
		times.append(i / 30.0)
	return [points, times]


## real 뒤에 다른 공(other)이 30번 보임. 걸러낸 결과를 돌려줘요.
func _with_other(real: Array, other: Vector2) -> PackedVector2Array:
	var points: Array = real[0].duplicate()
	var times: Array = real[1].duplicate()
	for i in range(30):
		times.append(times[-1] + 1.0 / 30.0)
		points.append(other)
	return ShotFilter.clean(_points(points), 300.0, 40.0, times)


func _test_prediction() -> void:
	var real := _roll(Vector2(2600, 810))
	var path: Array = real[0]
	var end: Vector2 = path[-1]
	check(ShotFilter.clean(_points(path), 300.0, 40.0, real[1]) == _points(path), "느려지며 휘는 진짜 길은 하나도 안 버려요")
	check(ShotFilter.clean(_points(path)) == _points(path), "시각이 없어도 안 버려요")
	var fast := _roll(Vector2(4200, 500), 40, 250.0)
	check(ShotFilter.clean(_points(fast[0]), 300.0, 40.0, fast[1]) == _points(fast[0]), "빠른 퍼팅도 안 버려요")
	for offset in [Vector2(0, 150), Vector2(0, -150), Vector2(150, 0), Vector2(-150, 0), Vector2(80, 80)]:
		var kept := _with_other(real, end + offset)
		check(kept == _points(path), "멈춘 뒤 옆 %s 의 다른 공은 버려요 (끝 %s)" % [str(offset), str(kept[-1])])
	# 아직 굴러가는 중(빠름)에 옆 15cm 공이 잡힘
	var middle: Array = [path.slice(0, 15), real[1].slice(0, 15)]
	var kept := _with_other(middle, path[14] + Vector2(0, 150))
	check(kept == _points(middle[0]), "빠르게 굴러갈 때 옆 15cm 공도 버려요 (끝 %s)" % str(kept[-1]))
	# 중간에 잠깐(2번) 다른 공이 보였다가 진짜 공으로 돌아옴
	var glitch: Array = path.duplicate()
	glitch[20] = Vector2(1500, 300)
	glitch[21] = Vector2(1500, 300)
	var expected: Array = path.slice(0, 20) + path.slice(22)
	check(ShotFilter.clean(_points(glitch), 300.0, 40.0, real[1]) == _points(expected), "중간에 잠깐 튄 점만 버려요")
	# 느려지던 공이 갑자기 빨라지는 점
	var slow: Array = [path.slice(0, 40), real[1].slice(0, 40)]
	var ahead: Vector2 = path[39] + (path[39] - path[38]).normalized() * 120.0
	check(ShotFilter.clean(_points(slow[0] + [ahead]), 300.0, 40.0, slow[1] + [40.0 / 30.0]) == _points(slow[0]), "느리던 공이 갑자기 빨라지면 버려요")
	# 부딪혀 꺾였지만 계속 굴러감 → 다시 인정
	var bounce: Array = path.slice(0, 20)
	var times: Array = real[1].slice(0, 20)
	for i in range(1, 8):
		bounce.append(path[19] + Vector2(0, 45.0 * i))
		times.append((19 + i) / 30.0)
	check(ShotFilter.clean(_points(bounce), 300.0, 40.0, times)[-1] == bounce[-1], "꺾여서 계속 굴러가면 다시 인정")


## 카메라가 잠깐 놓쳤다가 다시 찾는 퍼팅 (현장 낙장의 원인)
func _test_dropout() -> void:
	var sim = load("res://tests/sim_tracker.gd")
	var source := InputSource.new()
	var client := GolfTrackerClient.new()
	client.enabled = false
	client.log_enabled = false
	source.add_child(client)
	for c in sim.cases():
		var mm: Vector2 = sim.play(client, source, Vector2(375, 956), c[1])
		check(mm.distance_to(c[2]) <= 40.0, "%s: 진짜 %s, 게임 %s" % [c[0], str(c[2]), str(mm)])
	# 너무 오래(1.5초) 안 보인 뒤 멀리서 가만히 나타난 점은 여전히 다른 공
	var far: Vector2 = sim.play(client, source, Vector2(375, 956),
		[[Vector2(2400, 960), 2000, 800], ["gap", Vector2(2400, 1500), 1.5]])
	check(far.distance_to(Vector2(2400, 960)) <= 40.0, "옆 54cm 에 가만히 나타난 공은 버려요 %s" % str(far))
	source.free()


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
	client.handle_line('{"cmd":"RESULT","reason":"STOP","stop":[900,1100],"fields":["x","y"],"points":[[400,950],[600,950],[780,950],[900,950]]}')
	check(got["stop"] == Vector2(900, 950), "stop 만 옆 15cm 여도 궤적 끝을 써요")
	client.handle_line('{"cmd":"RESULT","reason":"HOLE_IN","stop":[4257,996],"fields":["x","y"],"points":[[400,950],[600,950]]}')
	check(got["stop"] == Vector2(4257, 996), "홀인은 컵 자리를 믿어요")

	var path := client.shot_log.path_for(Time.get_date_string_from_system())
	var text := FileAccess.get_file_as_string(path)
	var day := Time.get_date_string_from_system().replace("-", "")
	check(path.get_file() == "track_%s.txt" % day, "파일 이름 " + path.get_file())
	var first := text.get_slice("\n", 0)
	check(first.contains(GameVersion.VERSION) and first.contains("시작 ") and first.contains(path), "첫 줄: 버전·시각·전체 경로 " + first)
	check(client.shot_log.ok and client.shot_log.status_text().contains("기록 중") and client.shot_log.status_text().contains(path), "상태: 기록 중")
	# 폴더 자리에 파일이 있으면 만들 수 없어요 → 실패로 알려요
	var blocker := tmp.path_join("blocker")
	FileAccess.open(blocker, FileAccess.WRITE).store_string("x")
	var broken := ShotLog.new()
	broken.folder = blocker.path_join("logs")
	broken.write("한 줄")
	check(not broken.ok and broken.status_text().contains("실패"), "못 만들면 실패 " + broken.status_text())
	check(text.contains(lines[0]) and text.contains(result), "STATUS·RESULT 원본 줄이 그대로 남아요")
	check(text.contains("# 멈춘 자리"), "고친 내용도 남아요")
	check(not text.contains('"TRACK"'), "다른 메시지는 안 남겨요")
	source.queue_free()


## 시험용 폴더를 안쪽까지 모두 지워요.
func _remove_all(path: String) -> void:
	for sub in DirAccess.get_directories_at(path):
		_remove_all(path.path_join(sub))
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)
