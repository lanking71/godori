class_name MatMapping
extends RefCounted
## 매트 위 실제 위치(mm)를 1번 매트 화면(프로젝터) 그림 좌표(픽셀)로 바꿔주는 번역기예요.
##
## golf_traker 는 공 위치를 "매트 왼쪽 위가 (0, 0)" 인 mm 로 보내요.
## 프로젝터 그림에서 매트 네 모서리가 어디에 보이는지(corners)만 알면,
## 그 사이 어느 점이든 계산할 수 있어요. (원근 변환, homography)
##
## corners 순서: 왼쪽 위 → 오른쪽 위 → 오른쪽 아래 → 왼쪽 아래
## (golf_traker 화면에 보이는 매트 방향 기준)


## 모서리나 매트 크기가 바뀌면 하는 방송 (카드 배치를 다시 해요)
signal changed

## 매트 크기 (mm). golf_traker 의 HELLO 메시지로 받아서 바꿔요.
var mat_mm := Vector2(4420, 1920)
## 시작 구역 (mm). golf_traker 의 HELLO 메시지로 받아요. 매트 화면에 동그라미로 그려요.
var start_zone := {"x_mm": 375.2, "y_mm": 956.4, "radius_mm": 150.0}
## C 맞추기에서 직접 옮긴 출발 원 (x_mm, y_mm, 반지름 mm). 반지름이 0 이면 볼트래커 시작 구역을 그대로 써요.
var custom_start := Vector3.ZERO
const START_RADIUS_MIN := 50.0
const START_RADIUS_MAX := 600.0
## 홀컵 위치들 (mm). golf_traker 의 HELLO 메시지로 받아요. [{"id": 1, "x_mm": .., "y_mm": ..}, ...]
var holes: Array = []
## HELLO 에 들어 있던 홀컵 개수 (mm 가 비어 있는 것까지). holes 보다 많으면 볼트래커 쪽 홀컵 위치가 아직 안 정해진 거예요.
var holes_total := 0
## 홀컵 반지름 (mm). 표준 홀컵 지름 108mm
const HOLE_RADIUS_MM := 54.0
## 프로젝터 그림 안에서 매트 네 모서리 위치 (픽셀)
var corners := PackedVector2Array()
## C 키로 모서리를 직접 맞췄는지 (false 면 그림 가운데에 매트 비율 그대로 놓아요)
var calibrated := false
## true 면 볼트래커 매트(mm) = 프로젝터 그림 전체 (볼트래커가 그림 모서리로 맞췄을 때)
var full_window := false
## 매트 화면 그림 크기 (픽셀)
var picture_size := Vector2(1920, 1080)
## 매트 화면을 180° 돌렸는지. (모서리 값과 짝이라 공용 파일에 같이 저장해요. main 이 F2 값을 넣어 줘요)
var rotate_180 := false
## 방금 공용 파일(모든 게임 같이 쓰기)에서 값을 읽어 왔는지. main 이 보고 F2 값(돌림, 전체 창)을 맞춰요.
var shared_applied := false
## 마지막 저장이 공용 파일에도 됐는지 (매트 화면 안내에 써요)
var shared_saved := false

# 원근 변환 계수 (corners 가 바뀌면 다시 계산해요)
var _a := 0.0
var _b := 0.0
var _c := 0.0
var _d := 0.0
var _e := 0.0
var _f := 0.0
var _g := 0.0
var _h := 0.0


func _init(picture: Vector2 = Vector2(1920, 1080)) -> void:
	picture_size = picture
	set_corners(default_corners())


## 맞추기 전 기본 모서리: 그림 가운데에 매트 모양(가로:세로 비율) 그대로, 꽉 차게 놓아요.
func default_corners() -> PackedVector2Array:
	var fit := minf(picture_size.x / mat_mm.x, picture_size.y / mat_mm.y)
	var size := mat_mm * fit
	var top_left := (picture_size - size) / 2.0
	return PackedVector2Array([
		top_left, top_left + Vector2(size.x, 0), top_left + size, top_left + Vector2(0, size.y)])


## 그림 끝에서 조금 안쪽 (픽셀). 프로젝터는 그림 가장자리가 잘려 보일 수 있어서 안쪽에 표시해요.
const WINDOW_INSET := 40.0


## 그림 네 모서리에서 WINDOW_INSET 만큼 안쪽 (왼쪽 위 → 오른쪽 위 → 오른쪽 아래 → 왼쪽 아래)
## K 키로 보이는 십자 표시가 바로 이 자리예요.
func window_corners() -> PackedVector2Array:
	var a := Vector2(WINDOW_INSET, WINDOW_INSET)
	var b := picture_size - a
	return PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)])


