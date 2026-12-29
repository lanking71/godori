class_name SutdaMenu
extends StartMenu
## 섯다의 처음 메뉴: 공통 메뉴(StartMenu)에 "패 보기" 묶음만 하나 더 붙였어요.
## 공통 파일은 모든 게임이 같아야 해서 고치지 않고, 여기서 이어받아요.

## 0 = 몇 초 보여 주고 엎기, 1 = 계속 앞면
var card_view := 0
var view_choice: ViewChoice


## seconds = 잠깐 보기일 때 보여 주는 시간 (버튼 글자용)
func setup_view(info: Dictionary, seconds: int) -> void:
	view_choice = ViewChoice.new(seconds)
	view_choice.picked.connect(func(i): _set_and_refresh("card_view", i))
	panel.add_child(view_choice)
	setup(info)


func open() -> void:
	card_view = clampi(int(SettingsStore.get_value("game", "card_view", 0)), 0, 1)
	super()


func choice() -> Dictionary:
	return super().merged({"card_view": card_view})


func start() -> void:
	if not start_button.disabled:
		SettingsStore.set_values("game", {"card_view": card_view})
	super()


func _refresh() -> void:
	if view_choice:
		view_choice.value = card_view
	super()


func _arrange(wide: bool, width: float) -> void:
	super(wide, width)
	if view_choice == null:
		return
	if wide:  # 터치 창: 멀리건 카드를 줄이고 그 오른쪽에
		var mull := Rect2(40, 732, 1090, 136)
		_place(_mull_card, mull)
		_mull_label.add_theme_font_size_override("font_size", 64)
		_mull_help.add_theme_font_size_override("font_size", 28)
		_place(_mull_label, Rect2(72, 740, 390, 80))
		_place(_mull_help, Rect2(74, 812, 390, 44))
		_place(mulligan_picker, Rect2(470, 734, 640, 132))
		view_choice.side_title = true
		_place(view_choice, Rect2(1154, 732, width + 40 - 1154, 136))
		view_choice.place()
	else:  # 정면 창: 난이도 줄 아래에 한 줄 더, 친구 칸은 그만큼 낮게
		var top := level_choice.position.y + level_choice.size.y + 10.0
		view_choice.side_title = true
		_place(view_choice, Rect2(40, top, width, 98))
		view_choice.place()
		_place_characters(top + 114.0, _mull_card.position.y - 16.0, width)
