extends SceneTree
## C 키 맞추기(MatCalibration)의 "자동 정렬 / 되돌리기 / 다시 미세 조정" 자동 테스트예요.
## 저장(end)은 부르지 않아서 진짜 설정은 바뀌지 않아요.
## 실행: godot --headless -s res://tests/test_mat_calibration.gd

var passed := 0
var failed := 0


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  실패: ", label)


func near(a: Vector2, b: Vector2) -> bool:
	return a.distance_to(b) < 0.5


func same(a: PackedVector2Array, b: PackedVector2Array) -> bool:
	if a.size() != b.size():
		return false
	for i in range(a.size()):
		if not near(a[i], b[i]):
			return false
	return true


func _initialize() -> void:
	var rough := PackedVector2Array([Vector2(100, 90), Vector2(1800, 110), Vector2(1820, 1000), Vector2(120, 980)])
	var rect := MatMapping.aligned_quad(rough)

	# 모서리 + 공 맞추기 (기본 방법)
	var map := MatMapping.new(Vector2(1920, 1080))
	var cal := MatCalibration.new()
	cal.begin(map)
	for i in range(4):
		cal.drag_handle(i, rough[i])
	check(same(map.corners, rough), "끌어 놓은 자리가 모서리")

	cal.toggle_align()
	check(same(map.corners, rect), "A: 직사각형으로 정렬")
	check(same(cal._points.slice(0, 4), rect), "빨간 점도 같이 옮겨짐")
	cal.toggle_align()
	check(same(map.corners, rough), "A 한 번 더: 정렬 전으로")

	cal.toggle_align()
	var fine := rect[2] + Vector2(7, -5)
	cal.drag_handle(2, fine)
	check(near(map.corners[2], fine) and near(map.corners[0], rect[0]), "정렬 뒤에 점 하나만 미세 조정")
	cal.undo_align()
	check(same(map.corners, rough), "Z: 미세 조정 뒤에도 정렬 전으로")
	check(not cal.can_undo_align(), "되돌린 다음에는 되돌릴 것이 없음")

	cal.toggle_align()
	cal.drag_handle(2, fine)
	cal.toggle_align()
	check(is_equal_approx(map.corners[2].y, map.corners[3].y), "고친 다음 A 는 다시 정렬")

	# 공 점이 있을 때
	map.set_corners(rough)
	cal.begin(map)
	var mm := Vector2(2000, 900)
	cal.add_ball_stop(mm)
	var seen := map.mm_to_pixel(mm) + Vector2(12, 9)
	cal.drag_handle(4, seen)
	var before := map.corners.duplicate()
	cal.align()
	check(near(cal._points[4], map.mm_to_pixel(mm)), "공 점은 반듯해진 격자를 따라감")
	check(is_equal_approx(map.corners[0].y, map.corners[1].y), "공 점이 있어도 수평")
	cal.add_ball_stop(Vector2(1000, 500))
	cal.undo_align()
	check(cal.ball_count() == 2 and near(cal._points[4], seen), "되돌리면 맞춘 공 점도 돌아오고 새 점은 남음")
	check(same(map.corners, before), "되돌리면 모서리도 그대로")
	cal.align()
	cal.remove_last()
	cal.undo_align()
	check(cal.ball_count() == 1 and near(cal._points[4], seen), "정렬 뒤에 지운 공 점은 되돌려도 안 살아남")

	# 모서리 맞추기 방법
	map.set_corners(rough)
	cal._start_mode(MatCalibration.Mode.CORNERS)
	cal.toggle_align()
	check(same(map.corners, rect), "모서리 맞추기에서도 정렬")
	cal.toggle_align()
	check(same(map.corners, rough), "모서리 맞추기 되돌리기")

	# 홀컵 맞추기에는 빨간 점이 없어서 아무 일도 안 해요
	map.holes = [{"x_mm": 300, "y_mm": 150}, {"x_mm": 4100, "y_mm": 150},
		{"x_mm": 4100, "y_mm": 1780}, {"x_mm": 300, "y_mm": 1780}]
	cal.begin(map)
	cal.align()
	check(same(map.corners, rough) and not cal.can_undo_align(), "홀컵 맞추기에서는 정렬 안 함")

	# 출발 원: 안쪽 끌기 = 옮기기, 가장자리 끌기 = 크기 (저장은 하지 않아요)
	map = MatMapping.new(Vector2(1920, 1080))
	cal.begin(map)
	var start := map.start_circle()
	var center := Vector2(start.x, start.y)
	check(cal.grab_circle(map.mm_to_pixel(center)) and cal._circle_drag == "move", "원 가운데를 잡으면 옮기기")
	cal.drag_circle(map.mm_to_pixel(center + Vector2(200, 100)))
	var moved := map.start_circle()
	check(near(Vector2(moved.x, moved.y), center + Vector2(200, 100)) and is_equal_approx(moved.z, start.z), "옮겨도 크기는 그대로")
	var at := Vector2(moved.x, moved.y)
	check(cal.grab_circle(map.mm_to_pixel(at + Vector2(moved.z, 0))) and cal._circle_drag == "size", "가장자리를 잡으면 크기")
	cal.drag_circle(map.mm_to_pixel(at + Vector2(300, 0)))
	check(absf(map.start_circle().z - 300.0) < 1.0, "반지름 300mm")
	cal.drag_circle(map.mm_to_pixel(at + Vector2(5000, 0)))
	check(is_equal_approx(map.start_circle().z, MatMapping.START_RADIUS_MAX), "너무 커지지 않음")
	check(not cal.grab_circle(map.mm_to_pixel(Vector2(3000, 300))), "원 밖은 안 잡힘")
	map.start_zone = {"x_mm": 900, "y_mm": 900, "radius_mm": 100}
	check(is_equal_approx(map.start_circle().z, MatMapping.START_RADIUS_MAX), "직접 맞춘 원은 볼트래커 값에 안 덮여요")

	cal.free()
	print("통과 %d개, 실패 %d개" % [passed, failed])
	if failed == 0:
		print("모두 통과!")
	quit(1 if failed > 0 else 0)
