class_name LauncherIdle
extends Node
## 처음 메뉴가 보이는 동안 아무도 안 만지면 시간을 세고, 시간이 되면 런처로 돌아가려고 꺼요.
## LauncherLink.watch_idle() 이 만들어 줘요. 직접 만들 일은 거의 없어요.

## 이만큼(초) 동안 안 만지면 꺼요
var seconds := LauncherLink.IDLE_SECONDS
## "처음 메뉴가 지금 보이나?" 를 알려 주는 함수 (true/false)
var menu_showing: Callable = Callable()

var _elapsed := 0.0
var _fired := false
var _touched := false


## 시간만 세는 순수 함수예요 (시험하기 쉬워요).
## active 가 false(메뉴가 안 보임)거나 touched(누가 만짐)면 0 으로 돌아가요.
## seconds 이상이 되는 순간 true 를 딱 한 번 돌려줘요.
func advance(delta: float, active: bool, touched: bool) -> bool:
	if not active or touched:
		_elapsed = 0.0
		_fired = false
		return false
	_elapsed += delta
	if _elapsed >= seconds and not _fired:
		_fired = true
		return true
	return false


## 누가 만졌다고 알려 줘요 (다른 창의 입력도 main.gd 가 이걸로 알려 줘요)
func touch() -> void:
	_touched = true


## 터치·마우스 클릭·키·마우스 움직임이면 "만졌다" 예요
static func is_touch_event(event: InputEvent) -> bool:
	return event is InputEventScreenTouch or event is InputEventScreenDrag \
			or event is InputEventMouseButton or event is InputEventMouseMotion \
			or event is InputEventKey


func _input(event: InputEvent) -> void:
	if is_touch_event(event):
		touch()


func _process(delta: float) -> void:
	var active := menu_showing.is_valid() and bool(menu_showing.call())
	var touched := _touched
	_touched = false
	if advance(delta, active, touched):
		LauncherLink.quit_to_launcher(get_tree())
