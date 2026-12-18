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
## 홀 수(9 / 18) 고르기 화면 (캐릭터를 다 고른 다음에 나와요)
var hole_picker := HolePicker.new()
## 라운드 게임: 점수 장부, 위쪽 스코어카드, 홀이 끝났을 때 크게 보여 주는 화면
var tournament := Tournament.new()
var scorecard := ScoreCard.new()
var hole_overlay := HoleOverlay.new()
## 그만두기 버튼과 "정말 그만둘까요?" 확인 창 (터치 층에 있어요)
var quit_button := Button.new()
## 족보 보기: 모니터 화면용 / 터치 창용 (터치 창은 있을 때만 써요) + 누르는 버튼
var guide := HandGuide.new()
var guide_touch := HandGuide.new()
var guide_button := Button.new()
## 시작 화면(인원 고르기)에 있는 "족보 보기" 버튼
var guide_menu_button := Button.new()
## 설정 저장소 안내 글씨 (시작 화면 아래, 노란 글씨)
var notice_label := Label.new()
var quit_dialog := Control.new()
var _quit_dim := ColorRect.new()
var _quit_panel := Control.new()
## 지금 라운드 게임 중인지 / 라운드가 다 끝났는지 (우승 화면)
var _match_active := false
var _match_over := false
## 홀이 끝난 뒤 흐름을 끊어야 할 때(R, 그만두기, 처음으로) 올려서 기다리던 일을 그만두게 해요
var _flow_id := 0
var _hole_ending := false
## 홀 시작 때 "3홀" 하고 말해 줄지
var _hole_speech := false
## 홀 결과 설명 (스코어카드 화면 부제) / 스코어카드 화면이 끝나면 할 일: "hole" = 다음 홀, "final" = 우승 발표
var _hole_summary := ""
## 홀 결과에 보여 줄 "왜 이겼나" 한 줄 (예: "곰돌이 삼땡 > 호순이 알리 (땡이 알리보다 세요)")
var _hole_reason := ""
var _overlay_mode := "hole"
var _overlay_quit := false
## 캐릭터는 골랐고 홀 수를 아직 안 골랐을 때 기억해 두는 캐릭터 목록
var _pending_ids: Array = []
## 음성 안내 (V 키로 켜고 끄기)
var announcer := Announcer.new()
## 터치 모니터용 큰 버튼 층 (다시 하기). 축하 화면보다 위에 있어요.
var touch_layer := CanvasLayer.new()
var restart_button := Button.new()
## 런처에서 켜졌을 때만 생기는 버튼들 (쪽지가 없으면 null). 시작 메뉴용 / 축하 화면용
var home_menu_button: Button
var home_end_button: Button
var launcher_idle: LauncherIdle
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

## AI 음성 멘트 (tools/make_voices.py 로 미리 만든 mp3). 없으면 예전 Windows 음성 안내를 써요.
var voice_bank := VoiceBank.new()
## 다음 차례 멘트를 좌악~ / 패 돌리기가 끝난 뒤로 미뤄 둔 상태인지 (효과음, 연출과 겹치지 않게)
var _turn_voice_deferred := false
## 첫 홀을 시작하는 중인지 ("게임시작" 멘트를 한 번만 하려고)
var _announce_start := false
## 홀이 끝난 뒤 들려줄 멘트 {"when":, "char":}
var _ending_voice := {}
## 족보 연출을 기다리는 사람의 족보 이름
var _fx_hand_name := ""
## F 키 미리 보기 중인지 (진짜 연출과 구분해요)
var _previewing := false
var _preview_char := ""
var _preview_name := ""
var _preview_prev_accepting := false

## 족보 공개 연출 (패 2장을 다 가져간 사람이 있으면 좌악~ 다음에 보여 줘요)
var hand_fx := HandFx.new()
## 연출을 기다리는 사람의 족보와 카드 (비어 있으면 연출 없음)
var _fx_hand := {}
var _fx_cards: Array = []
var _fx_who := {}
## F 키로 미리 볼 등급 (눌릴 때마다 다음 등급)
var _preview_tier := 0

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
	scorecard.visible = false
	add_child(scorecard)
	add_child(hole_overlay)
	hole_overlay.finished.connect(_on_hole_overlay_finished)
	add_child(voice_bank)
	add_child(hand_fx)
	hand_fx.sounds = sounds
	hand_fx.shake_target = self
	hand_fx.finished.connect(_on_hand_fx_finished)
	add_child(guide)
	guide.close_pressed.connect(_close_guide)
	control_window.visible = false
	add_child(control_window)
	control_window.add_child(guide_touch)
	guide_touch.fit_screen(Vector2(ControlWindow.DESIGN_SIZE))
	guide_touch.close_pressed.connect(_close_guide)
	control_window.window_input.connect(_on_mat_window_input)  # 터치 창에서 누른 키도 받아요
	_build_touch_layer()
	_style_start_menu()
	# 창 모드: 저장해 둔 모드(시험 / 실전)로 창을 놓아요. F11 로 바꿔요.
	display.load_saved()
	_apply_window_mode.call_deferred()  # 창이 다 만들어진 다음에 옮겨요
	settings_menu.setup(display)
	settings_menu.deck = deck  # F2 에서 난이도별 패 크기 배율
	settings_menu.voice_bank = voice_bank  # F2 에서 AI 음성 켜고 끄기
	settings_menu.applied.connect(_on_display_settings_applied)
	settings_menu.calibrate_requested.connect(_toggle_calibration)
	settings_menu.corner_marks_requested.connect(_toggle_corner_marks)
	settings_menu.reset_requested.connect(_reset_display_settings)
	settings_menu.settings_restored.connect(_on_settings_restored)
	settings_button.pressed.connect(settings_menu.open)
	# 매트 mm → 매트 화면 픽셀 번역기. 저장해 둔 모서리가 있으면 불러와요.
	var mapping := MatMapping.new(Vector2(mat_window.mat_size))
	mapping.load_saved()
	tracker_client.mapping = mapping
	_sync_shared_mat()
	deck.mapping = mapping
	mapping.changed.connect(deck.relayout)
	deck.layout_changed.connect(_on_deck_layout_changed)
	mat_view.set_mapping(mapping)
	tracker_client.connection_changed.connect(_on_tracker_connection_changed)
	calibration.finished.connect(_on_calibration_finished)
	calibration.mode_changed.connect(_show_calibration_help)
	calibration.align_pressed.connect(_toggle_align)
	input_source.ball_stopped.connect(_on_ball_stopped)
	input_source.ball_lost.connect(_on_ball_lost)
	input_source.notice.connect(_on_notice)
	# 공 궤적 그리기 (golf_traker 가 보내는 실시간 좌표)
	input_source.ball_track_started.connect(func(_s): ball_trail.start(); mat_view.clear_stop())
	input_source.stop_seen.connect(_on_stop_seen)
	input_source.ball_moved.connect(func(point, _s): ball_trail.add_point(point))
	input_source.ball_path.connect(func(path, _s): ball_trail.finish(path))
	input_source.ball_track_cancelled.connect(func(_s): ball_trail.clear())
	_setup_log_warning.call_deferred()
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
	# 홀 수 고르기 화면: 9홀 / 18홀을 누르면 시작해요.
	hole_picker.sounds = sounds
	hole_picker.visible = false
	start_menu.add_child(hole_picker)
	hole_picker.chosen.connect(_on_holes_chosen)
	hole_picker.back.connect(_on_holes_back)
	hole_picker.cancelled.connect(_show_count_panel)
	# 1명 ~ 4명 버튼을 (5명 버튼은 숨겨요) 누르면 캐릭터 고르기로 넘어가요.
	for i in range(player_buttons.get_child_count()):
		var button: Button = player_buttons.get_child(i)
		button.pressed.connect(_pick_characters.bind(i + 1))
	# 설정 저장소 안내 글씨 (시작 화면 아래)
	notice_label.add_theme_font_size_override("font_size", 26)
	notice_label.add_theme_color_override("font_color", Color(1, 0.88, 0.45))
	notice_label.add_theme_constant_override("outline_size", 6)
	notice_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice_label.visible = false
	start_menu.add_child(notice_label)
	_setup_launcher()
	show_start_menu()
	_show_settings_notices()


