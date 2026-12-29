class_name LauncherLink
extends RefCounted
## 런처("퍼터존 게임 천국")와 이어 주는 도구 모음이에요. 규칙은 런처 저장소의 docs/GAME_SIDE.md 에 있어요.
##
## 런처는 게임을 `게임.exe -- --from-launcher` 로 켜요. 이 "쪽지"(--from-launcher)가 있을 때만
## 🏠 버튼과 3분 자동 종료가 생겨요. 쪽지 없이 혼자 켜면 지금과 똑같이 동작해요.
## 게임이 꺼지면 런처가 알아서 돌아와요. 그래서 게임은 "끄기"만 하면 돼요.
##
## 새 게임에 붙이는 법(처음 메뉴 / 우승 화면)은 CLAUDE.md 7번 아래 "런처에 붙이기" 에 예제가 있어요.

const FLAG := "--from-launcher"
## 처음 메뉴에서 아무도 안 만지면 이만큼(초) 뒤에 저절로 꺼요
const IDLE_SECONDS := 180.0
const HOME_TEXT := "🏠  다른 게임 고르기"
const HOME_FONT_SIZE := 40

## 시험용: -1 자동(진짜 명령줄을 봐요) / 0 쪽지 없음 / 1 쪽지 있음
static var _forced := -1
## 끄기 전에 할 일들 (등록한 순서대로 해요)
static var _before_quit: Array[Callable] = []
## 한 번만 끄게 막는 표시
static var _quitting := false
## 진짜로 끄는 일. 시험에서는 이걸 바꿔 끼워서 진짜 꺼지지 않게 해요. (비어 있으면 tree.quit())
static var quit_action: Callable = Callable()
## 🏠 버튼을 누를 때 낼 소리. main.gd 가 효과음 담당(SoundBoard)의 "select" 로 이어 줘요. (비어 있으면 조용히)
static var press_sound: Callable = Callable()


## 쪽지(--from-launcher)가 있나요?
static func from_launcher() -> bool:
	if _forced >= 0:
		return _forced == 1
	return FLAG in OS.get_cmdline_user_args()


## 시험용: -1 자동 / 0 쪽지 없음 / 1 쪽지 있음
static func force_for_test(mode: int) -> void:
	_forced = mode


## 시험이 끝나면 모든 상태를 처음으로 돌려요
static func reset_for_test() -> void:
	_forced = -1
	_before_quit.clear()
	_quitting = false
	quit_action = Callable()
	press_sound = Callable()


## 끄기 전에 할 일을 등록해요 (설정 저장, 볼트래커 끊기 …). 등록한 순서대로 해요.
static func on_before_quit(action: Callable) -> void:
	_before_quit.append(action)


## 등록한 일을 모두 지워요 (장면을 다시 불러올 때 예전 것이 남지 않게)
static func clear_before_quit() -> void:
	_before_quit.clear()


## 등록한 일을 차례로 하고 마지막에 끄기. 두 번 눌러도 한 번만 해요.
## 하나가 안 돼도(예: 이미 사라진 것) 다음 일은 계속해요.
static func quit_to_launcher(tree: SceneTree) -> void:
	if _quitting:
		return
	_quitting = true
	for action in _before_quit:
		if action.is_valid():
			action.call()
		else:
			push_warning("[런처] 끄기 전 할 일 하나를 건너뛰었어요 (이미 없어졌어요)")
	if quit_action.is_valid():
		quit_action.call(tree)
	else:
		tree.quit()


## 큰 "🏠 다른 게임 고르기" 버튼을 만들어 parent 에 붙여요. 쪽지가 없으면 아무것도 안 만들고 null.
## parent 는 Control 도 되고 터치 버튼 층(CanvasLayer)도 돼요. rect 는 버튼 자리와 크기 (높이 100 이상이 좋아요. 터치로 누르기 쉬워야 해요)
static func add_home_button(parent: Node, rect: Rect2, text: String = HOME_TEXT) -> Button:
	if not from_launcher():
		return null
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", HOME_FONT_SIZE)
	button.position = rect.position
	button.size = rect.size
	button.pressed.connect(_on_home_pressed.bind(button))
	parent.add_child(button)
	return button


static func _on_home_pressed(button: Button) -> void:
	if press_sound.is_valid():
		press_sound.call()
	if button.is_inside_tree():
		quit_to_launcher(button.get_tree())


## 처음 메뉴에서 seconds 동안 아무도 안 만지면 저절로 끄는 감시자를 host 아래에 붙여요.
## menu_showing 은 "처음 메뉴가 지금 보이나?" 를 true/false 로 알려 주는 함수예요.
## (게임을 하는 중에는 false 를 돌려줘서 세지 않게 해요). 쪽지가 없으면 null.
static func watch_idle(host: Node, menu_showing: Callable, seconds: float = IDLE_SECONDS) -> LauncherIdle:
	if not from_launcher():
		return null
	var idle := LauncherIdle.new()
	idle.seconds = seconds
	idle.menu_showing = menu_showing
	host.add_child(idle)
	return idle
