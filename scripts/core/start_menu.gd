class_name StartMenu
extends CanvasLayer
## 모든 게임이 같이 쓰는 처음 메뉴예요. 기준은 볼링이에요.
##   위 = 인원 / 홀 / 난이도 묶음   가운데 = 캐릭터 8칸   그 아래 = MULLIGAN   맨 아래 = [게임 시작]
## 게임은 MatGame.start_menu()로 값만 보내요. 빈 목록을 보낸 묶음은 사라지고, 남은 묶음이 자리를 나눠 가져요.
##   {"title": "볼링 퍼팅", "counts": [1, 2, 3, 4], "holes": [9, 18],
##    "levels": ["아마", "프로", "투어프로"], "mulligan": true,
##    "characters": [{"id": "penguin", "name": "펭귄"}]}      # 안 보내면 바다 친구 8명
## 인원, 홀, 난이도, 멀리건은 지난번 값을 기억하고, 캐릭터는 늘 새로 골라요.

signal start_requested(choice: Dictionary)  ## {"players": [id], "count", "holes", "level", "mulligans"}
signal character_picked(id: String)         ## 인사 소리용
signal level_picked(level: int)             ## 매트에 미리 보기용

const PANEL := Vector2(1040, 1000)       ## 정면 창 (터치 창이 없을 때)
const WIDE_PANEL := Vector2(1840, 1030)  ## 터치 창
const GOLD := Color(1, 0.85, 0.35)

var count := 1
var holes := 0
var level := 0
var mulligans := 0
var picked: Array[String] = []
var panel := Control.new()
var count_choice: MenuChoice
var hole_choice: MenuChoice
var level_choice: MenuChoice
var mulligan_picker: MulliganPicker
var character_buttons: Array[Button] = []
var start_button := StartButton.new()
## 런처에서 켰을 때만 있는 "다른 게임 고르기" 버튼. 혼자 켜면 null
var home_button: Button
var _counts := []
var _holes := []
var _levels := []
var _characters := []
var _title := Label.new()
var _mull_card := Panel.new()
var _mull_label := Label.new()
var _mull_help := Label.new()
var _dim := ColorRect.new()
var _screen := Vector2(1920, 1080)
var _wide := false


func _init() -> void:
	layer = 8  # 규칙·설정 버튼(9)과 설정 메뉴(10)는 이 위에 보여요
	hide()
	_dim.color = Color(0.01, 0.02, 0.08, 0.99)
	_dim.size = Vector2(1920, 1920)
	add_child(_dim)
	add_child(panel)


## 게임이 보낸 값으로 한 번만 만들어요.
func setup(info: Dictionary) -> void:
	_counts = info.get("counts", [1, 2, 3, 4])
	_holes = info.get("holes", [9, 18])
	_levels = info.get("levels", ["아마", "프로", "투어프로"])
	_characters = info.get("characters", SeaFriends.IDS.map(func(id): return {"id": id, "name": SeaFriends.NAMES[id]}))
	_add_label(_title, str(info.get("title", "")), 76, GOLD)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count_choice = _add_choice("인원", MenuChoice.Icon.PEOPLE, _counts.map(func(n): return "%d명" % n), Color("5ec8ff"),
		func(i): set_count(_counts[i]))
	hole_choice = _add_choice("홀", MenuChoice.Icon.FLAG, _holes.map(func(n): return "%d홀" % n), Color("7be495"),
		func(i): _set_and_refresh("holes", _holes[i]))
	level_choice = _add_choice("난이도", MenuChoice.Icon.STAR, _levels, Color("c9a2ff"), _pick_level)
	_mull_card.add_theme_stylebox_override("panel", MenuChoice.card_style(GOLD))
	_mull_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(_mull_card)
	_add_label(_mull_label, "MULLIGAN", 84, GOLD)
	_add_label(_mull_help, "한 홀에 다시 칠 수 있는 기회", 40, Color.WHITE)
	for part in [_mull_card, _mull_label, _mull_help]:
		part.visible = info.get("mulligan", true)
	if info.get("mulligan", true):
		mulligan_picker = MulliganPicker.new()
		mulligan_picker.picked.connect(func(i): _set_and_refresh("mulligans", i))
		panel.add_child(mulligan_picker)
	for who in _characters:
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(toggle.bind(who.id))
		button.draw.connect(_draw_character.bind(button, who))
		panel.add_child(button)
		character_buttons.append(button)
	start_button.text = "▶  게임 시작"
	start_button.focus_mode = Control.FOCUS_NONE
	start_button.pressed.connect(start)
	panel.add_child(start_button)
	home_button = LauncherLink.add_home_button(self, Rect2(20, 20, 420, 100))
	fit(_screen, _wide)