## 런처에서 켜졌을 때(--from-launcher)만 🏠 버튼과 3분 자동 종료가 생겨요. 쪽지가 없으면 아무것도 안 해요.
## 끄는 순서: ① 설정 저장 → ② 볼트래커 끊기 → ③ 끄기 (LauncherLink.quit_to_launcher 가 이 순서대로 해요)
## (공 기록 파일은 한 줄 쓸 때마다 바로 저장해서 따로 닫을 일이 없어요)
func _setup_launcher() -> void:
	LauncherLink.clear_before_quit()  # 장면을 다시 불러와도 예전 등록이 남지 않게
	LauncherLink.on_before_quit(display.save)
	LauncherLink.on_before_quit(tracker_client.close)
	LauncherLink.press_sound = func(): sounds.play("select")
	# 처음 메뉴 왼쪽 위 (설정 버튼·가운데 패널과 안 겹치게 구석에)
	home_menu_button = _add_home_button(start_menu, Rect2(30, 30, 420, 110))
	if home_menu_button != null:
		home_menu_button.add_theme_font_size_override("font_size", 32)
		_style_button(home_menu_button, Color(0.25, 0.28, 0.32), Color(0.75, 0.8, 0.85))
	# 축하 화면용 (터치 층 = 축하 화면보다 위). 축하 화면일 때만 보여요
	home_end_button = _add_home_button(touch_layer, Rect2(0, 0, 400, 130))
	if home_end_button != null:
		home_end_button.visible = false
		_style_button(home_end_button, Color(0.25, 0.28, 0.32), Color(0.75, 0.8, 0.85))
	# 처음 메뉴(캐릭터·홀 고르기 포함)가 보이는 동안만 3분 세요
	launcher_idle = LauncherLink.watch_idle(self, func() -> bool: return start_menu.visible)


## 🏠 버튼은 Control 에만 붙일 수 있어서, 임시 상자에 만든 뒤 CanvasLayer 로 옮겨 붙여요. (쪽지 없으면 null)
func _add_home_button(layer: CanvasLayer, rect: Rect2) -> Button:
	var holder := Control.new()
	var button := LauncherLink.add_home_button(holder, rect)
	if button != null:
		button.reparent(layer, false)
	holder.free()
	return button


## 처음 화면을 보여줘요. 인원 버튼 아래에 난이도 버튼이 있어요. 이때는 공 신호를 받지 않아요.
func show_start_menu() -> void:
	_flow_id += 1  # 기다리던 홀 끝 흐름은 모두 그만둬요
	_close_guide(false)
	hand_fx.cancel()
	_fx_hand = {}
	_previewing = false
	_turn_voice_deferred = false
	_ending_voice = {}
	voice_bank.stop()
	_match_active = false
	_match_over = false
	hole_overlay.dismiss()
	quit_dialog.visible = false
	scorecard.visible = false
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
	var note := deck.boost_note()
	start_menu.get_node("Panel/Hint").text = "난이도 %s · 인원을 누르면 캐릭터를 골라요" % deck.level_name() \
		+ ("" if note == "" else "\n" + note)


## 인원 고르기 화면(Panel)을 보여 주고 캐릭터 고르기 화면은 숨겨요.
func _show_count_panel() -> void:
	picker.visible = false
	hole_picker.visible = false
	start_menu.get_node("Panel").visible = true


## 백업을 불러왔어요: 게임을 처음부터 다시 시작해서 되돌린 설정을 모두 새로 읽어요.
func _on_settings_restored() -> void:
	get_tree().reload_current_scene.call_deferred()


## 설정 저장소가 알려 주는 안내(예: "설정 파일이 깨져서 기본값으로 시작해요")를 시작 화면 아래에 보여 줘요.
func _show_settings_notices() -> void:
	var notices := SettingsStore.take_notices()
	notice_label.text = "\n".join(notices)
	notice_label.visible = not notices.is_empty()


## 인원을 골랐어요 → 캐릭터 고르기 화면으로. 지난번과 인원이 같으면 "지난번 그대로" 버튼이 나와요.
func _pick_characters(count: int) -> void:
	sounds.play("flip")
	start_menu.get_node("Panel").visible = false
	picker.open(count, SettingsStore.get_value(CHARACTER_SECTION, "last", []),
		int(SettingsStore.get_value(CHARACTER_SECTION, "holes", 0)))


## 캐릭터를 다 골랐어요. "지난번 그대로" 로 골랐으면 홀 수도 지난번대로 바로 시작하고,
## 아니면 9홀 / 18홀 고르기 화면으로 가요.
func _on_characters_chosen(ids: Array, used_last: bool) -> void:
	_pending_ids = ids
	var last_holes := int(SettingsStore.get_value(CHARACTER_SECTION, "holes", 0))
	if used_last and last_holes in Tournament.OPTIONS:
		_start_match(ids, last_holes)
		return
	picker.visible = false
	hole_picker.open(ids, last_holes)


func _on_holes_chosen(holes: int) -> void:
	_start_match(_pending_ids, holes)


## 홀 수 고르기에서 "뒤로": 캐릭터 확인 화면으로 돌아가요.
func _on_holes_back() -> void:
	hole_picker.visible = false
	picker.visible = true


## 캐릭터와 홀 수가 정해졌어요. 지난 선택으로 저장해 두고 라운드 게임을 시작해요.
func _start_match(ids: Array, holes: int) -> void:
	notice_label.visible = false
	SettingsStore.set_values(CHARACTER_SECTION, {"last": ids, "holes": holes})
	game.character_ids.clear()
	for id in ids:
		game.character_ids.append(str(id))
	tournament.setup(ids.size(), holes)
	start_game(ids.size())


