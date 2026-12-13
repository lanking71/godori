extends Node2D
## 섯다 퍼팅 게임: 화면 2개로 해요.
##   1번 화면 (MatWindow, 프로젝터 → 매트): 패만 깔려 있고, 공이 멈춘 패가 뒤집혀요.
##   2번 화면 (이 창, 모니터): 인원 고르기, 차례, 좌악~ 나오는 큰 카드, 결과와 승자.
## 공 신호는 매트 창 안의 InputSource 에서 와요: golf_traker(진짜 공) 또는 매트 창 왼쪽 클릭.
## 키 (어느 창에서 눌러도 돼요): R = 같은 인원으로 새 판, M = 인원 다시 고르기,
##                               C = 매트 좌표 맞추기 (켜기/저장), S = 소리 끄기/켜기, F11 = 시험 모드(작은 창) ↔ 실전 모드, F2 = 화면 설정(모니터 고르기),
##                               + / - = 매트의 패 크기 키우기/줄이기

@onready var mat_window: MatWindow = $MatWindow
@onready var deck: Deck = $MatWindow/Deck
@onready var ball_marker: BallMarker = $MatWindow/BallMarker
@onready var ball_trail: BallTrail = $MatWindow/BallTrail
@onready var input_source: InputSource = $MatWindow/InputSource
@onready var mouse_simulator: MouseSimulator = $MatWindow/InputSource/MouseSimulator
@onready var tracker_client: GolfTrackerClient = $MatWindow/InputSource/GolfTrackerClient
@onready var calibration: MatCalibration = $MatWindow/MatCalibration
@onready var tracker_label: Label = $TrackerLabel
@onready var mat_view: MatView = $MatWindow/MatView
@onready var game: GameManager = $GameManager
@onready var reveal_spot: RevealSpot = $RevealSpot
@onready var turn_label: Label = $TurnLabel
@onready var info_label: Label = $InfoLabel
@onready var scoreboard: Scoreboard = $Scoreboard
@onready var celebration: Celebration = $Celebration
@onready var start_menu: CanvasLayer = $StartMenu
@onready var player_buttons: HBoxContainer = $StartMenu/Panel/PlayerButtons
@onready var sounds: SoundBoard = $SoundBoard
## 캐릭터 고르기 화면 (인원을 고르면 시작 화면 위에 나와요)
var picker := CharacterPicker.new()
## 지금 차례인 캐릭터의 큰 얼굴 (위쪽 차례 글씨 옆)
var turn_banner := TurnBanner.new()
## 음성 안내 (V 키로 켜고 끄기)
var announcer := Announcer.new()
## 터치 모니터용 큰 버튼 층 (다시 하기). 축하 화면보다 위에 있어요.
var touch_layer := CanvasLayer.new()
var restart_button := Button.new()
var _screen_size := Vector2(1080, 1920)
var _portrait := true
@onready var settings_menu: SettingsMenu = $SettingsMenu
@onready var settings_button: Button = $StartMenu/Panel/SettingsButton
@onready var backdrop: MonitorBackdrop = $Background
@onready var help_label: Label = $HelpLabel

## 어느 모니터에 어떤 창을 띄울지 (F2 화면 설정 메뉴에서 바꿔요)
## 시험 모드: 두 창 모두 작게 띄워서 시뮬레이터 등 다른 프로그램을 같이 쓸 수 있어요.
## 실전 모드: 매트 창은 프로젝터에 전체화면, 이 창은 모니터에 전체화면.
var display := DisplaySettings.new()

## 2장을 다 친 사람들 (좌악~ 이 끝나면 매트의 그 사람 패를 흐리게 해요)
var _done_waiting: Array[int] = []
## 모니터 아래 접속 상태 글자와 마지막 멈춤 자리 글자
var _tracker_text := ""
var _stop_line := ""
## 지금 적용된 "볼트래커 = 프로젝터 그림" 값 (-1 = 아직 적용 전)
var _full_window_applied := -1
## 판이 끝났을 때 띄울 축하 글씨 [위, 가운데, 아래]. 마지막 좌악~ 이 끝나면 띄워요.
var _ending_text: Array = []
## 우승 축하에 얼굴로 보여 줄 캐릭터 id (비기면 여러 명)
var _ending_ids: Array = []

## 판이 끝났을 때 낼 소리. 마지막 좌악~ 이 끝난 다음에 내요.
var _ending_sound := ""
## 처음 화면에서 난이도를 고르는 중인지 (아니면 인원 고르는 중)
## 고른 난이도 (0 아마, 1 프로, 2 투어프로). 게임을 켜면 아마로 시작하고, 다시 하기를 해도 그대로예요.
var _selected_level := 0
## 3번 화면: 터치 모니터(가로)에 띄우는 메뉴 창. 켜져 있으면 버튼은 모두 여기로 옮겨요.
var control_window := ControlWindow.new()
var _control_on := false
var level_buttons: HBoxContainer
## 지난번에 고른 캐릭터를 저장하는 칸 (SettingsStore)
const CHARACTER_SECTION := "characters"
const LEVEL_COLORS := [Color(0.1, 0.5, 0.3), Color(0.12, 0.35, 0.6), Color(0.55, 0.12, 0.2)]