## "볼트래커 매트 = 프로젝터 그림 전체" 켜기 / 끄기
## reset = true (F2 에서 방금 바꿨을 때): 켜면 그림 네 귀퉁이 십자로, 끄면 기본 자리로 모서리를 다시 놓고 저장해요.
## reset = false (게임을 켤 때): C 키로 맞춰 둔 값이 있으면 그대로 써요.
func set_full_window(on: bool, reset := false) -> void:
	full_window = on
	if on:
		if reset or not calibrated:
			set_corners(window_corners())
			if reset:
				save()
	elif reset:
		calibrated = false
		SettingsStore.set_values("mat", {"corners": null})
		set_corners(default_corners())
		_save_shared()  # 다른 게임이 예전 "그림 전체" 모서리를 계속 쓰지 않게 기본 자리를 공용에 적어요


## 매트 크기가 바뀌면 (HELLO) 불러요. 아직 직접 맞추지 않았으면 기본 모서리도 다시 계산해요.
func set_mat_mm(new_mm: Vector2) -> void:
	mat_mm = new_mm
	if calibrated or full_window:
		changed.emit()
	else:
		set_corners(default_corners())


## 매트 mm 크기 → 그 자리에서의 픽셀 크기 (대략)
func mm_size_to_pixel(center_mm: Vector2, size_mm: Vector2) -> Vector2:
	var half := size_mm / 2.0
	var left := mm_to_pixel(center_mm - Vector2(half.x, 0))
	var right := mm_to_pixel(center_mm + Vector2(half.x, 0))
	var up := mm_to_pixel(center_mm - Vector2(0, half.y))
	var down := mm_to_pixel(center_mm + Vector2(0, half.y))
	return Vector2(left.distance_to(right), up.distance_to(down))


## 매트 mm 위치 → 매트 화면 픽셀 위치
func mm_to_pixel(mm: Vector2) -> Vector2:
	var u := mm.x / mat_mm.x
	var v := mm.y / mat_mm.y
	var w := _g * u + _h * v + 1.0
	return Vector2((_a * u + _b * v + _c) / w, (_d * u + _e * v + _f) / w)


## 매트 화면 픽셀 위치 → 매트 mm 위치 (mm_to_pixel 의 반대)
func pixel_to_mm(pixel: Vector2) -> Vector2:
	# 3×3 원근 행렬의 역행렬로 계산해요
	var m := Basis(Vector3(_a, _d, _g), Vector3(_b, _e, _h), Vector3(_c, _f, 1.0))
	var r := m.inverse() * Vector3(pixel.x, pixel.y, 1.0)
	if is_zero_approx(r.z):
		return Vector2(-1, -1)
	return Vector2(r.x / r.z * mat_mm.x, r.y / r.z * mat_mm.y)


## 홀컵처럼 "mm 위치를 아는 점" 들이 매트 화면 어디에 보이는지(픽셀)로 모서리를 다시 계산해요.
## 점이 4개 넘게 있으면 가장 잘 맞는 답을 찾아요 (최소제곱). weights 가 크면 그 점을 더 믿어요.
func fit_to_points(mm_points: Array, pixel_points: Array, weights: Array = []) -> bool:
	if mm_points.size() < 4 or mm_points.size() != pixel_points.size():
		return false
	# 풀 값: a b c d e f g h (8개). 각 점마다 식 2개.
	var ata := []
	for i in range(8):
		var row := []
		row.resize(9)
		row.fill(0.0)
		ata.append(row)
	for k in range(mm_points.size()):
		var u: float = mm_points[k].x / mat_mm.x
		var v: float = mm_points[k].y / mat_mm.y
		var X: float = pixel_points[k].x
		var Y: float = pixel_points[k].y
		var w: float = weights[k] if k < weights.size() else 1.0
		var rows := [
			[u, v, 1.0, 0.0, 0.0, 0.0, -u * X, -v * X, X],
			[0.0, 0.0, 0.0, u, v, 1.0, -u * Y, -v * Y, Y],
		]
		for r in rows:
			for i in range(8):
				for j in range(9):
					ata[i][j] += w * r[i] * r[j]
	var h := _solve(ata)
	if h.is_empty():
		return false
	var a: float = h[0]; var b: float = h[1]; var c: float = h[2]
	var d: float = h[3]; var e: float = h[4]; var f: float = h[5]
	var g: float = h[6]; var hh: float = h[7]
	var new_corners := PackedVector2Array()
	for uv in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
		var den: float = g * uv.x + hh * uv.y + 1.0
		new_corners.append(Vector2((a * uv.x + b * uv.y + c) / den, (d * uv.x + e * uv.y + f) / den))
	set_corners(new_corners)
	return true