## 고른 인원으로 게임을 시작해요. (1홀부터)
func start_game(count: int) -> void:
	game.player_count = count
	picker.visible = false
	hole_picker.visible = false
	start_menu.visible = false
	restart_button.visible = true
	_match_active = true
	_match_over = false
	scorecard.visible = true
	_announce_start = true
	new_round(0)


## 새로 섞어서 깔고, 새 홀(섯다 한 판)을 시작해요. first = 먼저 치는 사람 번호
func new_round(first := 0) -> void:
	_flow_id += 1
	hand_fx.cancel()
	_fx_hand = {}
	_hole_ending = false
	_hole_speech = true
	_previewing = false
	_ending_voice = {}
	_turn_voice_deferred = true  # 첫 차례 멘트는 패 돌리기가 끝난 뒤에 (_on_deal_finished)
	voice_bank.stop()
	hole_overlay.dismiss()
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
	info_label.text = "%d홀 · 패를 돌리고 있어요..." % tournament.hole
	game.start_round(first)
	_refresh_scorecard()
	_update_players_label()
	_place_restart_button(false)
	_voice_round_start(first)


## 패 돌리기 연출이 끝났어요 → 이제 공을 받아요.
func _on_deal_finished() -> void:
	if start_menu.visible or game.is_finished:
		return
	input_source.accepting = true
	info_label.text = "%d홀 · 공을 쳐 주세요" % tournament.hole
	sounds.play("turn")
	_speak_deferred_turn()


func _unhandled_input(event: InputEvent) -> void:
	_handle_key(event)


func _on_mat_window_input(event: InputEvent) -> void:
	# 터치·매트 창에서 누른 것도 "만졌다" 로 알려요 (처음 메뉴 3분 세기를 0 부터 다시)
	if launcher_idle != null and LauncherIdle.is_touch_event(event):
		launcher_idle.touch()
	if event is InputEventKey:
		_handle_key(event)