func _ready() -> void:
	add_child(announcer)
	add_child(turn_banner)
	control_window.visible = false
	add_child(control_window)
	control_window.window_input.connect(_on_mat_window_input)  # 터치 창에서 누른 키도 받아요
	_build_touch_layer()
	_style_start_menu()
	# 창 모드: 저장해 둔 모드(시험 / 실전)로 창을 놓아요. F11 로 바꿔요.
	display.load_saved()
	_apply_window_mode.call_deferred()  # 창이 다 만들어진 다음에 옮겨요
	settings_menu.setup(display)
	settings_menu.applied.connect(_on_display_settings_applied)
	settings_menu.calibrate_requested.connect(_toggle_calibration)
	settings_menu.corner_marks_requested.connect(_toggle_corner_marks)
	settings_menu.reset_requested.connect(_reset_display_settings)
	settings_button.pressed.connect(settings_menu.open)
	# 매트 mm → 매트 화면 픽셀 번역기. 저장해 둔 모서리가 있으면 불러와요.
	var mapping := MatMapping.new(Vector2(mat_window.mat_size))
	mapping.load_saved()
	tracker_client.mapping = mapping
	deck.mapping = mapping
	mapping.changed.connect(deck.relayout)
	deck.layout_changed.connect(_on_deck_layout_changed)
	mat_view.set_mapping(mapping)
	tracker_client.connection_changed.connect(_on_tracker_connection_changed)
	calibration.finished.connect(_on_calibration_finished)
	calibration.mode_changed.connect(_show_calibration_help)
	input_source.ball_stopped.connect(_on_ball_stopped)
	input_source.ball_lost.connect(_on_ball_lost)
	input_source.notice.connect(_on_notice)
	# 공 궤적 그리기 (golf_traker 가 보내는 실시간 좌표)
	input_source.ball_track_started.connect(func(_s): ball_trail.start(); mat_view.clear_stop())
	input_source.stop_seen.connect(_on_stop_seen)
	input_source.ball_moved.connect(func(point, _s): ball_trail.add_point(point))
	input_source.ball_path.connect(func(path, _s): ball_trail.finish(path))
	input_source.ball_track_cancelled.connect(func(_s): ball_trail.clear())
	reveal_spot.reveal_finished.connect(_on_reveal_finished)
	game.turn_changed.connect(_on_turn_changed)
	game.round_finished.connect(_on_round_finished)
	game.player_done.connect(func(index): _done_waiting.append(index))
	# 패 돌리기 연출: 한 장마다 "슉-탁", 다 놓이면 2초 보여주고, 엎을 때 "휙"
	deck.card_dealt.connect(func(_i): sounds.play("deal", randf_range(0.9, 1.1)))
	deck.all_cards_shown.connect(func(): info_label.text = "패를 잘 보세요! 2초 뒤에 엎어요")
	deck.cards_hiding.connect(func(): sounds.play("flip"))
	deck.deal_finished.connect(_on_deal_finished)
	# 매트 창에서 누른 키도 여기로 보내요.
	mat_window.window_input.connect(_on_mat_window_input)
	# 캐릭터 고르기 화면: 다 고르고 "시작!" 을 누르면 게임이 시작돼요.
	picker.sounds = sounds
	picker.visible = false
	start_menu.add_child(picker)
	picker.finished.connect(_on_characters_chosen)
	picker.cancelled.connect(_show_count_panel)
	# 1명 ~ 4명 버튼을 (5명 버튼은 숨겨요) 누르면 캐릭터 고르기로 넘어가요.
	for i in range(player_buttons.get_child_count()):
		var button: Button = player_buttons.get_child(i)
		button.pressed.connect(_pick_characters.bind(i + 1))
	show_start_menu()


## 처음 화면을 보여줘요. 인원 버튼 아래에 난이도 버튼이 있어요. 이때는 공 신호를 받지 않아요.
func show_start_menu() -> void:
	start_menu.visible = true
	_show_count_panel()
	restart_button.visible = false
	_place_restart_button(false)
	input_source.accepting = false
	reveal_spot.clear()
	celebration.dismiss()
	_set_turn_face("")
	deck.deal()  # 매트에는 뒷면 카드가 깔려 있어요
	info_label.text = ""  # 뒤에 비치지 않게
	if _control_on:
		# 메뉴는 터치 화면에 있어요. 2번 화면에는 안내만
		turn_label.text = "섯다 퍼팅"
		info_label.text = "터치 화면에서 인원, 난이도, 캐릭터를 골라 주세요"
	_choose_level(_selected_level, false)


## 난이도를 골라요. 매트 위 패 크기가 바로 바뀌고, 고른 버튼이 밝게 빛나요.
func _choose_level(value: int, with_sound := true) -> void:
	_selected_level = value
	deck.set_level(value)
	if with_sound:
		sounds.play("flip")
	for i in range(level_buttons.get_child_count()):
		var button: Button = level_buttons.get_child(i)
		var on := i == value
		_style_button(button, LEVEL_COLORS[i], Color(1, 0.85, 0.3) if on else Color(0.45, 0.45, 0.45))
		for state in ["normal", "hover", "pressed", "focus"]:
			(button.get_theme_stylebox(state) as StyleBoxFlat).set_border_width_all(10 if on else 3)
		button.modulate = Color.WHITE if on else Color(0.6, 0.6, 0.6)
		var name_label: Label = button.get_child(1)
		name_label.text = ("✔ " if on else "") + Deck.LEVEL_NAMES[i]
	start_menu.get_node("Panel/Hint").text = "난이도 %s · 인원을 누르면 캐릭터를 골라요" % deck.level_name()


## 인원 고르기 화면(Panel)을 보여 주고 캐릭터 고르기 화면은 숨겨요.
func _show_count_panel() -> void:
	picker.visible = false
	start_menu.get_node("Panel").visible = true