## 8×9 식(마지막 칸이 답 쪽)을 가우스 소거로 풀어요. 못 풀면 빈 배열.
static func _solve(m: Array) -> Array:
	var n := 8
	for col in range(n):
		var pivot := col
		for r in range(col + 1, n):
			if absf(m[r][col]) > absf(m[pivot][col]):
				pivot = r
		if absf(m[pivot][col]) < 1e-12:
			return []
		var tmp = m[col]
		m[col] = m[pivot]
		m[pivot] = tmp
		for r in range(n):
			if r == col:
				continue
			var factor: float = m[r][col] / m[col][col]
			for j in range(col, n + 1):
				m[r][j] -= factor * m[col][j]
	var result := []
	for i in range(n):
		result.append(m[i][n] / m[i][i])
	return result


## 네 모서리를 정하고 계산식을 다시 만들어요.
func set_corners(new_corners: PackedVector2Array) -> void:
	assert(new_corners.size() == 4)
	corners = new_corners.duplicate()
	var p0 := corners[0]
	var p1 := corners[1]
	var p2 := corners[2]
	var p3 := corners[3]
	# 정사각형(0~1) → 사각형(네 모서리) 원근 변환 공식 (Heckbert)
	var dx1 := p1.x - p2.x
	var dx2 := p3.x - p2.x
	var dx3 := p0.x - p1.x + p2.x - p3.x
	var dy1 := p1.y - p2.y
	var dy2 := p3.y - p2.y
	var dy3 := p0.y - p1.y + p2.y - p3.y
	if is_zero_approx(dx3) and is_zero_approx(dy3):
		_g = 0.0
		_h = 0.0
	else:
		var den := dx1 * dy2 - dx2 * dy1
		_g = (dx3 * dy2 - dx2 * dy3) / den
		_h = (dx1 * dy3 - dx3 * dy1) / den
	_a = p1.x - p0.x + _g * p1.x
	_b = p3.x - p0.x + _h * p3.x
	_c = p0.x
	_d = p1.y - p0.y + _g * p1.y
	_e = p3.y - p0.y + _h * p3.y
	_f = p0.y
	changed.emit()


## "자동 정렬": 손으로 얼추 맞춘 네 모서리를 반듯하게 정리한 새 모서리를 돌려줘요.
## 두 점씩 평균 자리로 옮기기 때문에 점이 아주 조금만 움직여요.
##   직사각형 (기본): 위·아래 선은 수평, 왼쪽·오른쪽 선은 수직
##   사다리꼴 허용: 마주 보는 두 선만 반듯하게 (길이가 더 많이 다른 쪽), 나머지 두 선의 기울기는 그대로
static func aligned_quad(source: PackedVector2Array, allow_trapezoid := false) -> PackedVector2Array:
	var result := source.duplicate()
	if result.size() != 4:
		return result
	var top := source[1] - source[0]
	var bottom := source[2] - source[3]
	var left := source[3] - source[0]
	var right := source[2] - source[1]
	# 보통은 1→2 선이 가로예요. 그림이 90° 돌아가 있으면 1→2 선이 세로가 돼요.
	var sideways := absf(top.x + bottom.x) < absf(top.y + bottom.y)
	# "1-2 / 4-3 선" 과 "1-4 / 2-3 선" 을 각각 반듯하게 할지
	var do_first := true
	var do_second := true
	if allow_trapezoid:
		var first_diff := absf(top.length() - bottom.length()) / maxf(top.length() + bottom.length(), 1.0)
		var second_diff := absf(left.length() - right.length()) / maxf(left.length() + right.length(), 1.0)
		do_first = first_diff >= second_diff
		do_second = not do_first
	var first_axis := 0 if sideways else 1  # 0 = x 를 똑같이 (세로 선), 1 = y 를 똑같이 (가로 선)
	if do_first:
		_level(result, 0, 1, first_axis)
		_level(result, 3, 2, first_axis)
	if do_second:
		_level(result, 0, 3, 1 - first_axis)
		_level(result, 1, 2, 1 - first_axis)
	return result


## 두 점의 x(axis 0) 또는 y(axis 1) 를 둘의 평균으로 맞춰요.
static func _level(points: PackedVector2Array, i: int, j: int, axis: int) -> void:
	var a := points[i]
	var b := points[j]
	var middle := (a[axis] + b[axis]) / 2.0
	a[axis] = middle
	b[axis] = middle
	points[i] = a
	points[j] = b


## 지금 그릴 출발 원 (x_mm, y_mm, 반지름 mm)
func start_circle() -> Vector3:
	if custom_start.z > 0.0:
		return custom_start
	return Vector3(float(start_zone.get("x_mm", 0.0)), float(start_zone.get("y_mm", 0.0)),
		float(start_zone.get("radius_mm", 150.0)))


## 출발 원을 옮기거나 키워요. 매트 밖으로 나가거나 너무 작고 커지지 않게 해요.
func set_start_circle(center: Vector2, radius: float) -> void:
	var c := center.clamp(Vector2.ZERO, mat_mm)
	custom_start = Vector3(c.x, c.y, clampf(radius, START_RADIUS_MIN, START_RADIUS_MAX))
	changed.emit()


