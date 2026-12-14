extends SceneTree
## 매트 mm → 화면 픽셀 번역기(MatMapping) 자동 테스트예요.
## 실행: godot --headless -s res://tests/test_mat_mapping.gd

var passed := 0
var failed := 0


func near(a: Vector2, b: Vector2, label: String) -> void:
	if a.distance_to(b) < 0.5:
		passed += 1
	else:
		failed += 1
		print("  실패: %s → %s (기대: %s)" % [label, a, b])


func _initialize() -> void:
	var m := MatMapping.new(Vector2(1920, 1080))
	# 기본: 4420×1920 매트가 그림 가운데에 비율 그대로 (가로 꽉 참)
	var h := 1920.0 * 1920.0 / 4420.0
	var top := (1080.0 - h) / 2.0
	near(m.mm_to_pixel(Vector2(0, 0)), Vector2(0, top), "기본 왼쪽 위")
	near(m.mm_to_pixel(Vector2(4420, 1920)), Vector2(1920, top + h), "기본 오른쪽 아래")
	near(m.mm_to_pixel(Vector2(2210, 960)), Vector2(960, 540), "기본 가운데")

	# 매트 크기가 바뀌면 (HELLO) 기본 모서리도 바뀜
	m.set_mat_mm(Vector2(3000, 1000))
	near(m.mm_to_pixel(Vector2(3000, 0)), Vector2(1920, (1080 - 640) / 2.0), "3000×1000 매트 오른쪽 위")

	# 기울어진 사각형 (원근): 네 모서리가 정확히 맞아야 해요
	var quad := PackedVector2Array([Vector2(100, 80), Vector2(1800, 120), Vector2(1700, 1000), Vector2(200, 950)])
	m.mat_mm = Vector2(4420, 1920)
	m.set_corners(quad)
	near(m.mm_to_pixel(Vector2(0, 0)), quad[0], "원근 왼쪽 위")
	near(m.mm_to_pixel(Vector2(4420, 0)), quad[1], "원근 오른쪽 위")
	near(m.mm_to_pixel(Vector2(4420, 1920)), quad[2], "원근 오른쪽 아래")
	near(m.mm_to_pixel(Vector2(0, 1920)), quad[3], "원근 왼쪽 아래")
	# 가운데는 두 대각선이 만나는 점이어야 해요 (원근 변환의 성질)
	var diag: Vector2 = Geometry2D.line_intersects_line(quad[0], quad[2] - quad[0], quad[1], quad[3] - quad[1])
	near(m.mm_to_pixel(Vector2(2210, 960)), diag, "원근 가운데 = 대각선 교차점")

	# 직접 맞추면 매트 크기가 바뀌어도 모서리는 그대로
	m.calibrated = true
	m.set_mat_mm(Vector2(3000, 1000))
	near(m.mm_to_pixel(Vector2(3000, 1000)), quad[2], "맞춘 모서리는 HELLO 뒤에도 유지")

	# 픽셀 → mm (반대 방향) 도 맞아야 해요
	m.mat_mm = Vector2(4420, 1920)
	m.set_corners(quad)
	near(m.pixel_to_mm(m.mm_to_pixel(Vector2(1234, 567))), Vector2(1234, 567), "픽셀 → mm 되돌리기")

	# 홀컵 9개 자리로 모서리 다시 계산 (홀컵 맞추기)
	var holes_mm := [Vector2(300, 150), Vector2(2210, 150), Vector2(4100, 150), Vector2(300, 960),
		Vector2(4250, 960), Vector2(300, 1780), Vector2(2210, 1780), Vector2(4100, 1780), Vector2(2000, 1000)]
	var seen := []
	for hole in holes_mm:
		seen.append(m.mm_to_pixel(hole))
	var m2 := MatMapping.new(Vector2(1920, 1080))
	near(Vector2(float(m2.fit_to_points(holes_mm, seen)), 0), Vector2(1, 0), "홀컵으로 계산 성공")
	for i in range(4):
		near(m2.corners[i], quad[i], "홀컵으로 찾은 모서리 %d" % (i + 1))

	# 저장할 때 소수점 둘째 자리까지 반올림 (숫자가 지저분해지지 않게)
	var messy := PackedVector2Array([Vector2(238.123456, 130.0), Vector2(1784.0001, 117.99988),
		Vector2(1784.0049, 891.9951), Vector2(236.00012, 896.005)])
	var tidy := MatMapping.rounded_corners(messy)
	var expect := PackedVector2Array([Vector2(238.12, 130.0), Vector2(1784.0, 118.0),
		Vector2(1784.0, 892.0), Vector2(236.0, 896.01)])
	for i in range(4):
		if tidy[i].distance_to(expect[i]) < 0.0001:
			passed += 1
		else:
			failed += 1
			print("  실패: 반올림 %d → %s (기대: %s)" % [i, tidy[i], expect[i]])
	var saved_text := var_to_str(tidy)
	if saved_text.contains("1784.0001") or saved_text.contains("117.99988") or saved_text.contains("238.123456"):
		failed += 1
		print("  실패: 저장 글씨에 지저분한 숫자가 남았어요: ", saved_text)
	else:
		passed += 1
	if m2.corners[0].is_equal_approx(m2.corners[0]) and MatMapping.rounded_corners(PackedVector2Array()).is_empty():
		passed += 1
	else:
		failed += 1
		print("  실패: 빈 목록")

	# 자동 정렬: 삐뚤게 찍은 네 점 → 반듯한 직사각형 (두 점씩 평균)
	var rough := PackedVector2Array([Vector2(100, 90), Vector2(1800, 110), Vector2(1820, 1000), Vector2(120, 980)])
	var rect := MatMapping.aligned_quad(rough)
	var rect_expect := PackedVector2Array([Vector2(110, 100), Vector2(1810, 100), Vector2(1810, 990), Vector2(110, 990)])
	for i in range(4):
		near(rect[i], rect_expect[i], "직사각형 정렬 %d" % (i + 1))
	# 사다리꼴 허용: 위가 좁은 모양이면 위·아래만 수평, 옆선 기울기는 그대로
	var keystone := PackedVector2Array([Vector2(300, 95), Vector2(1600, 105), Vector2(1800, 1010), Vector2(100, 990)])
	var trap := MatMapping.aligned_quad(keystone, true)
	var trap_expect := PackedVector2Array([Vector2(300, 100), Vector2(1600, 100), Vector2(1800, 1000), Vector2(100, 1000)])
	for i in range(4):
		near(trap[i], trap_expect[i], "사다리꼴 정렬 (위아래) %d" % (i + 1))
	# 왼쪽이 짧은 모양이면 왼쪽·오른쪽만 수직
	var side := PackedVector2Array([Vector2(95, 250), Vector2(1800, 100), Vector2(1810, 1000), Vector2(105, 850)])
	var side_trap := MatMapping.aligned_quad(side, true)
	var side_expect := PackedVector2Array([Vector2(100, 250), Vector2(1805, 100), Vector2(1805, 1000), Vector2(100, 850)])
	for i in range(4):
		near(side_trap[i], side_expect[i], "사다리꼴 정렬 (좌우) %d" % (i + 1))
	# 그림이 90° 돌아가 있어도 (1→2 선이 세로) 찌그러지지 않고 직사각형
	var turned := PackedVector2Array([Vector2(990, 100), Vector2(1010, 900), Vector2(210, 910), Vector2(190, 90)])
	var turned_rect := MatMapping.aligned_quad(turned)
	var turned_expect := PackedVector2Array([Vector2(1000, 95), Vector2(1000, 905), Vector2(200, 905), Vector2(200, 95)])
	for i in range(4):
		near(turned_rect[i], turned_expect[i], "90° 돌린 정렬 %d" % (i + 1))

	print("통과 %d개, 실패 %d개" % [passed, failed])
	if failed == 0:
		print("모두 통과!")
	quit(1 if failed > 0 else 0)
