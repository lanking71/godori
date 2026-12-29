class_name SutdaView
extends StageView
## 섯다의 정면 무대예요. 공통 무대(StageView)는 아래쪽 1/4을 글자 자리로 비워 두는데,
## 섯다는 패가 20장이라 그 자리까지 써서 패를 크게 보여 줘요. (공통 파일은 고치지 않아요)
## 패와 공의 길은 모두 at() 으로 자리를 정해서, 커져도 서로 어긋나지 않아요.

const SIDE := 20.0    ## 양옆에 남길 빈틈 (화면 픽셀)
const TOP := 14.0     ## 위에 남길 빈틈
const BOTTOM := 42.0  ## 아래: 공이 들어오는 자리
const WORDS := 0.26   ## 결과 글자가 쓰는 높이 (무대 높이의 26%)

## 결과 글자. 떠 있는 동안 글자 뒤를 어둡게 해서 패 위에서도 잘 읽혀요
var banner: BigBanner


func mm_scale() -> float:
	var target := game.stage_area().size
	return minf((size.x - 2 * SIDE) / target.y, (size.y - TOP - BOTTOM) / target.x)


func at(mm: Vector2) -> Vector2:
	var direction := 1.0 if game.mapping.start_circle().x < game.mapping.mat_mm.x / 2 else -1.0
	var offset := (mm - game.stage_area().get_center()) * direction * mm_scale()
	return Vector2(size.x / 2.0, (size.y + TOP - BOTTOM) / 2.0) + Vector2(offset.y, -offset.x)


func result_area() -> Rect2:
	return Rect2(0, size.y * (1.0 - WORDS), size.x, size.y * WORDS)


func _draw() -> void:
	super()
	if available() and banner != null and banner.visible:
		draw_rect(result_area().grow_individual(-2, 0, -2, -2), Color(0.02, 0.05, 0.08, 0.86 * banner._box.modulate.a))