func _handle_key(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if _guide_open():
		# 족보 보기가 열려 있는 동안은 J / Esc 로 닫는 것만 해요 (게임은 그대로 멈춰 있어요)
		if event.keycode in [KEY_J, KEY_ESCAPE]:
			_close_guide()
		return
	if event.keycode == KEY_F2 or (settings_menu.visible and event.keycode == KEY_ESCAPE):
		settings_menu.toggle()
		return
	if settings_menu.visible:
		return  # 설정 메뉴가 열려 있을 때는 다른 키를 무시해요
	if quit_dialog.visible:
		# 그만둘까요? 창: Esc = 계속하기, Enter = 그만두기
		if event.keycode == KEY_ESCAPE:
			quit_dialog.visible = false
		elif event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
			_quit_match()
		return
	if event.keycode == KEY_J:
		_open_guide()
		return
	if event.keycode == KEY_F11:
		_toggle_test_mode()
		return
	if event.keycode == KEY_C:
		_toggle_calibration()
		return
	if event.keycode in [KEY_EQUAL, KEY_PLUS, KEY_KP_ADD, KEY_MINUS, KEY_KP_SUBTRACT]:
		var step := -0.05 if event.keycode in [KEY_MINUS, KEY_KP_SUBTRACT] else 0.05
		var factor := deck.change_size(step)
		var note := deck.boost_note()
		info_label.text = "%s 패 크기 %d%% (+ / - 키)" % [deck.level_name(), roundi(factor * 100)] \
			+ ("" if note == "" else "\n" + note) + _hole_warning()
		return
	if event.keycode in [KEY_BRACKETLEFT, KEY_BRACKETRIGHT]:
		var spread := deck.change_spread(-0.05 if event.keycode == KEY_BRACKETLEFT else 0.05)
		info_label.text = "패 간격 %d%% ([ / ] 키)" % roundi(spread * 100) + _hole_warning()
		return
	if event.keycode == KEY_K:
		_toggle_corner_marks()
		return
	if event.keycode == KEY_V:
		var voice_on := announcer.toggle()
		voice_bank.set_enabled(voice_on)  # AI 음성 멘트도 같이 켜고 꺼요
		info_label.text = "음성 안내를 켰어요" if voice_on else "음성 안내를 껐어요"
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
		elif event.keycode == KEY_A:
			_toggle_align()
		elif event.keycode == KEY_Z:
			calibration.undo_align()
		return
	if start_menu.visible:
		# 홀 수 고르는 중: 백스페이스 = 뒤로
		if hole_picker.visible:
			if event.keycode == KEY_BACKSPACE:
				_on_holes_back()
			return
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
			if not _match_over:
				new_round(tournament.first_player())  # 지금 홀을 다시 섞어서
		KEY_M:
			show_start_menu()
		KEY_X:
			_ask_quit()
		KEY_F:
			_preview_hand_fx()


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
		_show_miss_info(point, source)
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
	_show_lost_info()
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
	var who_char: String = game.current_player().get("character", "")
	var count := int(game.current_player()["misses"]) + 1  # 이 사람의 몇 번째 낙장인지
	var result := game.on_miss()
	if game.is_finished:
		# 마지막 사람이 기회를 다 써서 홀이 끝났어요 (결과 글자가 나와요)
		_remove_taken_cards()
		info_label.text = "낙장 %d번째! %s" % [count, info_label.text]
		var flow := _flow_id
		if _say_ai("miss_%d" % count, who_char, "", 0.6):
			await voice_bank.line_finished  # 낙장 멘트를 다 듣고 홀 결과로 넘어가요
			if flow != _flow_id:
				return
		_hole_over()
		return
	var after := ""  # 낙장 다음에 덧붙이는 말
	if result["forfeit"]:
		after = "%s 차례는 기회 %d번을 다 써서 끝났어요" % [who, GameManager.MAX_TRIES]
	elif result["left"] > 0:
		after = "기회는 %d회 남았습니다" % result["left"]
	info_label.text = "낙장 %d번째! %s" % [count, what] + ("" if after == "" else "\n" + after)
	announcer.stop()
	if _say_ai("miss_%d" % count, who_char, "", 0.6):
		if result["forfeit"]:
			_speak_turn_after_voice()  # 놓침 멘트가 끝나면 다음 사람 차례 멘트
	else:
		announcer.say("낙장 %s예요! %s" % [Korean.nth(count), after])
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
	# 아래 글씨를 숨겨도 설정 메뉴에서 볼 수 있어요 (궤적 기록 상태와 파일 경로도)
	settings_menu.set_status("%s\n%s\n게임 버전 %s" % [tracker_label.text, tracker_client.shot_log.status_text(), GameVersion.text()])


## 궤적 기록을 못 하면 모니터 맨 위에 작게 알려요
var _log_warning := Label.new()


func _setup_log_warning() -> void:
	_log_warning.add_theme_font_size_override("font_size", 20)
	_log_warning.add_theme_color_override("font_color", Color(1, 0.75, 0.3))
	_log_warning.add_theme_constant_override("outline_size", 6)
	_log_warning.add_theme_color_override("font_outline_color", Color.BLACK)
	_log_warning.position = Vector2(12, 4)
	var layer := CanvasLayer.new()  # 시작 화면의 어두운 막보다 위에
	layer.layer = 100
	layer.follow_viewport_enabled = true  # 세로 모니터용 90° 돌리기를 같이 따라가요
	add_child(layer)
	layer.add_child(_log_warning)
	_miss_info.add_theme_font_size_override("font_size", 20)
	_miss_info.add_theme_color_override("font_color", Color(0.8, 0.9, 1.0))
	_miss_info.add_theme_constant_override("outline_size", 6)
	_miss_info.add_theme_color_override("font_outline_color", Color.BLACK)
	_miss_info.visible = false
	layer.add_child(_miss_info)
	tracker_client.shot_log.status_changed.connect(_show_log_status)
	_show_log_status()


func _show_log_status() -> void:
	_log_warning.visible = not tracker_client.shot_log.ok
	_log_warning.text = "⚠ 궤적 기록 실패 (F2 에서 파일 경로를 확인해 주세요)"
	_update_tracker_label()


## 낙장 확인용 안내 (F2 에서 끄고 켜요). 로그에는 항상 남겨요.
var _miss_info := Label.new()
var _miss_tween: Tween
const MISS_INFO_SECONDS := 6.0


func _show_miss_info(point: Vector2, source: String) -> void:
	var near := deck.nearest_info(point)
	if near.is_empty():
		return
	var mm := tracker_client.mapping.pixel_to_mm(point)
	var text := "낙장 확인 · 멈춘 자리 (%.0f, %.0f)mm\n%s" % [mm.x, mm.y, _near_text(near)]
	var raw := tracker_client.last_engine_stop
	if source != "마우스" and raw.x >= 0 and raw.distance_to(mm) > 1.0:
		text += "\n볼트래커가 보낸 자리 (%.0f, %.0f) 를 게임이 고쳤어요" % [raw.x, raw.y]
	_put_miss_info(text, near)


func _show_lost_info() -> void:
	var text := "낙장 확인 · 볼트래커가 '매트 밖(LOST)' 이라고 했어요"
	var mm := tracker_client.last_seen_mm
	var near := {}
	if mm.x >= 0:
		near = deck.nearest_info(tracker_client.mapping.mm_to_pixel(mm))
		text += "\n마지막으로 본 자리 (%.0f, %.0f)mm\n%s" % [mm.x, mm.y, _near_text(near)]
	_put_miss_info(text, near)


func _near_text(near: Dictionary) -> String:
	return "가장 가까운 패: %d줄 %d칸 (%s) · 거리 %.0fmm" % [near["row"], near["column"], near["state"], near["distance_mm"]]


func _put_miss_info(text: String, near: Dictionary) -> void:
	var line := text.replace("\n", " · ")
	if not near.is_empty():
		var area: Rect2 = near["area"]
		line += " · 패 영역 x %.0f~%.0f, y %.0f~%.0f" % [area.position.x, area.end.x, area.position.y, area.end.y]
	tracker_client.note(line)
	if not bool(SettingsStore.get_value("tracker", "miss_info", true)):
		return
	_miss_info.text = text
	_miss_info.visible = true
	if _miss_tween:
		_miss_tween.kill()
	_miss_tween = create_tween()
	_miss_tween.tween_interval(MISS_INFO_SECONDS)
	_miss_tween.tween_callback(_miss_info.hide)


## C 키: 매트 좌표 맞추기를 켜고 끄기
func _toggle_calibration() -> void:
	if calibration.active:
		calibration.end()
		return
	calibration.begin(tracker_client.mapping)
	mouse_simulator.enabled = false
	input_source.accepting = false
	_show_calibration_help()


## A 키 / "자동 정렬" 버튼: 빨간 점을 반듯하게 (F2 에서 고른 직사각형 / 사다리꼴 허용)
func _toggle_align() -> void:
	if not calibration.can_align():
		info_label.text = "자동 정렬은 빨간 점이 있을 때 해요 (Tab 으로 바꿔 주세요)"
		return
	calibration.toggle_align(display.align_trapezoid)


func _show_calibration_help() -> void:
	match calibration.mode:
		MatCalibration.Mode.BALL:
			info_label.text = "매트 맞추기: 빨간 점을 모서리에 맞추고 C 저장\n%s · 공 맞추기 %d번" \
				% [_align_help(), calibration.ball_count()]
		MatCalibration.Mode.HOLES:
			info_label.text = "홀컵 맞추기\n파란 동그라미를 진짜 홀컵 위로 끌어요 · C 저장 · Tab 바꾸기"
		_:
			info_label.text = "모서리 맞추기 · C 저장 · Tab 바꾸기\n" + _align_help()


func _align_help() -> String:
	return "정렬했어요 (Z: 되돌리기)" if calibration.can_undo_align() else "A: 자동 정렬"


## 홀컵 맞추기를 못 쓰는 까닭
func _holes_missing_text() -> String:
	var map := tracker_client.mapping
	if not tracker_client.is_connected_to_tracker():
		return "(볼트래커와 연결이 안 돼서 홀컵 맞추기는 못 써요)"
	if map.holes_total == 0:
		return "(볼트래커가 홀컵 자리를 보내지 않아서 홀컵 맞추기는 못 써요)"
	return "(볼트래커에 홀컵 %d개가 있지만 자리가 아직 안 정해져서 홀컵 맞추기는 못 써요)" % map.holes_total


## 공용 매트 파일에서 값을 읽어 왔으면, "180° 돌림" 과 "그림 전체" 도 그 값에 맞춰요. (모서리와 짝이라서요)
## 이 게임 settings 에도 똑같이 저장해 둬요.
func _sync_shared_mat() -> void:
	var mapping := tracker_client.mapping
	if mapping.shared_applied:
		display.mat_rotate_180 = mapping.rotate_180
		display.mat_full_window = mapping.full_window
		display.save()
	else:
		mapping.rotate_180 = display.mat_rotate_180


func _on_calibration_finished() -> void:
	mouse_simulator.enabled = true
	input_source.accepting = not (game.is_finished or start_menu.visible)
	info_label.text = "매트 좌표를 저장했어요" + _hole_warning()
	if tracker_client.mapping.shared_saved:
		mat_view.show_notice("모든 게임에 같이 저장했어요")
		info_label.text = "매트 좌표를 모든 게임에 같이 저장했어요" + _hole_warning()


## 1번 매트에서 카드가 다 뒤집히면 → 2번 모니터에서 좌악~
func _on_card_flipped(card: Card) -> void:
	var player := game.current_player()
	# 매트(프로젝터)에는 글자를 넣지 않아요. 누구 패인지는 2번 모니터에서 얼굴과 이름으로 보여요.
	_clear_ball_marks()  # 패를 가져갔으니 공 궤적을 지워서 매트를 깔끔하게
	var first_card: bool = int(player["slots"]) == 0
	info_label.text = "%s %s 가져갔어요!" % [Korean.i_ga(player["name"]), Korean.eul_reul(card.card_name)]
	if not _say_ai("pick", player.get("character", ""), "", 0.5):  # 좌악~ 소리가 끝난 뒤에
		announcer.say_now("%s, %s!" % [player["name"], card.card_name])
	if first_card:
		info_label.text += "\n한 장 더 쳐 주세요!"
	reveal_spot.reveal(card, player["name"], player.get("character", ""))
	sounds.play("slide")
	_turn_voice_deferred = true  # 다음 차례 멘트는 좌악~ 과 연출이 끝난 뒤에
	game.give_card(card)  # 여기서 다음 사람 차례로 넘어가요
	var taker_index := game.players.find(player)
	if taker_index >= 0 and player["cards"].size() >= GameManager.CARDS_PER_PLAYER:
		_fx_hand = game.hand_of(taker_index)
		_fx_cards = player["cards"].duplicate()
		_fx_who = player
		_fx_hand_name = str(_fx_hand.get("name", ""))
	_update_players_label()


## 가져간 패는 매트에서 사라지게 해요. (그 자리에 공이 멈추면 "빈 곳")
func _remove_taken_cards() -> void:
	for player in game.players:
		for card in player["cards"]:
			card.remove_from_mat()
	_done_waiting.clear()


func _on_reveal_finished() -> void:
	# "이 패 가져갈게요" 멘트가 아직 나오는 중이면 끝날 때까지 기다려요 (연출 소리와 겹치지 않게)
	if voice_bank.is_busy():
		var flow := _flow_id
		await voice_bank.line_finished
		if flow != _flow_id:
			return
	# 패 2장을 다 가져간 사람이 있으면 족보 공개 연출을 먼저 보여 줘요 (그동안 공을 받지 않아요)
	if not _fx_hand.is_empty():
		var hand := _fx_hand
		_fx_hand = {}
		_previewing = false
		var tier := HandEvaluator.tier_of(hand)
		if tier >= HandEvaluator.Tier.GOOD:
			for card in _fx_cards:
				card.glow()  # 매트(프로젝터)에는 패 반짝임만
		input_source.accepting = false
		var cards := []
		for card in _fx_cards:
			cards.append({"image": card.image_path, "name": card.card_name})
		hand_fx.play(tier, hand["name"], cards, _fx_who.get("name", ""), _fx_who.get("character", ""))
		return
	_after_reveal()


func _on_hand_fx_finished() -> void:
	if _previewing:
		# F 키 미리 보기였어요: 게임 흐름은 건드리지 않고, 족보 멘트만 들려줘요
		_previewing = false
		input_source.accepting = _preview_prev_accepting
		_say_ai("jokbo", _preview_char, _preview_name, 0.15)
		return
	# 연출이 끝나면 족보 멘트를 하고, 멘트가 끝난 다음에 다음 순서로 가요
	var flow := _flow_id
	if _say_ai("jokbo", _fx_who.get("character", ""), _fx_hand_name, 0.15):
		await voice_bank.line_finished
		if flow != _flow_id:
			return
	_after_reveal()


func _after_reveal() -> void:
	_remove_taken_cards()
	if not game.is_finished:
		input_source.accepting = true
		sounds.play("turn")  # 좌악~ 이 끝나면 다음 차례 "띵"
		_speak_deferred_turn()
		return
	_turn_voice_deferred = false
	_hole_over()


## 한 홀(섯다 한 판)이 끝난 뒤의 흐름이에요:
##   결과 잠깐 보기 → 스코어카드 크게 5초 → 자동으로 다음 홀 (마지막 홀이면 우승 발표)
##   비겨서 "다시 해요" 가 나오면 점수 없이 같은 홀을 다시 해요.
func _hole_over() -> void:
	if _hole_ending:
		return
	_hole_ending = true
	var flow := _flow_id
	await get_tree().create_timer(0.6).timeout
	if flow != _flow_id or not game.is_finished:
		return  # 그 사이에 R, M, 그만두기를 눌렀어요
	if _ending_sound != "":
		sounds.play(_ending_sound)  # 승리 팡파레!
		_ending_sound = ""
	if not _ending_voice.is_empty():
		_say_ai(_ending_voice["when"], _ending_voice["char"], "", 0.9)  # 팡파레가 끝난 뒤에
		_ending_voice = {}
	if game.last_result.get("redeal", false):
		await get_tree().create_timer(2.5).timeout
		if flow == _flow_id:
			new_round(tournament.first_player())  # 같은 홀을 다시
		return
	await get_tree().create_timer(2.4).timeout  # 이긴 줄을 잠깐 보여 줘요
	if flow != _flow_id:
		return
	_overlay_quit = false
	if tournament.is_last_hole():
		_overlay_mode = "final"
		hole_overlay.show_result("최종 결과", _hole_summary, tournament, game.players, 5.0, "우승 발표까지", false, _hole_reason)
	else:
		_overlay_mode = "hole"
		hole_overlay.show_result("%d홀 결과" % tournament.hole, _hole_summary, tournament, game.players, 5.0, "다음 홀까지", true, _hole_reason)


## 스코어카드 화면이 끝났어요 → 다음 홀 / 우승 발표
func _on_hole_overlay_finished() -> void:
	if _overlay_mode == "final":
		_celebrate_final()
	elif tournament.advance():
		new_round(tournament.first_player())  # 지난 홀 1등부터 (아너)


## 라운드 최종 우승 축하
func _celebrate_final() -> void:
	var winners := tournament.final_winners()
	var ids: Array = []
	var names: Array[String] = []
	for i in winners:
		ids.append(game.players[i].get("character", ""))
		names.append(game.players[i]["name"])
	var best: int = tournament.totals().max() if not winners.is_empty() else 0
	var sub := "합계 %d점" % best
	if _overlay_quit:
		sub = "%d홀까지 · 합계 %d점" % [tournament.played_holes(), best]
	var title := "최종 우승자를 축하합니다!" if names.size() == 1 else "공동 우승을 축하합니다!"
	var big := "%s 우승!" % names[0] if names.size() == 1 else "공동 우승!"
	_ending_ids = ids
	_match_over = true
	input_source.accepting = false
	sounds.play("win")
	celebration.celebrate(title, big, sub, ids)
	_place_restart_button(true)  # 축하 화면에서는 다시 하기 버튼을 크게, 가운데 아래에
	if not _say_ai("final_win", str(ids[0]) if ids.size() == 1 else "", "", 1.9):  # 팡파레가 끝난 뒤에
		announcer.say("%s %s. %s" % [title, big, sub])


## 스코어카드를 다시 그려요 (점수가 바뀌었거나 새 홀이 시작될 때)
func _refresh_scorecard() -> void:
	if not _match_active:
		return
	scorecard.show_current = true
	_layout_scorecard()


## 위쪽 스코어카드 자리와 크기. 가로 화면에서는 아래 점수판을 그만큼 내려요.
func _layout_scorecard() -> void:
	var two_lines := tournament.holes_total > ScoreCard.COLUMNS
	if _portrait:
		scorecard.position = Vector2(40, 142)
		scorecard.setup(tournament, game.players, 1000.0, 30.0 if two_lines else 50.0)
	else:
		scorecard.position = Vector2(1100, 118)
		scorecard.setup(tournament, game.players, 780.0, 30.0 if two_lines else 44.0)
		_place(scoreboard, Rect2(1100, scorecard.position.y + scorecard.size.y + 12.0, 780, 540))


## 그만두기: 먼저 확인 창을 보여 줘요
func _ask_quit() -> void:
	if not _match_active or _match_over or start_menu.visible:
		return
	sounds.play("flip")
	quit_dialog.visible = true


## 족보 보기가 열려 있는지 (모니터 또는 터치 창)
func _guide_open() -> bool:
	return guide.is_open or guide_touch.is_open


## J 키 / "족보 보기" 버튼: 족보표를 열어요. 열려 있는 동안은 공을 받지 않아요 (닫으면 이어서).
func _open_guide() -> void:
	if _guide_open() or calibration.active:
		return  # 시작 화면에서도, 게임 중에도 열려요
	sounds.play("select")
	input_source.blocked = true
	guide.open(game.rules)
	if _control_on:
		guide_touch.open(game.rules)  # 터치 화면에도 같이 보여 줘요 (닫기 버튼을 거기서 눌러도 돼요)


func _close_guide(with_sound := true) -> void:
	if not _guide_open():
		return
	guide.close()
	guide_touch.close()
	input_source.blocked = false
	if with_sound:
		sounds.play("cancel")


## F 키: 족보 공개 연출을 등급별로 미리 봐요. (끗 → 좋은 끗 → 땡 → 광땡 순서로 돌아가며)
func _preview_hand_fx() -> void:
	# 게임이 진행 중일 때(공을 받는 중이 아닐 때)는 흐름이 꼬이지 않게 미리 보기를 하지 않아요
	if start_menu.visible or hand_fx.playing or hole_overlay.visible or calibration.active or not input_source.accepting:
		return
	var samples := [
		{"tier": HandEvaluator.Tier.KKEUT, "name": "다섯 끗", "a": "02_1", "b": "03_2"},
		{"tier": HandEvaluator.Tier.GOOD, "name": "갑오", "a": "04_2", "b": "05_1"},
		{"tier": HandEvaluator.Tier.DDAENG, "name": "육땡", "a": "06_1", "b": "06_2"},
		{"tier": HandEvaluator.Tier.GWANG, "name": "삼팔광땡", "a": "03_1", "b": "08_1"},
	]
	var sample: Dictionary = samples[_preview_tier % samples.size()]
	_preview_tier += 1
	var who: Dictionary = game.current_player() if not game.players.is_empty() else {}
	_previewing = true
	_preview_char = str(who.get("character", ""))
	_preview_name = sample["name"]
	_preview_prev_accepting = input_source.accepting
	input_source.accepting = false  # 미리 보는 동안은 공을 받지 않아요
	hand_fx.play(sample["tier"], sample["name"],
		[{"image": CardData.IMAGE_DIR + sample["a"] + ".png", "name": sample["a"]},
		 {"image": CardData.IMAGE_DIR + sample["b"] + ".png", "name": sample["b"]}],
		who.get("name", ""), who.get("character", ""))


## 확인: 지금까지 점수로 결과 화면을 보여 줘요. (끝난 홀이 하나도 없으면 처음 화면으로)
func _quit_match() -> void:
	quit_dialog.visible = false
	_flow_id += 1
	hand_fx.cancel()
	_fx_hand = {}
	input_source.accepting = false
	reveal_spot.clear()
	hole_overlay.dismiss()
	if tournament.played_holes() == 0:
		show_start_menu()
		return
	_overlay_mode = "final"
	_overlay_quit = true
	_hole_ending = true
	turn_label.text = "그만뒀어요"
	_set_turn_face("")
	hole_overlay.show_result("지금까지 결과", "%d홀까지 했어요" % tournament.played_holes(),
		tournament, game.players, 5.0, "우승 발표까지", false)


func _on_turn_changed(_player: Dictionary) -> void:
	_update_turn_label()
	turn_banner.pop()  # 얼굴이 통 튀어나와요
	_update_players_label()
	if _turn_voice_deferred and voice_bank.is_active():
		return  # 효과음, 연출이 끝난 뒤에 말해요 (_speak_deferred_turn)
	_speak_turn(0.5)


## AI 음성 멘트를 말해 봐요. 멘트를 찾았으면 true (그러면 예전 Windows 음성은 건너뛰어요).
## 찾는 순서: 그 캐릭터 → 전체. delay = 효과음이 끝나길 기다리는 시간(초)
func _say_ai(when: String, char_id: String, hand := "", delay := 0.0) -> bool:
	if voice_bank.say(when, char_id, hand, delay):
		announcer.stop()
		return true
	return false


## index 번째 사람의 캐릭터 id (없으면 "")
## 사람들 이름 목록 (이긴 이유 문장에 써요)
func _player_names() -> Array:
	var names := []
	for player in game.players:
		names.append(player["name"])
	return names


func _character_of(index: int) -> String:
	if index >= 0 and index < game.players.size():
		return str(game.players[index].get("character", ""))
	return ""


## 지금 차례인 사람의 "내 차례" 멘트. AI 멘트가 없으면 예전 Windows 음성으로 말해요.
func _speak_turn(delay := 0.0) -> void:
	if game.is_finished or game.players.is_empty():
		return
	if _say_ai("turn", game.current_player().get("character", ""), "", delay):
		_hole_speech = false  # "N홀." 안내는 이번엔 건너뛰어요
		return
	announcer.say(_turn_speech())


## 미뤄 둔 차례 멘트를 지금 말해요 (좌악~ 이나 패 돌리기가 끝난 뒤)
func _speak_deferred_turn() -> void:
	var was_deferred := _turn_voice_deferred
	_turn_voice_deferred = false
	if was_deferred and voice_bank.is_active():
		_speak_turn(0.6)  # "띵" 효과음이 끝난 뒤에


## 지금 멘트가 끝나면 다음 사람 차례 멘트를 해요 (놓침 멘트 다음)
func _speak_turn_after_voice() -> void:
	var flow := _flow_id
	await voice_bank.line_finished
	if flow == _flow_id and not game.is_finished and not start_menu.visible:
		_speak_turn(0.3)


## 새 홀을 시작할 때: (첫 홀이면 "게임시작" 멘트 →) "패돌리기" 멘트
func _voice_round_start(first: int) -> void:
	var char_id := _character_of(first)
	var is_start := _announce_start
	_announce_start = false
	var flow := _flow_id
	if is_start and _say_ai("start", char_id, "", 0.4):
		await voice_bank.line_finished
		if flow != _flow_id:
			return
	_say_ai("deal", char_id, "", 0.0 if is_start else 0.9)  # 섞는 소리가 끝난 뒤에


## 말로 하는 차례 안내
func _turn_speech() -> String:
	if game.is_finished or game.players.is_empty():
		return ""
	var player := game.current_player()
	var prefix := ""
	if _hole_speech and _match_active:
		prefix = "%d홀. " % tournament.hole
		_hole_speech = false
	if int(player["slots"]) == 0:
		return prefix + "%s 차례예요." % player["name"]
	return prefix + "%s, 두 번째 패를 쳐 주세요." % player["name"]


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
	_set_turn_face("")
	_hole_reason = ""
	var speech := ""
	if result["redeal"]:
		turn_label.text = "다시 해요!"
		_ending_sound = "draw"
		_hole_summary = "다시 해요!"
		var reason: String = result["reason"]
		info_label.text = ("%s 다시 해요" % reason if reason.ends_with("서")
			else "%s 나와서 다시 해요" % Korean.i_ga(reason))
		speech = "다시 해요."
		_ending_voice = {"when": "redeal", "char": _character_of(tournament.first_player())}
	else:
		# 이긴 사람 +1점 (비기면 비긴 사람 모두 +1점). 점수 장부에 적어요.
		var winners: Array[int] = []
		var winner_names: Array[String] = []
		var winner_ids: Array[String] = []
		for i in result["winners"]:
			winners.append(i)
			winner_names.append(game.players[i]["name"])
			winner_ids.append(game.players[i].get("character", ""))
		tournament.record_hole(winners)
		var best: Dictionary = result["results"][result["winners"][0]]
		_ending_sound = "win"
		if game.players.size() == 1:
			turn_label.text = "내 족보: %s" % best["name"]
			_hole_summary = "내 족보: %s · +1점" % best["name"]
			speech = "내 족보는 %s." % best["name"]
		elif winner_names.size() == 1:
			turn_label.text = "%s 이겼어요! (%s)" % [Korean.i_ga(winner_names[0]), best["name"]]
			_hole_summary = "%s 승리! (%s) · +1점" % [winner_names[0], best["name"]]
			speech = "%s 이겼어요. %s." % [Korean.i_ga(winner_names[0]), best["name"]]
			_hole_reason = HandEvaluator.explain(result, _player_names())
		else:
			_hole_reason = HandEvaluator.explain(result, _player_names())
			turn_label.text = "비겼어요! (%s)" % ", ".join(winner_names)
			_hole_summary = "비겼어요! %s 모두 +1점" % " · ".join(winner_names)
			speech = "비겼어요. %s." % ", ".join(winner_names)
		_ending_voice = {"when": "draw" if winner_names.size() > 1 and game.players.size() > 1 else "hole_win",
			"char": winner_ids[0]}
		if winner_ids.size() == 1:
			_set_turn_face(winner_ids[0])
			turn_banner.pop()
		info_label.text = ("%s\n" % _hole_reason if _hole_reason != "" else "") + "잠시 뒤 스코어카드를 보여 드려요"
	_refresh_scorecard()
	_update_players_label()
	# AI 음성 멘트가 있으면 그걸 홀 결과 소리 다음에 들려주고(_hole_over), 없으면 예전 음성 안내
	if not (voice_bank.is_active() and voice_bank.has_line(_ending_voice.get("when", ""), _ending_voice.get("char", ""))):
		_ending_voice = {}
		announcer.say(speech)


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
	var mapping := tracker_client.mapping
	var options_changed := mapping.rotate_180 != display.mat_rotate_180 or mapping.full_window != display.mat_full_window
	_apply_window_mode()
	if options_changed:
		mapping.save_shared_options()  # 돌림·그림 전체를 바꿨으면 공용 파일에도 같이 써요
	info_label.text = "화면 설정을 저장했어요 (F2: 화면 설정)"
	if start_menu.visible:
		_choose_level(_selected_level, false)  # "다 안 들어가요" 안내를 새로 써요
	elif deck.boost_note() != "":
		info_label.text += "\n" + deck.boost_note()


## 저장된 화면 설정대로 두 창을 놓아요.
func _apply_window_mode() -> void:
	var count := DisplayServer.get_screen_count()
	var fixed := display.fixed_for(count)
	var two_screens := display.uses_two_screens(count)
	mat_window.apply_mode(display.test_mode, fixed.mat_screen, two_screens)
	mat_window.set_rotated(display.mat_rotate_180)
	tracker_client.mapping.rotate_180 = display.mat_rotate_180  # 모서리를 저장할 때 같이 써요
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
	hand_fx.fit_screen(screen, screen / 2.0)
	guide.fit_screen(screen)
	var stage: Rect2
	if portrait:
		# 위: 제목 → 스코어카드 → 안내 글씨 → 큰 패 무대 → 점수판 → 접속 상태 → 도움말
		stage = Rect2(40, 580, 1000, 510)
		turn_label.add_theme_font_size_override("font_size", 44)
		turn_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		reveal_spot.position = stage.get_center()
		info_label.add_theme_font_size_override("font_size", 34)
		_place(info_label, Rect2(40, 478, 1000, 96))
		_place(scoreboard, Rect2(40, 1100, 1000, 640))
		_place(tracker_label, Rect2(40, 1755, 1000, 66))
		_place(help_label, Rect2(40, 1825, 1000, 85))

	else:
		# 왼쪽: 큰 패 무대 / 오른쪽: 스코어카드 + 점수판 (점수판 자리는 _layout_scorecard 가 정해요)
		stage = Rect2(60, 125, 980, 770)
		turn_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		reveal_spot.position = Vector2(550, 510)
		info_label.add_theme_font_size_override("font_size", 36)
		_place(info_label, Rect2(60, 897, 980, 90))
		_place(scoreboard, Rect2(1100, 460, 780, 540))
		_place(tracker_label, Rect2(1100, 1002, 780, 30))
		_place(help_label, Rect2(1100, 1032, 780, 46))

	_screen_size = screen
	_portrait = portrait
	# 낙장 확인 글씨는 아래쪽 한구석에 (제목·캐릭터를 안 가리게)
	_miss_info.position = Vector2(40, 1690) if portrait else Vector2(60, 985)
	_layout_turn()
	_layout_scorecard()
	hole_overlay.fit_screen(screen)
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
	for layer in [start_menu, settings_menu, celebration, touch_layer, hole_overlay, hand_fx, guide]:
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
	hole_picker.position = pos
	notice_label.position = pos + Vector2(0, 887)
	notice_label.size = Vector2(1000, 90)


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
	# 런처에서 켜졌고 축하 화면이면: "같은 게임 또 하기" + 🏠 두 버튼
	var two := home_end_button != null and big and restart_button.visible
	if home_end_button != null:
		home_end_button.visible = two
		restart_button.text = "↻  같은 게임 또 하기" if two else "↻  다시 하기"
	# 그만두기 버튼은 라운드 게임 중에만 (축하 화면에서는 숨겨요)
	quit_button.visible = restart_button.visible and _match_active and not big and not _match_over
	guide_button.visible = quit_button.visible
	if _control_on:
		# 터치 창: 가운데에 아주 크게, 그 아래에 그만두기, 그 아래에 족보 보기
		_place(restart_button, Rect2(510, 420, 900, 260))
		restart_button.add_theme_font_size_override("font_size", 72 if two else 96)
		if two:
			_place(home_end_button, Rect2(510, 710, 900, 200))
			home_end_button.add_theme_font_size_override("font_size", 72)
		_place(quit_button, Rect2(560, 710, 800, 110))
		quit_button.add_theme_font_size_override("font_size", 56)
		_place(guide_button, Rect2(560, 850, 800, 120))
		guide_button.add_theme_font_size_override("font_size", 56)
	elif big and two:
		var w := 510.0  # 두 버튼을 나란히
		var top := _screen_size.y * (0.8 if _portrait else 0.78)
		var left := (_screen_size.x - w * 2 - 20) / 2.0
		_place(restart_button, Rect2(left, top, w, 150))
		restart_button.add_theme_font_size_override("font_size", 40)
		_place(home_end_button, Rect2(left + w + 20, top, w, 150))
		home_end_button.add_theme_font_size_override("font_size", 40)
	elif big:
		var w := 620.0
		_place(restart_button, Rect2((_screen_size.x - w) / 2.0, _screen_size.y * (0.8 if _portrait else 0.78), w, 150))
		restart_button.add_theme_font_size_override("font_size", 58)
	elif _portrait:
		_place(restart_button, Rect2(30, 1765, 330, 130))
		restart_button.add_theme_font_size_override("font_size", 40)
		_place(quit_button, Rect2(375, 1765, 330, 130))
		quit_button.add_theme_font_size_override("font_size", 40)
		_place(guide_button, Rect2(720, 1765, 330, 130))
		guide_button.add_theme_font_size_override("font_size", 40)
	else:
		_place(restart_button, Rect2(40, 992, 330, 80))
		restart_button.add_theme_font_size_override("font_size", 34)
		_place(quit_button, Rect2(390, 992, 330, 80))
		quit_button.add_theme_font_size_override("font_size", 34)
		_place(guide_button, Rect2(740, 992, 340, 80))
		guide_button.add_theme_font_size_override("font_size", 34)
	_place_quit_dialog()


## "그만둘까요?" 창을 화면 가운데에 놓아요
func _place_quit_dialog() -> void:
	var screen := Vector2(ControlWindow.DESIGN_SIZE) if _control_on else _screen_size
	_quit_dim.size = Vector2(maxf(screen.x, screen.y), maxf(screen.x, screen.y)) + Vector2(400, 400)
	_quit_dim.position = Vector2(-200, -200)
	_quit_panel.position = (screen - _quit_panel.size) / 2.0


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
	# 그만두기 버튼 + 확인 창
	quit_button.text = "■  그만두기"
	quit_button.focus_mode = Control.FOCUS_NONE
	_style_button(quit_button, Color(0.25, 0.28, 0.32), Color(0.75, 0.8, 0.85))
	quit_button.pressed.connect(_ask_quit)
	quit_button.visible = false
	touch_layer.add_child(quit_button)
	# 족보 보기 버튼 (J 키와 같아요)
	guide_button.text = "📖 족보 보기"
	guide_button.focus_mode = Control.FOCUS_NONE
	_style_button(guide_button, Color(0.12, 0.35, 0.6), Color(0.7, 0.9, 1))
	guide_button.pressed.connect(_open_guide)
	guide_button.visible = false
	touch_layer.add_child(guide_button)
	_build_quit_dialog()


## "그만둘까요?" 확인 창: [계속하기] [그만두기]
func _build_quit_dialog() -> void:
	quit_dialog.visible = false
	quit_dialog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quit_dim.color = Color(0, 0, 0, 0.75)
	_quit_dim.mouse_filter = Control.MOUSE_FILTER_STOP  # 뒤의 버튼이 눌리지 않게 막아요
	quit_dialog.add_child(_quit_dim)
	_quit_panel.size = Vector2(860, 440)
	var back := Panel.new()
	back.size = _quit_panel.size
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.16, 0.12)
	style.border_color = Color(1, 0.85, 0.4)
	style.set_border_width_all(6)
	style.set_corner_radius_all(36)
	back.add_theme_stylebox_override("panel", style)
	_quit_panel.add_child(back)
	var title := Label.new()
	title.text = "그만할까요?"
	title.add_theme_font_size_override("font_size", 72)
	title.add_theme_color_override("font_color", Color(1, 0.85, 0.4))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(0, 40)
	title.size = Vector2(860, 100)
	_quit_panel.add_child(title)
	var note := Label.new()
	note.text = "지금까지 점수로 결과를 보여 줄게요."
	note.add_theme_font_size_override("font_size", 38)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.position = Vector2(0, 150)
	note.size = Vector2(860, 70)
	_quit_panel.add_child(note)
	var keep := Button.new()
	keep.text = "계속하기"
	keep.position = Vector2(50, 270)
	keep.size = Vector2(360, 130)
	var leave := Button.new()
	leave.text = "그만두기"
	leave.position = Vector2(450, 270)
	leave.size = Vector2(360, 130)
	for button in [keep, leave]:
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 56)
		_quit_panel.add_child(button)
	_style_button(keep, Color(0.12, 0.5, 0.25), Color(1, 0.85, 0.4))
	_style_button(leave, Color(0.7, 0.2, 0.15), Color(1, 0.85, 0.4))
	keep.pressed.connect(func():
		sounds.play("flip", 0.8)
		quit_dialog.visible = false)
	leave.pressed.connect(_quit_match)
	quit_dialog.add_child(_quit_panel)
	touch_layer.add_child(quit_dialog)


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
	settings_button.offset_left = 250
	settings_button.offset_right = 470
	settings_button.offset_top = 807
	settings_button.offset_bottom = 877
	# 설정 버튼 옆에 "족보 보기" (J 키와 같아요)
	guide_menu_button.text = "📖 족보 보기 (J)"
	guide_menu_button.focus_mode = Control.FOCUS_NONE
	guide_menu_button.add_theme_font_size_override("font_size", 30)
	_style_button(guide_menu_button, Color(0.12, 0.35, 0.6), Color(0.7, 0.9, 1))
	guide_menu_button.offset_left = 490
	guide_menu_button.offset_right = 750
	guide_menu_button.offset_top = 807
	guide_menu_button.offset_bottom = 877
	guide_menu_button.pressed.connect(_open_guide)
	settings_button.get_parent().add_child(guide_menu_button)
