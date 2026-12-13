class_name SettingsMenu
extends CanvasLayer
## F2 화면 설정 메뉴예요. (2번 화면 = 진행 창 위에 떠요)
## 1번 화면(매트 / 프로젝터)과 2번 화면(진행 / 모니터)을 어느 모니터에 띄울지 골라요.
## "화면 번호 보기" 를 누르면 모니터마다 큰 숫자가 잠깐 떠서 몇 번인지 알 수 있어요.
## "적용" 을 누르면 저장되고, 다음에 켜도 그대로예요.

## "적용" 을 눌렀을 때 하는 방송. main 이 받아서 창을 옮기고 저장해요.
signal applied
## "매트 맞추기" 버튼 (C 키와 같아요)
signal calibrate_requested
## "모서리 표시" 버튼 (K 키와 같아요)
signal corner_marks_requested
## "처음 설정으로" 버튼: 화면 설정을 처음으로 되돌리고 바로 적용해요
signal reset_requested

var _settings: DisplaySettings
var _mat_choice: OptionButton
var _main_choice: OptionButton
var _control_choice: OptionButton
var _test_check: CheckBox
var _rotate_check: CheckBox
var _full_check: CheckBox
var _info_check: CheckBox
## AI 음성 멘트 켜기/끄기 (main 이 VoiceBank 를 넣어 줘요)
var voice_bank: VoiceBank
var _voice_check: CheckBox
var _voice_note: Label
var _status_label: Label
var _orientation_choice: OptionButton
var _dim: ColorRect
var _panel: PanelContainer
var _screens_label: Label


func _ready() -> void:
	layer = 10
	visible = false
	_build()


## main 이 저장된 설정을 넘겨줘요.
func setup(settings: DisplaySettings) -> void:
	_settings = settings


func open() -> void:
	_refresh()
	visible = true


func close() -> void:
	visible = false


func toggle() -> void:
	if visible:
		close()
	else:
		open()


## 지금 연결된 모니터 목록으로 고르기 칸을 다시 채워요. (모니터를 꽂고 빼도 맞게)
func _refresh() -> void:
	var count := DisplayServer.get_screen_count()
	var lines: Array[String] = []
	for choice in [_mat_choice, _main_choice]:
		choice.clear()
	for i in range(count):
		var label := DisplaySettings.screen_label(i)
		lines.append(label)
		_mat_choice.add_item(label, i)
		_main_choice.add_item(label, i)
	_screens_label.text = "찾은 모니터 %d개\n%s" % [count, "\n".join(lines)]
	if _settings:
		_screens_label.text += "\n" + _settings.summary(count)
	_control_choice.clear()
	_control_choice.add_item("자동 (남는 모니터에)", DisplaySettings.CONTROL_AUTO)
	_control_choice.add_item("안 띄움 (메뉴는 2번 화면에)", DisplaySettings.CONTROL_OFF)
	for i in range(count):
		_control_choice.add_item(DisplaySettings.screen_label(i), i)
	if _settings:
		var fixed := _settings.fixed_for(count)
		_mat_choice.select(fixed.mat_screen)
		_main_choice.select(fixed.main_screen)
		var control := _settings.control_screen if _settings.control_screen < count else DisplaySettings.CONTROL_AUTO
		_control_choice.select(maxi(_control_choice.get_item_index(control), 0))
		_test_check.button_pressed = _settings.test_mode
		_rotate_check.button_pressed = _settings.mat_rotate_180
		_full_check.button_pressed = _settings.mat_full_window
		_info_check.button_pressed = _settings.show_info
		_orientation_choice.select(maxi(_orientation_choice.get_item_index(_settings.main_orientation), 0))
	_refresh_voice()


## AI 음성 멘트 칸: 목소리 파일이 없으면 회색으로 두고 안내해요.
func _refresh_voice() -> void:
	if voice_bank == null:
		_voice_check.disabled = true
		_voice_note.visible = false
		return
	voice_bank.reload()  # 메뉴를 열 때마다 파일이 새로 생겼는지 다시 봐요
	var has_files := voice_bank.has_files()
	_voice_check.disabled = not has_files
	_voice_check.set_pressed_no_signal(has_files and voice_bank.enabled)
	_voice_note.visible = not has_files  # 파일이 있을 때는 안내 줄을 숨겨서 메뉴가 길어지지 않게
	_voice_note.text = "목소리 파일이 없어요  (python tools/make_voices.py 로 만들어요. docs/MANUAL.md 참고)"


func _on_voice_toggled(pressed: bool) -> void:
	if voice_bank != null:
		voice_bank.set_enabled(pressed)  # 바로 저장돼요 ("적용" 을 누르지 않아도)


func _on_apply() -> void:
	if _settings:
		_settings.mat_screen = _mat_choice.get_selected_id()
		_settings.main_screen = _main_choice.get_selected_id()
		_settings.control_screen = _control_choice.get_selected_id()
		_settings.test_mode = _test_check.button_pressed
		_settings.mat_rotate_180 = _rotate_check.button_pressed
		_settings.mat_full_window = _full_check.button_pressed
		_settings.show_info = _info_check.button_pressed
		_settings.main_orientation = _orientation_choice.get_selected_id()
	close()
	applied.emit()