## F2 의 "매트 맞춤 모든 게임 같이 쓰기" (기본 켜짐)
static func use_shared() -> bool:
	return bool(SettingsStore.get_value("mat", "use_shared", true))


func save_start_circle() -> void:
	if custom_start.z > 0.0:
		SettingsStore.set_values("mat", {"start_circle": custom_start.snappedf(0.01)})
		_save_shared()


## 맞춘 모서리를 저장해요. (다음에 켜도 그대로)
## "모든 게임 같이 쓰기" 가 켜져 있으면 공용 파일에도 같이 써요.
func save() -> void:
	calibrated = true
	SettingsStore.set_values("mat", {"corners": rounded_corners(corners)})
	_save_shared()


## 저장할 때 숫자가 지저분해지지 않게 소수점 둘째 자리까지만 남겨요. (1784.0001 → 1784, 117.99988 → 118)
static func rounded_corners(source: PackedVector2Array) -> PackedVector2Array:
	var result := PackedVector2Array()
	for point in source:
		result.append(Vector2(snappedf(point.x, 0.01), snappedf(point.y, 0.01)))
	return result


## F2 에서 "180° 돌림" 이나 "볼트래커 매트 = 그림 전체" 를 바꿨을 때 불러요.
## 이미 맞춘 값이 있거나 공용 파일이 있을 때만 써요. (맞춘 적 없는데 기본 자리를 공용에 적지 않게)
func save_shared_options() -> void:
	if not use_shared() or SharedMat.path() == "":
		return
	if calibrated or full_window or FileAccess.file_exists(SharedMat.path()):
		_save_shared()


## 공용 파일에 지금 값을 써요. 꺼져 있거나 묶음 밖이면 아무것도 안 해요.
func _save_shared() -> void:
	shared_saved = false
	if not use_shared() or SharedMat.path() == "":
		return
	var values := {
		"corners": rounded_corners(corners),
		"picture": picture_size,
		"mat_rotate_180": rotate_180,
		"mat_full_window": full_window,
	}
	if custom_start.z > 0.0:
		values["start_circle"] = custom_start.snappedf(0.01)
	shared_saved = SharedMat.save_values(values, SharedMat.game_id())


## 저장된 모서리가 있으면 불러와요. (true = 모서리를 불러왔어요)
## "모든 게임 같이 쓰기" 가 켜져 있으면:
##   1) 공용 파일이 있으면 그 값을 써요 (그림 크기가 다르면 비율로 바꿔요). 이 게임 settings 에도 복사해 둬요.
##   2) 공용 파일이 없고 이 게임에 맞춘 값이 있으면, 그 값으로 공용 파일을 새로 만들어요.
##   3) 둘 다 없으면 기본 자리.
## 꺼져 있으면 예전처럼 이 게임 settings 만 써요.
func load_saved() -> bool:
	shared_applied = false
	if not use_shared() or SharedMat.path() == "":
		return _load_own()
	var shared := SharedMat.load_values()
	if not shared.is_empty():
		_apply_shared(shared)
		return true
	var found := _load_own()
	if found or custom_start.z > 0.0:
		# 처음 한 번: 이미 C 를 해 둔 게임 하나만 켜도 다른 게임이 따라와요
		rotate_180 = bool(SettingsStore.get_value("display", "mat_rotate_180", false))
		full_window = bool(SettingsStore.get_value("display", "mat_full_window", false))
		_save_shared()
	return found


## 이 게임 자기 settings 의 값을 불러와요.
func _load_own() -> bool:
	var circle = SettingsStore.get_value("mat", "start_circle", null)
	if circle is Vector3:
		custom_start = circle
	var saved = SettingsStore.get_value("mat", "corners", null)
	if saved is PackedVector2Array and saved.size() == 4:
		calibrated = true
		set_corners(saved)
		return true
	return false


## 공용 파일 값을 써요. 모서리는 그림 크기 비율로 바꾸고, 이 게임 settings 에도 똑같이 복사해 둬요.
func _apply_shared(shared: Dictionary) -> void:
	var from: Vector2 = shared["picture"]
	var scale := picture_size / from
	var scaled := PackedVector2Array()
	for point in shared["corners"]:
		scaled.append(point * scale)
	scaled = rounded_corners(scaled)
	calibrated = true
	set_corners(scaled)
	custom_start = shared.get("start_circle", Vector3.ZERO)
	rotate_180 = bool(shared["mat_rotate_180"])
	full_window = bool(shared["mat_full_window"])
	shared_applied = true
	# 공용 파일이 없어져도 남게 이 게임 settings 에도 복사
	SettingsStore.set_values("mat", {
		"corners": scaled,
		"start_circle": custom_start if custom_start.z > 0.0 else null,
	})
