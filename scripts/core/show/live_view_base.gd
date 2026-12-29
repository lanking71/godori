class_name LiveViewBase
extends Control
## 공이 굴러가는 동안 모니터의 무대 자리에 뜨는 "작은 경기장 따라가기 화면"의 뼈대예요.
## 이 파일은 자리(position/size), 확대(zoom), 멈춘 뒤 1.4초 보여 주고 사라지기만 맡아요.
## 경기장 그리기는 게임이 이 클래스를 상속해서 _draw() 에서 해요. (zoom 0 = 전체, 1 = 공 쪽으로 다가감)
##
## 쓰는 법 (게임 쪽):
##   start()       공이 굴러가기 시작 → 화면이 떠요
##   zoom_to(1.0)  공 쪽으로 다가가요 (보통 공이 움직이는 동안)
##   finish()      공이 멈췄어요 → 1.4초 보여 주고 사라져요
##   cancel()      바로 지워요

const HOLD_SECONDS := 1.4  ## 멈춘 뒤 보여 주는 시간

var zoom := 0.0
var _tween: Tween


func _init() -> void:
	visible = false
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## 매트 화면에서 mm 의 오른쪽(+x)·아래(+y)가 실제로 어느 쪽에 보이는지 (90도 단위).
## canvas = 매트 창의 돌리기(180도 설정). 작은 경기장을 매트와 같은 방향으로 그릴 때 써요.
static func view_axes(mat: MatMapping, canvas: Transform2D = Transform2D.IDENTITY) -> Transform2D:
	var middle := mat.mat_mm / 2.0
	var right := canvas.basis_xform(mat.mm_to_pixel(middle + Vector2(100, 0)) - mat.mm_to_pixel(middle))
	var down := canvas.basis_xform(mat.mm_to_pixel(middle + Vector2(0, 100)) - mat.mm_to_pixel(middle))
	if absf(right.x) >= absf(right.y):
		return Transform2D(Vector2(signf(right.x), 0), Vector2(0, signf(down.y)), Vector2.ZERO)
	return Transform2D(Vector2(0, signf(right.y)), Vector2(signf(down.x), 0), Vector2.ZERO)


func start() -> void:
	cancel()
	visible = true
	zoom = 0.0
	queue_redraw()


func zoom_to(target: float, seconds := 0.8) -> void:
	if _tween:
		_tween.kill()
	if not is_inside_tree():
		zoom = target
		return
	_tween = create_tween()
	_tween.tween_method(_set_zoom, zoom, target, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func finish() -> void:
	if not visible:
		return
	if _tween:
		_tween.kill()
	if not is_inside_tree():
		visible = false
		return
	_tween = create_tween()
	_tween.tween_interval(HOLD_SECONDS)
	_tween.tween_callback(func(): visible = false)


func cancel() -> void:
	if _tween:
		_tween.kill()
		_tween = null
	visible = false


func _set_zoom(value: float) -> void:
	zoom = value
	queue_redraw()