func _add_label(label: Label, text: String, size: int, color: Color) -> void:
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	panel.add_child(label)


## 고를 것이 없는 묶음은 만들지 않아요 (null).
func _add_choice(title: String, icon: MenuChoice.Icon, labels: Array, accent: Color, action: Callable) -> MenuChoice:
	if labels.is_empty():
		return null
	var choice := MenuChoice.new(title, icon, Array(labels, TYPE_STRING, "", null), accent)
	choice.picked.connect(action)
	panel.add_child(choice)
	return choice


# ---------- 고르기 ----------

func open() -> void:
	count = _saved("count", _counts, 1 if _counts.is_empty() else _counts[mini(1, _counts.size() - 1)])
	holes = _saved("holes", _holes, 0 if _holes.is_empty() else _holes[0])
	level = clampi(int(SettingsStore.get_value("game", "level", 0)), 0, maxi(_levels.size() - 1, 0))
	mulligans = MatGame.saved_mulligans() if mulligan_picker else 0
	picked.clear()
	show()
	_refresh()


## 지난번 값이 지금 고를 수 있는 값일 때만 써요.
func _saved(key: String, allowed: Array, default: int) -> int:
	var value := int(SettingsStore.get_value("game", key, default))
	return value if value in allowed else default


func set_count(value: int) -> void:
	count = value
	if picked.size() > count:
		picked.resize(count)
	_refresh()


func _pick_level(value: int) -> void:
	_set_and_refresh("level", value)
	level_picked.emit(level)


func _set_and_refresh(key: StringName, value: int) -> void:
	set(key, value)
	_refresh()


func toggle(id: String) -> void:
	var had := id in picked
	if had:
		picked.erase(id)
	elif picked.size() < count:
		picked.append(id)
	elif count == 1:
		picked.assign([id])
	_refresh()
	if not had and id in picked:
		character_picked.emit(id)


func choice() -> Dictionary:
	return {"players": Array(picked), "count": count, "holes": holes, "level": level, "mulligans": mulligans}


func start() -> void:
	if start_button.disabled:
		return
	var values := {"count": count, "holes": holes, "level": level}
	if mulligan_picker:
		values["mulligans"] = mulligans
	SettingsStore.set_values("game", values)
	hide()
	start_requested.emit(choice())


func _refresh() -> void:
	if count_choice:
		count_choice.value = _counts.find(count)
	if hole_choice:
		hole_choice.value = _holes.find(holes)
	if level_choice:
		level_choice.value = level
	if mulligan_picker:
		mulligan_picker.value = mulligans
	for button in character_buttons:
		button.queue_redraw()
	start_button.disabled = not _characters.is_empty() and picked.size() != count


func _draw_character(button: Button, who: Dictionary) -> void:
	var number := picked.find(who.id)
	var r := button.size.y * 0.23
	if number >= 0:
		button.draw_rect(Rect2(Vector2.ZERO, button.size), Color(1, 0.8, 0.25, 0.25))
		button.draw_rect(Rect2(Vector2.ZERO, button.size), Color(1, 0.82, 0.3), false, 6.0)
	ShowFace.draw(button, who.id, Vector2(button.size.x / 2.0, button.size.y * 0.43), r, "happy" if number >= 0 else "idle")
	var text: String = who.name + ("" if number < 0 else "  %d번" % (number + 1))
	button.draw_string(ThemeDB.fallback_font, Vector2(0, button.size.y - 15.0), text, HORIZONTAL_ALIGNMENT_CENTER,
		button.size.x, int(r * 0.75), Color.WHITE)


