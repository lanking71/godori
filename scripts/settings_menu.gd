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
## "백업 불러오기" 로 설정을 되돌렸어요. main 이 게임을 처음부터 다시 시작해서 새 설정을 읽어요.
signal settings_restored

var _settings: DisplaySettings
var _mat_choice: OptionButton
var _main_choice: OptionButton
var _control_choice: OptionButton
var _test_check: CheckBox
var _rotate_check: CheckBox
var _full_check: CheckBox
var _shared_check: CheckBox
var _shared_label: Label
var _info_check: CheckBox
## AI 음성 멘트 켜기/끄기 (main 이 VoiceBank 를 넣어 줘요)
var voice_bank: VoiceBank
var _voice_check: CheckBox
var _voice_note: Label
var _miss_check: CheckBox
var _status_label: Label
var _orientation_choice: OptionButton
var _align_choice: OptionButton
## 난이도별 패 크기 배율 (main 이 Deck 을 넣어 줘요)
var deck: Deck
var _boost_choices: Array[OptionButton] = []
const BOOST_STEPS := [0.8, 0.9, 1.0, 1.1, 1.2, 1.3, 1.4, 1.5, 1.6]
var _dim: ColorRect
var _panel: PanelContainer
var _screens_label: Label
var _screen := Vector2(1920, 1080)
## 설정 저장 위치 안내 / 백업 결과 안내
var _where_label: Label
var _backup_note: Label
## "백업 불러오기" 창 (어두운 막 + 목록 상자)
var _backup_dialog: Control
var _backup_panel: PanelContainer
var _backup_box: VBoxContainer


func _ready() -> void:
	layer = 10
	visible = false
	_build()


## main 이 저장된 설정을 넘겨줘요.
func setup(settings: DisplaySettings) -> void:
	_settings = settings


func open() -> void:
	_refresh()
	_backup_dialog.visible = false
	visible = true
	_apply_fit()
	_apply_fit.call_deferred()  # 긴 글씨 줄바꿈이 끝난 뒤의 키로 한 번 더 맞춰요 (아래가 안 잘리게)


func close() -> void:
	_backup_dialog.visible = false
	visible = false


func toggle() -> void:
	if visible:
		close()
	else:
		open()


## 지금 연결된 모니터 목록으로 고르기 칸을 다시 채워요. (모니터를 꽂고 빼도 맞게)
func _refresh() -> void:
	_miss_check.set_pressed_no_signal(bool(SettingsStore.get_value("tracker", "miss_info", true)))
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
		_shared_check.button_pressed = _settings.use_shared_mat
		_info_check.button_pressed = _settings.show_info
		_orientation_choice.select(maxi(_orientation_choice.get_item_index(_settings.main_orientation), 0))
		_align_choice.select(1 if _settings.align_trapezoid else 0)
	_refresh_voice()
	_refresh_boosts()
	_where_label.text = SettingsStore.describe()
	_refresh_shared_label()
	_backup_note.text = ""


## 패 크기 배율 칸. settings 파일에 직접 적은 값(예: 1.25)도 목록에 넣어서 보여 줘요.
func _refresh_boosts() -> void:
	if deck == null:
		return
	for i in range(_boost_choices.size()):
		var values: Array = BOOST_STEPS.duplicate()
		var now: float = deck.level_boosts[i]
		if not values.any(func(v): return is_equal_approx(v, now)):
			values.append(now)
			values.sort()
		var choice := _boost_choices[i]
		choice.clear()
		for value in values:
			choice.add_item("%s %s배" % [Deck.LEVEL_NAMES[i], String.num(value, 2)])
			choice.set_item_metadata(choice.item_count - 1, value)
			if is_equal_approx(value, now):
				choice.select(choice.item_count - 1)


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


## "공용 매트 맞춤 사용 중 (...)" 한 줄을 지금 체크 상태에 맞게 바꿔요.
func _refresh_shared_label() -> void:
	_shared_label.text = SharedMat.describe(_shared_check.button_pressed)


