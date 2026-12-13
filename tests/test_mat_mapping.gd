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

	print("통과 %d개, 실패 %d개" % [passed, failed])
	if failed == 0:
		print("모두 통과!")
	quit(1 if failed > 0 else 0)
