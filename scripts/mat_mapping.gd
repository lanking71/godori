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

const SAVE_PATH := "user://mat_calibration.cfg"

## 모서리나 매트 크기가 바뀌면 하는 방송 (카드 배치를 다시 해요)
signal changed

## 매트 크기 (mm). golf_traker 의 HELLO 메시지로 받아서 바꿔요.
var mat_mm := Vector2(4420, 1920)
## 시작 구역 (mm). golf_traker 의 HELLO 메시지로 받아요. 매트 화면에 동그라미로 그려요.
var start_zone := {"x_mm": 375.2, "y_mm": 956.4, "radius_mm": 150.0}
## 홀컵 위치들 (mm). golf_traker 의 HELLO 메시지로 받아요. [{"id": 1, "x_mm": .., "y_mm": ..}, ...]
var holes: Array = []
## 홀컵 반지름 (mm). 표준 홀컵 지름 108mm
const HOLE_RADIUS_MM := 54.0
## 프로젝터 그림 안에서 매트 네 모서리 위치 (픽셀)
var corners := PackedVector2Array()
## C 키로 모서리를 직접 맞췄는지 (false 면 그림 가운데에 매트 비율 그대로 놓아요)
var calibrated := false
## 매트 화면 그림 크기 (픽셀)
var picture_size := Vector2(1920, 1080)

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


## 매트 크기가 바뀌면 (HELLO) 불러요. 아직 직접 맞추지 않았으면 기본 모서리도 다시 계산해요.
func set_mat_mm(new_mm: Vector2) -> void:
	mat_mm = new_mm
	if calibrated:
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


## 맞춘 모서리를 저장해요. (다음에 켜도 그대로)
func save() -> void:
	calibrated = true
	var cfg := ConfigFile.new()
	cfg.set_value("mat", "corners", corners)
	cfg.save(SAVE_PATH)


## 저장된 모서리가 있으면 불러와요.
func load_saved() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return false
	var saved = cfg.get_value("mat", "corners", null)
	if saved is PackedVector2Array and saved.size() == 4:
		calibrated = true
		set_corners(saved)
		return true
	return false