func _on_apply() -> void:
	if _settings:
		_settings.mat_screen = _mat_choice.get_selected_id()
		_settings.main_screen = _main_choice.get_selected_id()
		_settings.control_screen = _control_choice.get_selected_id()
		_settings.test_mode = _test_check.button_pressed
		_settings.mat_rotate_180 = _rotate_check.button_pressed
		_settings.mat_full_window = _full_check.button_pressed
		_settings.use_shared_mat = _shared_check.button_pressed
		_settings.show_info = _info_check.button_pressed
		_settings.main_orientation = _orientation_choice.get_selected_id()
		_settings.align_trapezoid = _align_choice.get_selected_id() == 1
	if deck:
		var values := []
		for choice in _boost_choices:
			values.append(choice.get_selected_metadata())
		deck.set_boosts(values)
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

	_align_choice = OptionButton.new()
	_align_choice.add_item("직사각형 (기본)", 0)
	_align_choice.add_item("사다리꼴 허용", 1)
	box.add_child(_row("자동 정렬 (C 맞추기)", _align_choice))

	var boosts := HBoxContainer.new()
	boosts.add_theme_constant_override("separation", 10)
	for i in range(3):
		var choice := OptionButton.new()
		choice.add_theme_font_size_override("font_size", 26)
		choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boosts.add_child(choice)
		_boost_choices.append(choice)
	var boost_row := HBoxContainer.new()
	boost_row.add_theme_constant_override("separation", 20)
	var boost_label := _label("패 크기 배율", 30, Color.WHITE)
	boost_label.custom_minimum_size = Vector2(420, 0)
	boost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	boost_row.add_child(boost_label)
	boosts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boost_row.add_child(boosts)
	box.add_child(boost_row)

	_rotate_check = CheckBox.new()
	_rotate_check.text = "1번 화면(매트) 그림을 180도 돌리기"
	_rotate_check.add_theme_font_size_override("font_size", 28)
	box.add_child(_rotate_check)

	_full_check = CheckBox.new()
	_full_check.text = "볼트래커를 프로젝터 그림 모서리로 맞췄어요 (K: 모서리 표시)"
	_full_check.add_theme_font_size_override("font_size", 26)
	box.add_child(_full_check)

	_shared_check = CheckBox.new()
	_shared_check.text = "매트 맞춤·화면 설정 모든 게임 같이 쓰기"
	_shared_check.add_theme_font_size_override("font_size", 28)
	_shared_check.toggled.connect(func(_on: bool): _refresh_shared_label())
	box.add_child(_shared_check)
	_shared_label = _label("", 20, Color(0.7, 0.85, 0.7))
	box.add_child(_shared_label)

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

	_miss_check = CheckBox.new()
	_miss_check.text = "낙장 때 멈춘 좌표 보여 주기 (현장 확인용)"
	_miss_check.add_theme_font_size_override("font_size", 28)
	_miss_check.toggled.connect(func(on): SettingsStore.set_values("tracker", {"miss_info": on}))
	box.add_child(_miss_check)

	_test_check = CheckBox.new()
	_test_check.text = "시험 모드 (모든 창을 작은 창으로, F11 과 같아요)"
	_test_check.add_theme_font_size_override("font_size", 28)
	box.add_child(_test_check)

	_where_label = _label(SettingsStore.describe(), 18, Color(0.7, 0.7, 0.7))
	_where_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_where_label.custom_minimum_size = Vector2(900, 0)
	box.add_child(_where_label)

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
	# 설정 백업 / 백업 불러오기 (매트 맞추기까지 모든 설정을 복사해 둬요)
	var backups := HBoxContainer.new()
	backups.add_theme_constant_override("separation", 20)
	backups.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(backups)
	backups.add_child(_button("설정 백업", _on_backup))
	backups.add_child(_button("백업 불러오기", _open_backup_list))
	_backup_note = _label("", 20, Color(0.75, 0.95, 0.8))
	box.add_child(_backup_note)
	buttons.add_child(_button("화면 번호 보기", _on_identify))
	buttons.add_child(_button("적용", _on_apply))
	buttons.add_child(_button("닫기 (F2)", close))
	_build_backup_dialog()


## 화면 모양(가로 / 세로)에 맞게 메뉴 자리를 옮겨요.
func fit_screen(screen: Vector2) -> void:
	_screen = screen
	_apply_fit()
	_backup_panel.position = Vector2((screen.x - 900) / 2.0, 30 if screen.x > screen.y else 240)


## 메뉴를 화면 가운데 위쪽에 놓아요. 가로 화면에서 메뉴가 화면보다 길면 맞게 줄여요.
func _apply_fit() -> void:
	var landscape := _screen.x > _screen.y
	var height := maxf(_panel.get_combined_minimum_size().y, 100.0)
	var factor := clampf((_screen.y - 24.0) / height, 0.5, 1.0) if landscape else 1.0
	_panel.pivot_offset = Vector2(500, 0)  # 위쪽 가운데를 기준으로 줄여요
	_panel.scale = Vector2(factor, factor)
	_panel.position = Vector2((_screen.x - 1000) / 2.0, 12 if landscape else 300)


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