## 인원을 골랐어요 → 캐릭터 고르기 화면으로. 지난번과 인원이 같으면 "지난번 그대로" 버튼이 나와요.
func _pick_characters(count: int) -> void:
	sounds.play("flip")
	start_menu.get_node("Panel").visible = false
	picker.open(count, SettingsStore.get_value(CHARACTER_SECTION, "last", []))


## 캐릭터를 다 골랐어요. 지난 선택으로 저장해 두고 게임을 시작해요.
func _on_characters_chosen(ids: Array) -> void:
	SettingsStore.set_values(CHARACTER_SECTION, {"last": ids})
	game.character_ids.clear()
	for id in ids:
		game.character_ids.append(str(id))
	start_game(ids.size())


## 고른 인원으로 게임을 시작해요.
func start_game(count: int) -> void:
	game.player_count = count
	picker.visible = false
	start_menu.visible = false
	restart_button.visible = true
	new_round()


## 새로 섞어서 깔고, 새 판을 시작해요.
func new_round() -> void:
	deck.deal_animated()  # 사람이 돌리듯이 한 장씩 쫘악 → 2초 보여주고 → 엎어요
	ball_trail.clear()
	sounds.play("shuffle")
	_ending_sound = ""
	_ending_text = []
	_ending_ids = []
	_done_waiting.clear()
	announcer.stop()
	celebration.dismiss()
	for card in deck.cards:
		card.flipped.connect(_on_card_flipped)
	reveal_spot.clear()
	input_source.accepting = false  # 패를 다 돌리고 엎을 때까지 기다려요 (_on_deal_finished)
	info_label.text = "패를 돌리고 있어요..."
	game.start_round()
	_update_players_label()


## 패 돌리기 연출이 끝났어요 → 이제 공을 받아요.
func _on_deal_finished() -> void:
	if start_menu.visible or game.is_finished:
		return
	input_source.accepting = true
	info_label.text = "공을 쳐 주세요"
	sounds.play("turn")


func _unhandled_input(event: InputEvent) -> void:
	_handle_key(event)


func _on_mat_window_input(event: InputEvent) -> void:
	if event is InputEventKey:
		_handle_key(event)