# ---------- 자리 ----------

## wide = 터치 창. 아니면 정면 창 가운데에 좁게 놓아요.
func fit(screen: Vector2, wide: bool) -> void:
	_screen = screen
	_wide = wide
	var size := WIDE_PANEL if wide else PANEL
	var factor := minf(1.0, minf(screen.x / size.x, (screen.y - 20.0) / size.y))
	panel.size = size
	panel.scale = Vector2(factor, factor)
	panel.position = (screen - size * factor) / 2.0
	if wide:
		panel.position.y = 20.0
	if home_button:
		_place(home_button, Rect2(40, 20, 480, 100) if wide else Rect2(20, 20, 420, 100))
	_arrange(wide, size.x - 80.0)


func _arrange(wide: bool, width: float) -> void:
	_place(_title, Rect2(40, 0, width, 106))
	var top := 108.0
	# 묶음 폭은 고를 칸 수에 맞춰 나눠요. 세 묶음이 다 있으면 볼링과 같은 자리예요.
	if wide:
		top = _place_row([[count_choice, 166.0], [hole_choice, 188.0], [level_choice, 224.0]], top, 188, width, 24)
	else:
		top = _place_row([[count_choice, 1.0]], top, 98, width, 10)
		top = _place_row([[hole_choice, 183.0], [level_choice, 194.7]], top, 98, width, 10)
	var start_rect := Rect2(40, 898, width, 125) if wide else Rect2(40, 870, width, 110)
	_place(start_button, start_rect)
	start_button.add_theme_font_size_override("font_size", 60 if wide else 48)
	var bottom := start_rect.position.y - 30.0
	if mulligan_picker:
		var card := Rect2(40, 732, width, 136) if wide else Rect2(40, 718, width, 124)
		var y := card.position.y
		_place(_mull_card, card)
		_mull_label.add_theme_font_size_override("font_size", 84 if wide else 54)
		_mull_help.add_theme_font_size_override("font_size", 40 if wide else 25)
		_place(_mull_label, Rect2(72, y + 6, 520, 124) if wide else Rect2(66, y + 6, 350, 72))
		_place(_mull_help, Rect2(590, y + 6, 540, 124) if wide else Rect2(68, y + 74, 350, 40))
		_place(mulligan_picker, Rect2(1140, y + 2, 640, 132) if wide else Rect2(420, y + 1, 570, 122))
		bottom = y - 16.0
	_place_characters(top + (0.0 if wide else 6.0), bottom, width)


## 있는 묶음만 한 줄에 놓고, 다음 줄이 시작할 자리를 돌려줘요.
func _place_row(items: Array, top: float, height: float, width: float, gap: float) -> float:
	var shown := items.filter(func(item): return item[0] != null)
	if shown.is_empty():
		return top
	var sum := 0.0
	for item in shown:
		sum += item[1] * item[0].buttons.size()
	var x := 40.0
	for item in shown:
		var part: float = (width - gap * (shown.size() - 1)) * item[1] * item[0].buttons.size() / sum
		item[0].side_title = not _wide
		_place(item[0], Rect2(x, top, part, height))
		item[0].place()
		x += part + gap
	return top + height + (20.0 if _wide else 10.0)


func _place_characters(top: float, bottom: float, width: float) -> void:
	if character_buttons.is_empty():
		return
	var columns := mini(4, character_buttons.size())
	var rows := ceilf(character_buttons.size() / float(columns))
	var gap := Vector2(20, 16 if _wide else 10)
	var cell := (Vector2(width, bottom - top) - gap * Vector2(columns - 1, rows - 1)) / Vector2(columns, rows)
	for i in character_buttons.size():
		_place(character_buttons[i], Rect2(Vector2(40, top) + (cell + gap) * Vector2(i % columns, floorf(i / float(columns))), cell))


func _place(part: Control, rect: Rect2) -> void:
	part.position = rect.position
	part.size = rect.size