# ---------- 설정 백업 / 백업 불러오기 ----------

## "설정 백업": settings/backup/날짜_시간/ 에 지금 설정을 복사해요. (최근 10개만 남겨요)
func _on_backup() -> void:
	var backup_name := SettingsStore.backup()
	if backup_name == "":
		_backup_note.text = "백업하지 못했어요 (저장된 설정이 아직 없거나 폴더에 쓸 수 없어요)"
		_backup_note.add_theme_color_override("font_color", Color(1, 0.7, 0.5))
	else:
		_backup_note.text = "백업했어요: %s  (최근 %d개만 남겨요)" % [SettingsStore.backup_label(backup_name), SettingsStore.MAX_BACKUPS]
		_backup_note.add_theme_color_override("font_color", Color(0.75, 0.95, 0.8))
	_apply_fit()


func _build_backup_dialog() -> void:
	_backup_dialog = Control.new()
	_backup_dialog.visible = false
	add_child(_backup_dialog)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.85)
	dim.size = Vector2(1920, 1920)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP  # 뒤의 버튼이 눌리지 않게 막아요
	_backup_dialog.add_child(dim)
	_backup_panel = PanelContainer.new()
	_backup_panel.custom_minimum_size = Vector2(900, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.16, 0.12)
	style.border_color = Color(1, 0.85, 0.4)
	style.set_border_width_all(4)
	style.set_corner_radius_all(20)
	_backup_panel.add_theme_stylebox_override("panel", style)
	_backup_dialog.add_child(_backup_panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	_backup_panel.add_child(margin)
	_backup_box = VBoxContainer.new()
	_backup_box.add_theme_constant_override("separation", 8)
	margin.add_child(_backup_box)


## 백업 목록 (새것부터). 하나를 누르면 확인 화면으로 가요.
func _open_backup_list() -> void:
	_clear_backup_box()
	_backup_box.add_child(_label("백업 불러오기", 46, Color(1, 0.85, 0.4)))
	var names := SettingsStore.list_backups()
	if names.is_empty():
		_backup_box.add_child(_label("백업이 아직 없어요.\n먼저 '설정 백업' 을 눌러 주세요.", 28, Color.WHITE))
	else:
		_backup_box.add_child(_label("되돌릴 백업을 눌러 주세요", 26, Color(0.85, 0.95, 0.88)))
	for backup_name in names:
		var button := _button(SettingsStore.backup_label(backup_name), _confirm_restore.bind(backup_name))
		button.custom_minimum_size = Vector2(840, 60)
		_backup_box.add_child(button)
	var close_button := _button("닫기", func(): _backup_dialog.visible = false)
	_backup_box.add_child(close_button)
	_backup_dialog.visible = true


func _confirm_restore(backup_name: String) -> void:
	_clear_backup_box()
	_backup_box.add_child(_label("이 백업으로 되돌릴까요?", 44, Color(1, 0.85, 0.4)))
	_backup_box.add_child(_label(SettingsStore.backup_label(backup_name), 34, Color.WHITE))
	var note := _label("지금 설정은 되돌리기 전에 자동으로 백업돼요.\n되돌리면 게임이 처음 화면으로 다시 시작해요.", 26, Color(0.85, 0.95, 0.88))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(840, 0)
	_backup_box.add_child(note)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(_button("되돌리기", _do_restore.bind(backup_name)))
	row.add_child(_button("취소", _open_backup_list))
	_backup_box.add_child(row)


func _do_restore(backup_name: String) -> void:
	var error := SettingsStore.restore(backup_name)
	if error != "":
		_clear_backup_box()
		_backup_box.add_child(_label("되돌리지 못했어요", 44, Color(1, 0.6, 0.5)))
		var why := _label(error, 28, Color.WHITE)
		why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		why.custom_minimum_size = Vector2(840, 0)
		_backup_box.add_child(why)
		_backup_box.add_child(_button("목록으로", _open_backup_list))
		return
	_backup_dialog.visible = false
	close()
	settings_restored.emit()


func _clear_backup_box() -> void:
	for child in _backup_box.get_children():
		_backup_box.remove_child(child)
		child.queue_free()