func _handle_key(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode == KEY_F2 or (settings_menu.visible and event.keycode == KEY_ESCAPE):
		settings_menu.toggle()
		return
	if settings_menu.visible:
		return  # 설정 메뉴가 열려 있을 때는 다른 키를 무시해요
	if event.keycode == KEY_F11:
		_toggle_test_mode()
		return
	if event.keycode == KEY_C:
		_toggle_calibration()
		return
	if event.keycode in [KEY_EQUAL, KEY_PLUS, KEY_KP_ADD, KEY_MINUS, KEY_KP_SUBTRACT]:
		var step := -0.05 if event.keycode in [KEY_MINUS, KEY_KP_SUBTRACT] else 0.05
		var factor := deck.change_size(step)
		info_label.text = "%s 패 크기 %d%% (+ / - 키)" % [deck.level_name(), roundi(factor * 100)] + _hole_warning()
		return
	if event.keycode in [KEY_BRACKETLEFT, KEY_BRACKETRIGHT]:
		var spread := deck.change_spread(-0.05 if event.keycode == KEY_BRACKETLEFT else 0.05)
		info_label.text = "패 간격 %d%% ([ / ] 키)" % roundi(spread * 100) + _hole_warning()
		return
	if event.keycode == KEY_K:
		_toggle_corner_marks()
		return
	if event.keycode == KEY_V:
		info_label.text = "음성 안내를 켰어요" if announcer.toggle() else "음성 안내를 껐어요"
		return
	if event.keycode == KEY_S:
		info_label.text = "소리 켰어요" if sounds.toggle() else "소리 껐어요"
		return
	if calibration.active:
		if event.keycode == KEY_TAB:
			if calibration.has_holes():
				calibration.toggle_mode()
			else:
				info_label.text = "홀컵 맞추기를 쓸 수 없어요\n" + _holes_missing_text()
		elif event.keycode == KEY_BACKSPACE:
			calibration.remove_last()
		return
	if start_menu.visible:
		# 캐릭터 고르는 중: 백스페이스 = 되돌리기, 엔터 = 시작
		if picker.visible:
			if event.keycode == KEY_BACKSPACE:
				picker.undo()
			elif event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
				picker.start()
			return
		# 처음 화면에서는 키로도 골라요. 인원은 1 ~ 4, 난이도는 Q 아마 / W 프로 / E 투어프로
		if event.keycode >= KEY_1 and event.keycode <= KEY_4:
			_pick_characters(event.keycode - KEY_0)
		elif event.keycode in [KEY_Q, KEY_W, KEY_E]:
			_choose_level([KEY_Q, KEY_W, KEY_E].find(event.keycode))
		return
	match event.keycode:
		KEY_R:
			new_round()
		KEY_M:
			show_start_menu()


## "공이 여기서 멈췄어요" 방송을 받으면 하는 일이에요.
func _on_ball_stopped(point: Vector2, source: String) -> void:
	if ball_trail.rolling:
		ball_trail.finish()  # 결과에 궤적 점이 없었으면 여기서 멈춤 처리
	if game.is_finished or start_menu.visible:
		return
	if source == "마우스":
		ball_marker.show_at(point)  # 진짜 공은 매트 위에 있으니 마우스일 때만 그려요
	var card := deck.card_at(point)
	_note_stop_result("빈 곳" if card == null else ("이미 뒤집힌 패" if card.is_face_up else card.card_name))
	if card == null or card.is_face_up:
		_miss("빈 곳이에요!" if card == null else "이미 뒤집힌 패예요!")
		return
	input_source.accepting = false  # 뒤집고 좌악~ 연출이 끝날 때까지 다음 공을 받지 않아요
	sounds.play("flip")
	card.flip()


## 공이 매트 밖으로 나갔을 때 (golf_traker 의 RESULT LOST)
func _on_ball_lost(_source: String) -> void:
	if ball_trail.rolling:
		ball_trail.finish()
	if game.is_finished or start_menu.visible:
		return
	_miss("공이 매트 밖으로 나갔어요!")


func _toggle_corner_marks() -> void:
	var on := mat_view.toggle_corner_marks()
	info_label.text = ("매트에 모서리 표시를 켰어요.\n볼트래커 매트 맞추기에서 이 4개 점을 순서대로 찍으세요 (K: 끄기)"
		if on else "모서리 표시를 껐어요")


## 공 궤적, 멈춘 자리 십자, 마우스 공 표시를 모두 지워요.
func _clear_ball_marks() -> void:
	ball_trail.clear()
	mat_view.clear_stop()
	ball_marker.visible = false


## 빗나갔어요: 기회를 하나 써요. 3번 다 쓰면 이번 패는 못 가져가요.
func _miss(what: String) -> void:
	sounds.play("miss")
	# 어디에 멈췄는지 잠깐 보여 준 다음 궤적을 지워요 (그 사이 다음 공을 치면 그대로 둬요)
	get_tree().create_timer(1.5).timeout.connect(func():
		if not ball_trail.rolling:
			_clear_ball_marks())
	var who: String = game.current_player()["name"]
	var result := game.on_miss()
	if game.is_finished:
		return  # 마지막 사람이 기회를 다 써서 판이 끝났어요 (결과 글자가 나와요)
	if result["forfeit"]:
		info_label.text = "%s\n%s 차례는 기회 3번을 다 써서 끝났어요" % [what, who]
	elif result["left"] > 0:
		info_label.text = "%s 기회는 %d회 남았습니다" % [what, result["left"]]
	else:
		info_label.text = what
	announcer.stop()
	announcer.say(info_label.text.replace("\n", " "))
	if result["forfeit"]:
		announcer.say(_turn_speech())
	_update_turn_label()
	_update_players_label()


## golf_traker 가 보내는 안내 (공 준비됨, 굴러가는 중 …)
func _on_notice(text: String) -> void:
	if game.is_finished or start_menu.visible or calibration.active:
		return
	info_label.text = text


func _on_tracker_connection_changed(connected: bool, text: String) -> void:
	_tracker_text = text
	_update_tracker_label()
	control_window.set_link(connected, text)  # 터치 화면 맨 아래에도 연결 상태


## 공이 멈춘 자리를 매트에 흰 십자로, 모니터 아래에 mm 숫자로 보여줘요.
## 흰 십자가 진짜 공 위에 안 그려지면 → C 키로 매트를 다시 맞춰야 해요.
func _on_stop_seen(point: Vector2, mm: Vector2, accepted: bool) -> void:
	if calibration.active:
		calibration.add_ball_stop(mm)  # 공 맞추기 점 하나 더
	var mm_text := "" if mm.x < 0 else "%d, %d mm" % [roundi(mm.x), roundi(mm.y)]
	mat_view.show_stop(point, mm_text)
	_stop_line = "마지막 멈춤: " + (mm_text if mm_text != "" else "마우스")
	if not accepted:
		_stop_line += " → 지금은 공을 받지 않아요"
	_update_tracker_label()


## 공이 멈춘 결과를 모니터 아래 줄에 덧붙여요.
func _note_stop_result(text: String) -> void:
	_stop_line += " → " + text
	_update_tracker_label()


func _update_tracker_label() -> void:
	tracker_label.text = _tracker_text + ("" if _stop_line == "" else "\n" + _stop_line)
	settings_menu.set_status(tracker_label.text)  # 아래 글씨를 숨겨도 설정 메뉴에서 볼 수 있어요


## C 키: 매트 좌표 맞추기를 켜고 끄기
func _toggle_calibration() -> void:
	if calibration.active:
		calibration.end()
		return
	calibration.begin(tracker_client.mapping)
	mouse_simulator.enabled = false
	input_source.accepting = false
	_show_calibration_help()


func _show_calibration_help() -> void:
	match calibration.mode:
		MatCalibration.Mode.BALL:
			info_label.text = "매트 맞추기: 빨간 점 4개를 매트 모서리에 끌어 맞추고 C 저장\n(더 정확히: 공을 쳐서 생긴 주황 동그라미를 진짜 공 위로 · 지금 %d번)" \
				% calibration.ball_count()
		MatCalibration.Mode.HOLES:
			info_label.text = "홀컵 맞추기\n파란 동그라미를 진짜 홀컵 위로 끌어요 · C 저장 · Tab 바꾸기"
		_:
			info_label.text = "모서리 맞추기\n빨간 점 4개를 매트 모서리에 맞춰요 · C 저장 · Tab 바꾸기"


## 홀컵 맞추기를 못 쓰는 까닭
func _holes_missing_text() -> String:
	var map := tracker_client.mapping
	if not tracker_client.is_connected_to_tracker():
		return "(볼트래커와 연결이 안 돼서 홀컵 맞추기는 못 써요)"
	if map.holes_total == 0:
		return "(볼트래커가 홀컵 자리를 보내지 않아서 홀컵 맞추기는 못 써요)"
	return "(볼트래커에 홀컵 %d개가 있지만 자리가 아직 안 정해져서 홀컵 맞추기는 못 써요)" % map.holes_total


func _on_calibration_finished() -> void:
	mouse_simulator.enabled = true
	input_source.accepting = not (game.is_finished or start_menu.visible)
	info_label.text = "매트 좌표를 저장했어요" + _hole_warning()


## 1번 매트에서 카드가 다 뒤집히면 → 2번 모니터에서 좌악~
func _on_card_flipped(card: Card) -> void:
	var player := game.current_player()
	# 매트(프로젝터)에는 글자를 넣지 않아요. 누구 패인지는 2번 모니터에서 얼굴과 이름으로 보여요.
	_clear_ball_marks()  # 패를 가져갔으니 공 궤적을 지워서 매트를 깔끔하게
	var first_card: bool = int(player["slots"]) == 0
	info_label.text = "%s 이(가) %s 을(를) 가져갔어요!" % [player["name"], card.card_name]
	announcer.say_now("%s, %s!" % [player["name"], card.card_name])
	if first_card:
		info_label.text += "\n한 장 더 쳐 주세요!"
	reveal_spot.reveal(card, player["name"], player.get("character", ""))
	sounds.play("slide")
	game.give_card(card)  # 여기서 다음 사람 차례로 넘어가요
	_update_players_label()


func _on_reveal_finished() -> void:
	# 가져간 패는 매트에서 사라지게 해요. (그 자리에 공이 멈추면 "빈 곳")
	for player in game.players:
		for card in player["cards"]:
			card.remove_from_mat()
	_done_waiting.clear()
	if not game.is_finished:
		input_source.accepting = true
		sounds.play("turn")  # 좌악~ 이 끝나면 다음 차례 "띵"
		return
	await get_tree().create_timer(0.6).timeout
	if not game.is_finished or _ending_text.is_empty():
		return  # 그 사이에 R 이나 M 을 눌렀어요
	if _ending_sound != "":
		sounds.play(_ending_sound)  # 승리 팡파레!
		_ending_sound = ""
	celebration.celebrate(_ending_text[0], _ending_text[1], _ending_text[2], _ending_ids)
	_place_restart_button(true)  # 축하 화면에서는 다시 하기 버튼을 크게, 가운데 아래에
	_ending_text = []


func _on_turn_changed(_player: Dictionary) -> void:
	_update_turn_label()
	turn_banner.pop()  # 얼굴이 통 튀어나와요
	_update_players_label()
	announcer.say(_turn_speech())


## 말로 하는 차례 안내
func _turn_speech() -> String:
	if game.is_finished or game.players.is_empty():
		return ""
	var player := game.current_player()
	if int(player["slots"]) == 0:
		return "%s 차례예요." % player["name"]
	return "%s, 두 번째 패를 쳐 주세요." % player["name"]


## 위쪽 큰 글자: 누구 차례 · 몇 번째 패 · 남은 기회
func _update_turn_label() -> void:
	if game.is_finished or game.players.is_empty():
		return
	var player := game.current_player()
	var which := "첫 번째 패" if int(player["slots"]) == 0 else "두 번째 패"
	turn_label.text = "%s 차례예요!  ·  %s  ·  기회 %d/%d" % [
		player["name"], which, game.tries_left(), GameManager.MAX_TRIES]
	_set_turn_face(player.get("character", ""))


## 위쪽 큰 얼굴을 바꾸고, 매트에는 그 캐릭터의 색만 아주 살짝 깔아요. id 가 비면 다 치워요.
func _set_turn_face(id: String) -> void:
	turn_banner.show_character(id)
	mat_view.set_turn_color(Characters.color_of(id) if turn_banner.visible else Color.BLACK)
	_layout_turn()


func _on_round_finished(_players: Array) -> void:
	var result := game.last_result
	_ending_ids = []
	_set_turn_face("")
	if result["redeal"]:
		turn_label.text = "다시 해요!"
		_ending_sound = "draw"
		_ending_text = ["다시 해요!", result["reason"], _restart_hint()]
		info_label.text = ("%s 다시 해요" if result["reason"].ends_with("서")
			else "%s 이(가) 나와서 다시 해요") % result["reason"]
	elif game.players.size() == 1:
		var hand: Dictionary = result["results"][0]
		turn_label.text = "내 족보: %s" % hand["name"]
		_ending_ids = [game.players[0].get("character", "")]
		_set_turn_face(_ending_ids[0])
		turn_banner.pop()
		_ending_sound = "win"
		_ending_text = ["축하합니다!", hand["name"], "족보 점수 %d" % hand["score"]]
		info_label.text = _restart_hint()
	else:
		var winner_names: Array[String] = []
		for i in result["winners"]:
			winner_names.append(game.players[i]["name"])
			_ending_ids.append(game.players[i].get("character", ""))
		var best: Dictionary = result["results"][result["winners"][0]]
		if winner_names.size() == 1:
			turn_label.text = "%s 우승! (%s)" % [winner_names[0], best["name"]]
			_set_turn_face(_ending_ids[0])
			turn_banner.pop()
			_ending_sound = "win"
			_ending_text = ["최종 우승자를 축하합니다!", "%s 우승!" % winner_names[0], best["name"]]
		else:
			turn_label.text = "무승부! (%s)" % ", ".join(winner_names)
			_ending_sound = "win"
			_ending_text = ["공동 우승을 축하합니다!", "공동 우승!", best["name"]]
		info_label.text = _restart_hint()
	_update_players_label()
	if not _ending_text.is_empty():
		announcer.say("%s %s. %s" % [_ending_text[0], _ending_text[1], _ending_text[2]])


## 오른쪽 점수판을 다시 그려요.
func _update_players_label() -> void:
	scoreboard.refresh(game, game.last_result if game.is_finished else {})


## F11: 시험 모드 ↔ 실전 모드. 고른 모드는 저장돼서 다음에 켜도 그대로예요.
func _toggle_test_mode() -> void:
	display.test_mode = not display.test_mode
	display.save()
	_apply_window_mode()
	if display.test_mode:
		info_label.text = "시험 모드: 창을 작게 했어요 (F11: 실전 모드)"
	else:
		info_label.text = "실전 모드: 창을 전체화면으로 (F11: 시험 모드)"


## 화면 설정 메뉴에서 "처음 설정으로" 를 누르면: 모니터 고르기를 처음으로 되돌리고 바로 적용해요
func _reset_display_settings() -> void:
	display.reset_screens()
	display.save()
	_apply_window_mode()
	info_label.text = "화면 설정을 처음으로 되돌렸어요 (F2 에서 다시 고를 수 있어요)"


## 화면 설정 메뉴에서 "적용" 을 누르면
func _on_display_settings_applied() -> void:
	display.save()
	_apply_window_mode()
	info_label.text = "화면 설정을 저장했어요 (F2: 화면 설정)"


## 저장된 화면 설정대로 두 창을 놓아요.
func _apply_window_mode() -> void:
	var count := DisplayServer.get_screen_count()
	var fixed := display.fixed_for(count)
	var two_screens := display.uses_two_screens(count)
	mat_window.apply_mode(display.test_mode, fixed.mat_screen, two_screens)
	mat_window.set_rotated(display.mat_rotate_180)
	# F2 에서 "볼트래커를 프로젝터 그림 모서리로" 를 방금 바꿨으면 모서리를 다시 놓아요
	var full_changed: bool = _full_window_applied != -1 and _full_window_applied != int(display.mat_full_window)
	tracker_client.mapping.set_full_window(display.mat_full_window, full_changed)
	_full_window_applied = int(display.mat_full_window)
	var portrait := display.main_is_portrait(count)
	_apply_layout(portrait, display.main_rotation(count))
	_apply_control_window(count)
	if DisplayServer.get_name() == "headless":
		return
	var window := get_window()
	if two_screens:
		window.mode = Window.MODE_WINDOWED
		window.current_screen = fixed.main_screen
		window.mode = Window.MODE_FULLSCREEN
		return
	var screen := DisplayServer.screen_get_usable_rect(0)
	window.mode = Window.MODE_WINDOWED
	window.unresizable = false
	if display.test_mode:
		# 왼쪽 위에 작게. 아래쪽은 시뮬레이터 창 자리로 비워 둬요.
		window.size = Vector2i(540, 960) if portrait else Vector2i(960, 540)
	else:
		# 모니터가 1개면 매트 창과 나란히 보이게 조금 작게
		window.size = Vector2i(720, 1280) if portrait else Vector2i(1280, 720)
	# 창이 화면보다 크면 화면 안에 다 들어오게 줄여요 (세로 창이 잘리지 않게)
	var max_h := screen.size.y - 80
	if window.size.y > max_h:
		window.size = Vector2i(int(window.size.x * float(max_h) / window.size.y), max_h)
	window.position = screen.position + Vector2i(10, 40)


## 2번 화면 배치: 가로(1920×1080) 또는 세로(1080×1920)
## rotation 이 0 이 아니면 세로 그림을 90° 돌려서 가로로 들어오는 화면에 꽉 채워요.
func _apply_layout(portrait: bool, rotation: int = 0) -> void:
	var screen := Vector2(1080, 1920) if portrait else Vector2(1920, 1080)
	_apply_rotation(screen, rotation)
	var stage: Rect2
	if portrait:
		# 위: 제목 → 큰 패 무대 → 안내 글씨 → 점수판 → 접속 상태 → 도움말
		stage = Rect2(40, 170, 1000, 760)
		turn_label.add_theme_font_size_override("font_size", 44)
		turn_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		reveal_spot.position = stage.get_center()
		_place(info_label, Rect2(40, 945, 1000, 140))
		_place(scoreboard, Rect2(40, 1095, 1000, 650))
		_place(tracker_label, Rect2(40, 1755, 1000, 66))
		_place(help_label, Rect2(40, 1825, 1000, 85))

	else:
		stage = Rect2(60, 160, 980, 720)
		turn_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		reveal_spot.position = Vector2(550, 520)
		_place(info_label, Rect2(60, 895, 980, 155))
		_place(scoreboard, Rect2(1100, 165, 780, 700))
		_place(tracker_label, Rect2(1100, 878, 780, 66))
		_place(help_label, Rect2(1100, 950, 780, 112))

	_screen_size = screen
	_portrait = portrait
	_layout_turn()
	_place_restart_button(celebration.visible)
	# 아래 안내 글씨(연결 상태, 키)는 F2 에서 켤 때만 보여요
	tracker_label.visible = display.show_info
	help_label.visible = display.show_info
	backdrop.set_layout(screen, stage)
	celebration.fit_screen(screen)
	settings_menu.fit_screen(screen)
	# 처음 화면(인원 고르기) 가운데로
	_center_menu(screen)
	var dim: ColorRect = start_menu.get_node("Dim")
	dim.position = Vector2.ZERO  # 화면 맨 왼쪽 위부터 덮어요
	dim.size = Vector2(1920, 1920)
	dim.color = Color(0, 0, 0, 0.88)  # 뒤 글씨가 비치지 않게 더 어둡게


## 2번 화면 그림 돌리기. 돌리면 창은 가로(1920×1080)인데 그림은 세로(1080×1920)로 그려요.
##   1: 시계 방향 (그림의 위쪽이 화면 오른쪽으로)   -1: 반대 방향 (위쪽이 왼쪽으로)
func _apply_rotation(screen: Vector2, rotation: int) -> void:
	var transform := Transform2D.IDENTITY
	if rotation == 0:
		get_window().content_scale_size = Vector2i(screen)
	else:
		get_window().content_scale_size = Vector2i(int(screen.y), int(screen.x))
		if rotation > 0:
			transform = Transform2D(PI / 2, Vector2(screen.y, 0))
		else:
			transform = Transform2D(-PI / 2, Vector2(0, screen.x))
	get_window().canvas_transform = transform
	# 따로 떠 있는 층(처음 메뉴, 설정 메뉴, 축하 화면)도 같이 돌려요
	for layer in [start_menu, settings_menu, celebration, touch_layer]:
		layer.transform = transform


## 위쪽 차례 글씨와 큰 얼굴 자리. 얼굴이 있으면 글씨를 오른쪽으로 비켜 줘요.
func _layout_turn() -> void:
	var has_face := turn_banner.visible
	if _portrait:
		turn_banner.place(Vector2(30, 12), 140)
		_place(turn_label, Rect2(190, 14, 870, 140) if has_face else Rect2(20, 14, 1040, 140))
	else:
		turn_banner.place(Vector2(60, 12), 112)
		_place(turn_label, Rect2(190, 24, 1690, 108) if has_face else Rect2(40, 24, 1840, 108))
		turn_label.add_theme_font_size_override("font_size", 58 if has_face else 66)


## 인원 고르기 화면과 캐릭터 고르기 화면을 화면 가운데에 놓아요. (둘 다 1000 × 877)
func _center_menu(screen: Vector2) -> void:
	var pos := Vector2((screen.x - 1000) / 2.0, (screen.y - 877) / 2.0)
	start_menu.get_node("Panel").position = pos
	picker.position = pos


func _place(control: Control, rect: Rect2) -> void:
	control.position = rect.position
	control.size = rect.size


## 패 자리가 바뀌면: 홀컵에 닿는 패가 있는지 확인해서 매트(빨간 동그라미)와 모니터에 알려요.
func _on_deck_layout_changed() -> void:
	var touched := deck.touched_holes()
	mat_view.touched_holes = touched
	mat_view.queue_redraw()


## 홀컵에 닿는 패가 있으면 안내 글씨를 돌려줘요. (없으면 빈 글씨)
func _hole_warning() -> String:
	var count := deck.touched_holes().size()
	if count == 0:
		return ""
	return "\n패가 홀컵 %d개에 닿아요! ( [ / ] 간격, + / - 크기 )" % count


# ---------- 터치 모니터용 화면 꾸미기 ----------

## 다시 하기 버튼 자리. big = 축하 화면 위 (가운데 아래, 더 크게)
func _place_restart_button(big: bool) -> void:
	if _control_on:
		# 터치 창: 가운데에 아주 크게
		_place(restart_button, Rect2(510, 520, 900, 300))
		restart_button.add_theme_font_size_override("font_size", 96)
	elif big:
		var w := 620.0
		_place(restart_button, Rect2((_screen_size.x - w) / 2.0, _screen_size.y * (0.8 if _portrait else 0.78), w, 150))
		restart_button.add_theme_font_size_override("font_size", 58)
	elif _portrait:
		_place(restart_button, Rect2(290, 1765, 500, 130))
		restart_button.add_theme_font_size_override("font_size", 50)
	else:
		_place(restart_button, Rect2(1290, 900, 400, 130))
		restart_button.add_theme_font_size_override("font_size", 46)


## 3번 화면(터치 메뉴)을 켜거나 꺼요. 켜면 처음 메뉴·설정 메뉴·다시 하기 버튼을 그 창으로 옮겨요.
func _apply_control_window(count: int) -> void:
	var on := display.uses_control_window(count)
	if on:
		control_window.apply_mode(display.test_mode, display.fixed_for(count).control_screen)
	else:
		control_window.visible = false
	if on != _control_on:
		for layer in [start_menu, settings_menu, touch_layer]:
			layer.reparent(control_window if on else self)
		_control_on = on
		if start_menu.visible:
			show_start_menu()  # 2번 화면 안내 글씨를 맞춰요
	if on:
		# 터치 창은 늘 가로 1920×1080, 돌리지 않아요
		var screen := Vector2(ControlWindow.DESIGN_SIZE)
		for layer in [start_menu, settings_menu, touch_layer]:
			layer.transform = Transform2D.IDENTITY
		settings_menu.fit_screen(screen)
		_center_menu(screen)
	_place_restart_button(celebration.visible)


func _restart_hint() -> String:
	if _control_on:
		return "터치 화면의 '다시 하기' 버튼을 누르면 새 판을 해요"
	return "'다시 하기' 버튼을 누르면 새 판을 해요"


func _process(_delta: float) -> void:
	# 터치 창 위쪽에 지금 차례 글씨를 같이 보여줘요
	if not _control_on:
		return
	control_window.status_label.visible = not start_menu.visible
	if control_window.status_label.text != turn_label.text:
		control_window.status_label.text = turn_label.text


## "다시 하기" 큰 버튼: 누르면 인원 고르기 화면으로 가요. (새로 섞어요)
func _build_touch_layer() -> void:
	touch_layer.layer = 9
	add_child(touch_layer)
	restart_button.text = "↻  다시 하기"
	restart_button.add_theme_font_size_override("font_size", 46)
	restart_button.focus_mode = Control.FOCUS_NONE
	_style_button(restart_button, Color(0.75, 0.2, 0.15), Color(1, 0.8, 0.4))
	restart_button.pressed.connect(func():
		sounds.play("turn")
		show_start_menu())
	restart_button.visible = false
	touch_layer.add_child(restart_button)


## 버튼 모양: 둥근 모서리, 금색 테두리, 누르면 조금 밝게
func _style_button(button: Button, bg: Color, border: Color) -> void:
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = bg.lightened(0.15) if state == "hover" else (bg.lightened(0.3) if state == "pressed" else bg)
		style.border_color = border
		style.set_border_width_all(4)
		style.set_corner_radius_all(28)
		style.shadow_color = Color(0, 0, 0, 0.5)
		style.shadow_size = 10
		style.content_margin_top = 8
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", Color(1, 0.97, 0.88))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_constant_override("outline_size", 6)
	button.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))