## 모니터마다 큰 번호를 2초 동안 띄워요.
func _on_identify() -> void:
	for i in range(DisplayServer.get_screen_count()):
		var popup := Window.new()
		popup.borderless = true
		popup.unfocusable = true
		popup.always_on_top = true
		popup.size = Vector2i(360, 360)
		var rect := DisplayServer.screen_get_usable_rect(i)
		popup.position = rect.position + (rect.size - popup.size) / 2
		var back := ColorRect.new()
		back.color = Color(0.1, 0.1, 0.1, 0.9)
		back.set_anchors_preset(Control.PRESET_FULL_RECT)
		popup.add_child(back)
		var number := Label.new()
		number.text = str(i + 1)
		number.add_theme_font_size_override("font_size", 240)
		number.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		number.set_anchors_preset(Control.PRESET_FULL_RECT)
		popup.add_child(number)
		add_child(popup)
		get_tree().create_timer(2.0).timeout.connect(popup.queue_free)


# ---------- 아래는 메뉴 모양 만들기 ----------

func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.92)
	dim.size = Vector2(1920, 1920)
	add_child(dim)
	_dim = dim

	var panel := PanelContainer.new()
	panel.position = Vector2(460, 150)
	panel.custom_minimum_size = Vector2(1000, 0)
	_panel = panel
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.2, 0.13)
	style.border_color = Color(1, 0.85, 0.4)
	style.set_border_width_all(3)
	style.set_corner_radius_all(16)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)  # (AI 음성 칸이 늘어서 줄 간격을 조금 줄였어요)
	margin.add_child(box)

	box.add_child(_label("화면 설정", 52, Color(1, 0.85, 0.4)))
	_screens_label = _label("", 20, Color(0.8, 0.9, 0.8))
	box.add_child(_screens_label)

	_mat_choice = OptionButton.new()
	box.add_child(_row("1번 화면 (매트 · 프로젝터)", _mat_choice))
	_main_choice = OptionButton.new()
	box.add_child(_row("2번 화면 (진행 · 모니터)", _main_choice))
	_control_choice = OptionButton.new()
	box.add_child(_row("3번 화면 (터치 메뉴)", _control_choice))

	_orientation_choice = OptionButton.new()
	_orientation_choice.add_item("세로 (기본)", 2)
	_orientation_choice.add_item("세로 (반대로 돌림)", 3)
	_orientation_choice.add_item("가로", 1)
	box.add_child(_row("2번 화면 방향", _orientation_choice))

	_rotate_check = CheckBox.new()
	_rotate_check.text = "1번 화면(매트) 그림을 180도 돌리기"
	_rotate_check.add_theme_font_size_override("font_size", 28)
	box.add_child(_rotate_check)

	_full_check = CheckBox.new()
	_full_check.text = "볼트래커를 프로젝터 그림 모서리로 맞췄어요 (K: 모서리 표시)"
	_full_check.add_theme_font_size_override("font_size", 26)
	box.add_child(_full_check)

	_info_check = CheckBox.new()
	_info_check.text = "2번 화면 아래에 안내 글씨 보이기 (연결 상태, 키 설명)"
	_info_check.add_theme_font_size_override("font_size", 26)
	box.add_child(_info_check)

	_voice_check = CheckBox.new()
	_voice_check.text = "AI 음성 멘트 (캐릭터가 말해요)"
	_voice_check.add_theme_font_size_override("font_size", 28)
	_voice_check.toggled.connect(_on_voice_toggled)
	box.add_child(_voice_check)
	_voice_note = _label("", 22, Color(1.0, 0.72, 0.5))
	box.add_child(_voice_note)

	_test_check = CheckBox.new()
	_test_check.text = "시험 모드 (모든 창을 작은 창으로, F11 과 같아요)"
	_test_check.add_theme_font_size_override("font_size", 28)
	box.add_child(_test_check)

	var store := "SQLite" if SettingsStore.uses_sqlite() else "파일 (SQLite 플러그인 없음)"
	var where := _label("설정 저장: %s\n%s" % [store, SettingsStore.location()], 20, Color(0.7, 0.7, 0.7))
	where.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	where.custom_minimum_size = Vector2(900, 0)
	box.add_child(where)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 20)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(buttons)
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 20)
	tools.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(tools)
	tools.add_child(_button("매트 맞추기 (C)", func(): close(); calibrate_requested.emit()))
	tools.add_child(_button("모서리 표시 (K)", func(): close(); corner_marks_requested.emit()))

	_status_label = _label("", 22, Color(0.75, 0.85, 0.75))
	_status_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_status_label.custom_minimum_size = Vector2(900, 0)
	box.add_child(_status_label)

	tools.add_child(_button("처음 설정으로", func(): close(); reset_requested.emit()))
	buttons.add_child(_button("화면 번호 보기", _on_identify))
	buttons.add_child(_button("적용", _on_apply))
	buttons.add_child(_button("닫기 (F2)", close))


## 화면 모양(가로 / 세로)에 맞게 메뉴 자리를 옮겨요.
func fit_screen(screen: Vector2) -> void:
	_panel.position = Vector2((screen.x - 1000) / 2.0, 12 if screen.x > screen.y else 300)


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _row(title: String, choice: OptionButton) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	var label := _label(title, 30, Color.WHITE)
	label.custom_minimum_size = Vector2(420, 0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_child(label)
	choice.add_theme_font_size_override("font_size", 28)
	choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(choice)
	return row


func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", 30)
	button.custom_minimum_size = Vector2(240, 70)
	button.pressed.connect(action)
	return button


## 볼트래커 연결 상태와 마지막 멈춤 자리 (아래 안내 글씨를 숨겨도 여기서 볼 수 있어요)
func set_status(text: String) -> void:
	if _status_label:
		_status_label.text = text