## 난이도 버튼 3개: 아마 / 프로 / 투어프로. 그림 속 패 크기가 난이도를 보여줘요.
func _build_level_buttons() -> void:
	var caption := Label.new()
	# "몇 명이 할까요?" 와 같은 모양의 큰 제목
	caption.text = "난이도를 고르세요"
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", 72)
	caption.add_theme_color_override("font_color", Color(1, 0.85, 0.4))
	caption.add_theme_constant_override("outline_size", 10)
	caption.add_theme_color_override("font_outline_color", Color(0.2, 0.1, 0))
	_place(caption, Rect2(0, 400, 1000, 110))
	start_menu.get_node("Panel").add_child(caption)
	level_buttons = HBoxContainer.new()
	level_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	level_buttons.add_theme_constant_override("separation", 28)
	_place(level_buttons, Rect2(0, 525, 1000, 200))
	start_menu.get_node("Panel").add_child(level_buttons)
	var notes := ["처음 치는 분", "잘 치는 분", "아주 어려워요"]
	var scales := [1.0, 0.55, 0.33]
	for i in range(3):
		var button := Button.new()
		button.custom_minimum_size = Vector2(300, 200)
		button.focus_mode = Control.FOCUS_NONE
		var icon := LevelIcon.new()
		icon.card_scale = scales[i]
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon.offset_left = 20
		icon.offset_right = -20
		icon.offset_top = 12
		icon.offset_bottom = -92
		button.add_child(icon)
		# 자식 1 = 이름(고르면 ✔ 표시), 자식 2 = 설명
		for line in [[Deck.LEVEL_NAMES[i], 42, -94, -42], [notes[i], 24, -44, -8]]:
			var label := Label.new()
			label.text = line[0]
			label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.add_theme_font_size_override("font_size", line[1])
			label.add_theme_color_override("font_color", Color.WHITE)
			label.add_theme_constant_override("outline_size", 8)
			label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
			label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
			label.offset_top = line[2]
			label.offset_bottom = line[3]
			button.add_child(label)
		button.pressed.connect(_choose_level.bind(i))
		level_buttons.add_child(button)


## 인원 고르기 화면을 예쁘게: 사람 아이콘이 들어간 큰 카드 버튼
func _style_start_menu() -> void:
	var title: Label = start_menu.get_node("Panel/Title")
	title.add_theme_color_override("font_color", Color(1, 0.85, 0.4))
	title.add_theme_constant_override("outline_size", 10)
	title.add_theme_color_override("font_outline_color", Color(0.2, 0.1, 0))
	title.add_theme_font_size_override("font_size", 72)
	var hint: Label = start_menu.get_node("Panel/Hint")
	hint.add_theme_font_size_override("font_size", 32)
	player_buttons.offset_top = 140
	player_buttons.offset_bottom = 380
	player_buttons.add_theme_constant_override("separation", 22)
	hint.offset_top = 737
	hint.offset_bottom = 787
	var colors := [Color(0.1, 0.45, 0.3), Color(0.1, 0.4, 0.5), Color(0.35, 0.25, 0.55),
		Color(0.55, 0.3, 0.15), Color(0.6, 0.15, 0.2)]
	for i in range(player_buttons.get_child_count()):
		var button: Button = player_buttons.get_child(i)
		button.text = ""
		button.custom_minimum_size = Vector2(210, 240)
		button.visible = i < GameManager.MAX_PLAYERS  # 인원은 4명까지
		button.focus_mode = Control.FOCUS_NONE
		_style_button(button, colors[i], Color(1, 0.85, 0.4))
		var icon := PeopleIcon.new()
		icon.count = i + 1
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon.offset_left = 14
		icon.offset_right = -14
		icon.offset_top = 18
		icon.offset_bottom = -78
		button.add_child(icon)
		var label := Label.new()
		label.text = "%d명" % (i + 1)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 50)
		label.add_theme_color_override("font_color", Color.WHITE)
		label.add_theme_constant_override("outline_size", 8)
		label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
		label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		label.offset_top = -80
		label.offset_bottom = -10
		button.add_child(label)
	_build_level_buttons()
	# 설정 버튼은 작게, 아래에 (터치로 열 수 있어요)
	settings_button.text = "⚙  설정"
	settings_button.focus_mode = Control.FOCUS_NONE
	settings_button.add_theme_font_size_override("font_size", 30)
	_style_button(settings_button, Color(0.15, 0.2, 0.17), Color(0.6, 0.7, 0.6))
	settings_button.offset_left = 400
	settings_button.offset_right = 600
	settings_button.offset_top = 807
	settings_button.offset_bottom = 877
