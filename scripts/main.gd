extends Node2D
## 섯다 게임의 진행 담당이에요. 화면 모양은 모든 게임이 같이 쓰는 부품(scripts/core)이 그려요.
##   1번 화면 (MatWindow, 프로젝터 → 매트): 패만 깔려 있고, 공이 멈춘 패가 뒤집혀요.
##   2번 화면 (이 창, 정면): 선수 카드 4장(SeatBoard), 가운데에 크게 보이는 패(SutdaTable), 결과.
##   3번 화면 (ControlWindow, 터치): 처음 메뉴(StartMenu)와 버튼.
## 공 신호는 매트 창 안의 InputSource 에서 와요: golf_traker(진짜 공) 또는 매트 창 왼쪽 클릭.
## 키 (어느 창에서 눌러도 돼요): Enter = 시작 / 다음, M = 멀리건, R = 다시 하기, Q 두 번 = 그만두기,
##   J = 규칙, G = 족보, C = 매트 맞추기, S = 소리, V = 음성, F2 = 설정, F11 = 시험 ↔ 실전, + / - = 패 크기

const KEYS_HELP := "Enter: 다음  M: 멀리건  R: 다시 하기  Q: 그만두기  J: 규칙  G: 족보  C: 매트 맞추기  K: 모서리 표시  S: 소리  V: 음성  + / -: 패 크기  [ / ]: 패 간격  F11: 시험  F2: 설정"
const HOME_AGAIN := "다른 게임을 고르려면 Q 를 한 번 더 눌러 주세요"
const QUIT_AGAIN := "그만두고 처음 메뉴로 가려면 한 번 더 눌러 주세요"
const HOLE_CARD_SECONDS := 5.0  ## 홀 결과를 보여 주는 시간 (초)
const REVEAL_HOLD_SECONDS := 0.6  ## 큰 패가 멈춘 뒤 보여 주는 시간 (초)
## 정면 가로 화면에서 두 제목 사이, 안내 글이 들어가는 자리
const NOTICE_AREA := Rect2(622, 6, 676, 110)
## 정면 세로 화면에서 매트의 패를 보여 주는 자리
const PORTRAIT_STAGE := Rect2(40, 850, 1000, 690)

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
@onready var info_label: Label = $InfoLabel
@onready var sounds: SoundBoard = $SoundBoard
@onready var settings_menu: SettingsMenu = $SettingsMenu
@onready var backdrop: ThemedBackdrop = $Background
@onready var help_label: Label = $HelpLabel

## 처음 메뉴: 모든 게임이 같이 쓰는 메뉴 + 섯다의 "패 보기"
var start_menu := SutdaMenu.new()
## 정면 화면 연출 묶음: 선수 카드, 큰 글자, 홀 결과, 우승 화면
var effects := ShowEffects.new()
var button_sounds := ButtonSounds.new()
## 정면 가운데에 매트의 패를 그려 주는 도구와, 세로 화면용 무대
var table := SutdaTable.new()
var portrait_view := SutdaView.new()
var title_label := Label.new()
var title_en_label := Label.new()
## 홀 결과 아래의 글: 왜 이겼나 + 다음 홀까지 몇 초
var _hole_note := Label.new()
var _reveal_layer := CanvasLayer.new()
## 라운드 게임 점수 장부
var tournament := Tournament.new()
## 규칙 보기 / 족보 보기: 정면용과 터치 창용
var rules := RulesGuide.new()
var touch_rules := RulesGuide.new()
var guide := HandGuide.new()
var guide_touch := HandGuide.new()
## 터치 버튼들 (우승 화면보다 위 층)
var touch_layer := CanvasLayer.new()
var next_button := Button.new()
var mulligan_button := Button.new()
var restart_button := Button.new()
var quit_button := Button.new()
var rules_button := Button.new()
var guide_button := Button.new()
var settings_button := Button.new()
## 런처에서 켜졌을 때만 생겨요 (쪽지가 없으면 null). 처음 메뉴의 것은 StartMenu 가 만들어요
var home_button: Button
var launcher_idle: LauncherIdle
## 설정 저장소 안내 글씨 (처음 메뉴 위, 노란 글씨)
var notice_label := Label.new()
var _quit_until := 0
var _quit_notice := Label.new()
var _button_look := []  ## 버튼 자리를 다시 잡아야 하는지 보는 표시

## 처음 메뉴에서 고른 값
var _choice := {}
## 지금 라운드 게임 중인지 / 우승 화면까지 왔는지
var _match_active := false
var _match_over := false
## 정면 화면에 "지금 차례"로 보여 주는 사람. 패 공개가 끝나야 다음 사람으로 바뀌어요
var _shown := 0
## 가져간 패를 정면에 보여 주는 중인지
var _revealing := false
## 홀 결과가 떠 있을 남은 시간 (0 이면 안 떠 있어요)
var _card_left := 0.0
## 홀이 끝난 뒤 흐름을 끊어야 할 때(R, 그만두기) 올려서 기다리던 일을 그만두게 해요
var _flow_id := 0
var _hole_ending := false
## 홀 시작 때 "3홀" 하고 말해 줄지
var _hole_speech := false
var _hole_summary := ""
## 홀 결과에 보여 줄 "왜 이겼나" 한 줄 (예: "펭귄 삼땡 > 문어 갑오")
var _hole_reason := ""
## 음성 안내 (V 키로 켜고 끄기)
var announcer := Announcer.new()
var _portrait := false
var _screen := Vector2(1920, 1080)

## 어느 모니터에 어떤 창을 띄울지 (F2 화면 설정 메뉴에서 바꿔요)
var display := DisplaySettings.new()
## 3번 화면: 터치 모니터. 켜져 있으면 처음 메뉴와 버튼을 모두 여기로 옮겨요.
var control_window := ControlWindow.new()
var _control_on := false

## AI 음성 멘트 (tools/make_voices.py 로 미리 만든 mp3). 없으면 예전 Windows 음성 안내를 써요.
var voice_bank := VoiceBank.new()
## 다음 차례 멘트를 좌악~ / 패 돌리기가 끝난 뒤로 미뤄 둔 상태인지 (효과음, 연출과 겹치지 않게)
var _turn_voice_deferred := false
## 첫 홀을 시작하는 중인지 ("게임시작" 멘트를 한 번만 하려고)
var _announce_start := false
## 홀이 끝난 뒤 들려줄 멘트 {"when":, "char":}와 소리
var _ending_voice := {}
var _ending_sound := ""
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

## F2 에 보여 줄 접속 상태 글자와 마지막 멈춤 자리 글자
var _tracker_text := ""
var _stop_line := ""
## 지금 적용된 "볼트래커 = 프로젝터 그림" 값 (-1 = 아직 적용 전)
var _full_window_applied := -1


func _ready() -> void:
	get_window().title = "섯다"  # 프로젝트 이름은 저장 폴더 이름이기도 해서 그대로 두고, 보이는 창 이름만 바꿔요
	display.load_saved()
	add_child(announcer)
	add_child(voice_bank)
	# 매트 mm → 매트 화면 픽셀 번역기. 저장해 둔 모서리가 있으면 불러와요.
	var mapping := MatMapping.new(Vector2(mat_window.mat_size))
	mapping.load_saved()
	tracker_client.mapping = mapping
	_sync_shared_mat()
	deck.mapping = mapping
	mapping.changed.connect(deck.relayout)
	deck.layout_changed.connect(_on_deck_layout_changed)
	mat_view.set_mapping(mapping)
	table.deck = deck
	table.mapping = mapping
	table.hide()  # 매트의 패는 Deck 이 그려요. 이건 정면에 옮겨 그리는 일만 해요
	add_child(table)
	_build_monitor()
	_build_touch_layer()
	# 창 모드: 저장해 둔 모드(시험 / 실전)로 창을 놓아요. F11 로 바꿔요.
	_apply_window_mode.call_deferred()  # 창이 다 만들어진 다음에 옮겨요
	settings_menu.setup(display)
	settings_menu.deck = deck  # F2 에서 난이도별 패 크기 배율
	settings_menu.voice_bank = voice_bank  # F2 에서 AI 음성 켜고 끄기
	settings_menu.applied.connect(_on_display_settings_applied)
	settings_menu.calibrate_requested.connect(_toggle_calibration)
	settings_menu.corner_marks_requested.connect(_toggle_corner_marks)
	settings_menu.reset_requested.connect(_reset_display_settings)
	settings_menu.settings_restored.connect(_on_settings_restored)
	tracker_client.connection_changed.connect(_on_tracker_connection_changed)
	calibration.finished.connect(_on_calibration_finished)
	calibration.mode_changed.connect(_show_calibration_help)
	calibration.align_pressed.connect(_toggle_align)
	input_source.ball_stopped.connect(_on_ball_stopped)
	input_source.ball_lost.connect(_on_ball_lost)
	input_source.notice.connect(_on_notice)
	input_source.stop_seen.connect(_on_stop_seen)
	# 공의 길: 매트와 정면에 같이 그려요 (golf_traker 가 보내는 실시간 좌표)
	input_source.ball_track_started.connect(_track_started)
	input_source.ball_moved.connect(_track_moved)
	input_source.ball_path.connect(_track_path)
	input_source.ball_track_cancelled.connect(_track_cancelled)
	_setup_log_warning.call_deferred()
	reveal_spot.reveal_finished.connect(_on_reveal_finished)
	reveal_spot.slapped.connect(_on_slapped)
	reveal_spot.slap_soon.connect(sounds.play.bind("slap"))  # "탁!" 이 손이 닿는 순간에 들리게 조금 먼저
	hand_fx.named.connect(_on_hand_named)
	hand_fx.finished.connect(_on_hand_fx_finished)
	game.turn_changed.connect(_on_turn_changed)
	game.round_finished.connect(_on_round_finished)
	# 패 돌리기 연출: 한 장마다 "슉-탁", 다 놓이면 몇 초 보여주고, 엎을 때 "휙"
	deck.card_dealt.connect(func(_i): sounds.play("deal", randf_range(0.9, 1.1)))
	deck.all_cards_shown.connect(func(): info_label.text = "패를 잘 보세요! %d초 뒤에 엎어요" % roundi(deck.show_seconds))
	deck.cards_hiding.connect(func(): sounds.play("flip"))
	deck.deal_finished.connect(_on_deal_finished)
	# 매트 창에서 누른 키도 여기로 보내요.
	mat_window.window_input.connect(_on_mat_window_input)
	_setup_launcher()
	show_start_menu()
	_show_settings_notices()


func _exit_tree() -> void:
	# 런처 도구가 이 창의 함수를 붙잡고 있으면 끝날 때 문제가 생겨요. 놓아 줘요.
	LauncherLink.clear_before_quit()
	LauncherLink.press_sound = Callable()
	Card.forget_pictures()


## 선수 카드 사이의 무대를 섯다용(패를 크게)으로 바꿔 끼워요.
func _use_big_view() -> void:
	var seats := effects.seats
	seats.view.free()
	seats.view = SutdaView.new()
	seats.view.game = table
	seats.view.banner = effects.banner
	seats.view.hide()
	seats.add_child(seats.view)
	seats.move_child(seats.view, 0)


## 정면 화면에 필요한 것을 모두 붙여요. (자리는 _apply_layout 과 _place_stage 가 정해요)
func _build_monitor() -> void:
	title_label.text = "섯다"
	title_en_label.text = "SEOTDA"
	for title in [title_label, title_en_label]:
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		title.add_theme_color_override("font_color", Color(1, 0.86, 0.42))
		add_child(title)
	help_label.text = KEYS_HELP
	portrait_view.game = table
	add_child(portrait_view)
	effects.sounds = sounds
	effects.info_label = info_label
	_use_big_view()
	effects.seats.drawer = _draw_seat_cell
	effects.setup_nodes(self)
	effects.layout_changed.connect(_place_stage)
	effects.cards.add_child(_hole_note)
	_hole_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hole_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hole_note.add_theme_font_size_override("font_size", 36)
	_hole_note.add_theme_color_override("font_color", Color(1, 0.9, 0.6))
	_reveal_layer.layer = 5
	add_child(_reveal_layer)
	reveal_spot.reparent(_reveal_layer, false)
	add_child(hand_fx)
	hand_fx.sounds = sounds
	hand_fx.shake_target = self
	button_sounds.sounds = sounds
	add_child(button_sounds)
	add_child(start_menu)  # 화면에 먼저 붙여야 멀리건 동그라미가 제자리에 놓여요
	start_menu.setup_view({"title": "섯다", "counts": range(GameManager.MIN_PLAYERS, GameManager.MAX_PLAYERS + 1),
		"holes": Tournament.OPTIONS, "levels": Deck.LEVEL_NAMES}, roundi(deck.show_seconds))
	start_menu.start_requested.connect(_begin_match)
	start_menu.level_picked.connect(deck.set_level)  # 매트에서 패 크기를 미리 봐요
	start_menu.character_picked.connect(func(id: String): voice_bank.say("hello", id))
	add_child(rules)
	add_child(guide)
	control_window.visible = false
	add_child(control_window)
	control_window.add_child(touch_rules)
	control_window.add_child(guide_touch)
	for touch_guide in [touch_rules, guide_touch]:
		touch_guide.fit_screen(Vector2(ControlWindow.DESIGN_SIZE))
	for window_guide in [rules, touch_rules, guide, guide_touch]:
		window_guide.close_pressed.connect(_close_guide)
	control_window.window_input.connect(_on_mat_window_input)  # 터치 창에서 누른 키도 받아요


## 버튼은 큰 터치 버튼으로 만들어요. 보여 줄 것은 _button_rows, 자리는 _place_buttons 가 정해요.
func _build_touch_layer() -> void:
	touch_layer.layer = 9
	add_child(touch_layer)
	for row in [[next_button, "▶  다음", _finish_hole_card], [mulligan_button, "↶  멀리건 쓰기", _use_mulligan],
			[restart_button, "↻  다시 하기", _restart], [quit_button, "■  그만두기", _quit_match],
			[rules_button, "📖  규칙 보기", _open_rules], [guide_button, "🎴  족보 보기", _open_guide],
			[settings_button, "⚙  설정", settings_menu.open]]:
		var button: Button = row[0]
		button.text = row[1]
		button.focus_mode = Control.FOCUS_NONE
		button.clip_text = true  # 글자가 길어도 옆 버튼을 덮지 않아요
		button.pressed.connect(row[2])
		touch_layer.add_child(button)
	button_sounds.watch(self)  # 모든 버튼에 누르는 소리
	for label in [notice_label, _quit_notice]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_size_override("font_size", 26)
		label.add_theme_color_override("font_color", Color(1, 0.88, 0.45))
		label.add_theme_constant_override("outline_size", 6)
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.hide()
	touch_layer.add_child(notice_label)
	add_child(_quit_notice)


## 런처에서 켜졌을 때(--from-launcher)만 🏠 버튼과 3분 자동 종료가 생겨요. 쪽지가 없으면 아무것도 안 해요.
## 끄는 순서: ① 설정 저장 → ② 볼트래커 끊기 → ③ 끄기 (LauncherLink.quit_to_launcher 가 이 순서대로 해요)
func _setup_launcher() -> void:
	LauncherLink.clear_before_quit()  # 장면을 다시 불러와도 예전 등록이 남지 않게
	LauncherLink.on_before_quit(display.save)
	LauncherLink.on_before_quit(tracker_client.close)
	home_button = LauncherLink.add_home_button(touch_layer, Rect2(0, 0, 400, 130))
	# 처음 메뉴가 보이는 동안만 3분 세요
	launcher_idle = LauncherLink.watch_idle(self, func() -> bool: return start_menu.visible)


# ---------- 처음 메뉴와 경기 시작 ----------

## 처음 메뉴를 열어요. 이때는 공 신호를 받지 않아요.
func show_start_menu() -> void:
	_stop_flow()
	_match_active = false
	_match_over = false
	_quit_until = 0
	input_source.accepting = false
	_clear_ball_marks()
	info_label.text = "터치 화면에서 골라 주세요" if _control_on else ""
	deck.deal()  # 매트에는 뒷면 카드가 깔려 있어요
	if SettingsStore.get_value("game", "mulligans", null) == null:
		SettingsStore.set_values("game", {"mulligans": GameManager.DEFAULT_MULLIGANS})
	start_menu.open()
	deck.set_level(start_menu.level)
	effects.turn_start(_turn_info())
	mat_view.set_turn_color(Color.BLACK)


## 하던 연출, 멘트, 기다리던 일을 모두 멈춰요.
func _stop_flow() -> void:
	_flow_id += 1
	_close_guide(false)
	hand_fx.cancel()
	_fx_hand = {}
	_previewing = false
	_revealing = false
	_hole_ending = false
	_card_left = 0.0
	_ending_sound = ""
	_ending_voice = {}
	_turn_voice_deferred = false
	voice_bank.stop()
	announcer.stop()
	reveal_spot.clear()
	effects.clear()


## 백업을 불러왔어요: 게임을 처음부터 다시 시작해서 되돌린 설정을 모두 새로 읽어요.
func _on_settings_restored() -> void:
	get_tree().reload_current_scene.call_deferred()


## 설정 저장소가 알려 주는 안내(예: "설정 파일이 깨져서 기본값으로 시작해요")를 처음 메뉴에 보여 줘요.
func _show_settings_notices() -> void:
	var notices := SettingsStore.take_notices()
	notice_label.text = " ".join(notices).replace("\n", " ")  # 메뉴 제목을 덮지 않게 한 줄로
	notice_label.visible = not notices.is_empty()
	notice_label.add_theme_font_size_override("font_size", 20 if _control_on else 26)


## [게임 시작]을 눌렀어요. choice = {"players": [이름표], "count", "holes", "level", "mulligans"}
func _begin_match(choice: Dictionary) -> void:
	_choice = choice
	start_menu.hide()
	notice_label.hide()
	sounds.play("start")
	game.character_ids.assign(choice.players)
	game.player_count = choice.players.size()
	game.chances = choice.mulligans
	deck.set_level(choice.level)
	deck.keep_open = choice.get("card_view", 0) == 1
	tournament.setup(choice.players.size(), choice.holes)
	_match_active = true
	_match_over = false
	_announce_start = true
	new_round(0)


## 같은 사람, 같은 설정으로 1홀부터 다시 해요.
func _restart() -> void:
	if not start_menu.visible and not _choice.is_empty():
		_begin_match(_choice)


## 새로 섞어서 깔고, 새 홀(섯다 한 판)을 시작해요. first = 먼저 치는 사람 번호
func new_round(first := 0) -> void:
	_stop_flow()
	_quit_until = 0
	_hole_speech = true
	_turn_voice_deferred = true  # 첫 차례 멘트는 패 돌리기가 끝난 뒤에 (_on_deal_finished)
	deck.deal_animated()  # 사람이 돌리듯이 한 장씩 쫘악 → 몇 초 보여주고 → 엎어요 ("계속 보기"면 안 엎어요)
	_clear_ball_marks()
	sounds.play("shuffle")
	for card in deck.cards:
		card.flipped.connect(_on_card_flipped)
	input_source.accepting = false  # 패를 다 돌리고 엎을 때까지 기다려요 (_on_deal_finished)
	info_label.text = "%d홀 · 패를 돌리고 있어요..." % tournament.hole
	game.start_round(first)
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


## 단축키. 새 키를 만들면 CLAUDE.md 6번 표에도 적어요.
func _handle_key(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if _guide_open():
		# 족보 보기가 열려 있는 동안은 J / Esc 로 닫는 것만 해요 (게임은 그대로 멈춰 있어요)
		if event.keycode in [KEY_J, KEY_G, KEY_ESCAPE]:
			_close_guide()
		return
	if event.keycode == KEY_F2 or (settings_menu.visible and event.keycode == KEY_ESCAPE):
		settings_menu.toggle()
		return
	if settings_menu.visible:
		return  # 설정 메뉴가 열려 있을 때는 다른 키를 무시해요
	match event.keycode:
		KEY_J:
			_open_rules()
		KEY_G:
			_open_guide()
		KEY_F11:
			_toggle_test_mode()
		KEY_C:
			_toggle_calibration()
		KEY_K:
			_toggle_corner_marks()
		KEY_EQUAL, KEY_PLUS, KEY_KP_ADD, KEY_MINUS, KEY_KP_SUBTRACT:
			var step := -0.05 if event.keycode in [KEY_MINUS, KEY_KP_SUBTRACT] else 0.05
			var factor := deck.change_size(step)
			var note := deck.boost_note()
			info_label.text = "%s 패 크기 %d%% (+ / - 키)" % [deck.level_name(), roundi(factor * 100)] \
				+ ("" if note == "" else "\n" + note) + _hole_warning()
		KEY_BRACKETLEFT, KEY_BRACKETRIGHT:
			var spread := deck.change_spread(-0.05 if event.keycode == KEY_BRACKETLEFT else 0.05)
			info_label.text = "패 간격 %d%% ([ / ] 키)" % roundi(spread * 100) + _hole_warning()
		KEY_V:
			var voice_on := announcer.toggle()
			voice_bank.set_enabled(voice_on)  # AI 음성 멘트도 같이 켜고 꺼요
			info_label.text = "음성 안내를 켰어요" if voice_on else "음성 안내를 껐어요"
		KEY_S:
			info_label.text = "소리 켰어요" if sounds.toggle() else "소리 껐어요"
		_:
			if calibration.active:
				_calibration_key(event.keycode)
			else:
				_game_key(event.keycode)


func _calibration_key(key: Key) -> void:
	match key:
		KEY_TAB:
			if calibration.has_holes():
				calibration.toggle_mode()
			else:
				info_label.text = "홀컵 맞추기를 쓸 수 없어요\n" + _holes_missing_text()
		KEY_BACKSPACE:
			calibration.remove_last()
		KEY_A:
			_toggle_align()
		KEY_Z:
			calibration.undo_align()


func _game_key(key: Key) -> void:
	if start_menu.visible:
		if key in [KEY_ENTER, KEY_KP_ENTER]:
			start_menu.start()
		elif key == KEY_Q and start_menu.home_button:
			_quit_by_key()
		return
	match key:
		KEY_ENTER, KEY_KP_ENTER:
			_finish_hole_card()
		KEY_M:
			_use_mulligan()
		KEY_R:
			_restart()
		KEY_Q:
			_quit_match()
		KEY_F:
			_preview_hand_fx()


# ---------- 공의 길 ----------

## 지금 정면에서 매트의 패를 보여 주는 무대 (가로 = 선수 카드 사이, 세로 = 아래쪽)
func _view() -> StageView:
	return portrait_view if _portrait else effects.seats.view


func _track_started(_source: String) -> void:
	ball_trail.start()
	ball_marker.visible = false
	mat_view.clear_stop()
	_view().start_ball()


func _track_moved(point: Vector2, _source: String) -> void:
	ball_trail.add_point(point)
	if not calibration.active:
		_view().move_ball(tracker_client.mapping.pixel_to_mm(point))


func _track_path(points: PackedVector2Array, _source: String) -> void:
	ball_trail.finish(points)
	if calibration.active:
		return
	var path := PackedVector2Array()
	for point in points:
		path.append(tracker_client.mapping.pixel_to_mm(point))
	_view().set_path(path)


func _track_cancelled(_source: String) -> void:
	ball_trail.clear()
	_view().clear_ball()


## "공이 여기서 멈췄어요" 방송을 받으면 하는 일이에요.
## 결과가 나왔으니 매트의 길은 바로 지워요. 정면에서는 멈춘 자리까지 1.5초 보여 준 뒤 사라져요.
func _on_ball_stopped(point: Vector2, source: String) -> void:
	ball_trail.clear()
	if game.is_finished or start_menu.visible or deck.is_dealing:
		_view().clear_ball()
		return
	if source == "마우스":
		ball_marker.show_at(point)  # 진짜 공은 매트 위에 있으니 마우스일 때만 그려요
	var card := deck.card_at(point)
	var hit := card != null and not card.is_face_up
	var mm := tracker_client.mapping.pixel_to_mm(point)
	_view().finish_ball(mm, hit, tracker_client.mapping.pixel_to_mm(card.position) if hit else mm)
	_note_stop_result("빈 곳" if card == null else ("이미 뒤집힌 패" if card.is_face_up else card.card_name))
	if not hit:
		_show_miss_info(point, source)
		_miss("빈 곳이에요!" if card == null else "이미 뒤집힌 패예요!")
		return
	input_source.accepting = false  # 뒤집고 좌악~ 연출이 끝날 때까지 다음 공을 받지 않아요
	_revealing = true
	sounds.play("flip")
	card.flip()


## 공이 매트 밖으로 나갔을 때 (golf_traker 의 RESULT LOST)
func _on_ball_lost(_source: String) -> void:
	ball_trail.clear()
	_view().clear_ball()
	if game.is_finished or start_menu.visible or deck.is_dealing:
		return
	_show_lost_info()
	_miss("매트 밖으로 나갔어요!")


func _toggle_corner_marks() -> void:
	var on := mat_view.toggle_corner_marks()
	info_label.text = ("매트에 모서리 표시를 켰어요.\n볼트래커 매트 맞추기에서 이 4개 점을 순서대로 찍으세요 (K: 끄기)"
		if on else "모서리 표시를 껐어요")


## 공 궤적, 멈춘 자리 십자, 마우스 공 표시를 모두 지워요.
func _clear_ball_marks() -> void:
	ball_trail.clear()
	portrait_view.clear_ball()
	effects.seats.view.clear_ball()
	mat_view.clear_stop()
	ball_marker.visible = false


## 빗나갔어요: 멀리건이 있으면 저절로 하나 쓰고 다시 쳐요. 없으면 이 사람의 이번 홀은 끝나요.
func _miss(what: String) -> void:
	var who: String = game.current_player()["name"]
	var who_char: String = game.current_player().get("character", "")
	var count := int(game.current_player()["misses"]) + 1  # 이 사람의 몇 번째 낙장인지
	_revealing = true  # 차례 카드가 바로 넘어가지 않게 잠깐 붙잡아요
	var result := game.on_miss()
	_revealing = false
	var after := "%s, 이번 홀은 끝났어요" % who if result["forfeit"] else "멀리건 1번 쓰고 다시 쳐요!"
	info_label.text = "낙장 %d번째! %s\n%s" % [count, what, after]
	_refresh()
	effects.tier_miss(what.trim_suffix("이에요!").trim_suffix("예요!").trim_suffix("로 나갔어요!"), after)  # 소리도 여기서 나요
	announcer.stop()
	var spoke := _say_ai("miss_%d" % count, who_char, "", 0.6)
	if not spoke:
		announcer.say("낙장 %s예요! %s" % [Korean.nth(count), after])
	if not result["forfeit"]:
		return
	# 차례가 끝났어요: 낙장 멘트를 다 듣고 다음 사람이나 홀 결과로 넘어가요
	var flow := _flow_id
	input_source.accepting = false
	if spoke:
		await voice_bank.line_finished
	else:
		await get_tree().create_timer(1.5).timeout
	if flow != _flow_id:
		return
	_remove_taken_cards()
	if game.is_finished:
		_hole_over()
		return
	input_source.accepting = true
	_show_turn()
	_speak_turn(0.3)


# ---------- 멀리건 버튼 ----------

## 첫 번째 패를 가져간 다음, 두 번째 공을 치기 전에만 쓸 수 있어요.
func _can_mulligan() -> bool:
	return (_match_active and input_source.accepting and not input_source.blocked and not calibration.active
		and not ball_trail.rolling and game.can_undo())


func _use_mulligan() -> void:
	if not _can_mulligan():
		return
	var card := game.undo_card()
	card.return_to_mat()
	tracker_client.note("멀리건 사용: %s 돌려놓음 · 남은 %d번" % [card.card_name, game.mulligan_left()])
	_clear_ball_marks()
	info_label.text = "멀리건! 공을 가져와서 다시 쳐 주세요"
	_refresh()


## golf_traker 가 보내는 안내 (공 준비됨, 굴러가는 중 …)
func _on_notice(text: String) -> void:
	if game.is_finished or start_menu.visible or calibration.active:
		return
	info_label.text = text


## 볼트래커 연결 상태는 F2 설정에서만 봐요.
func _on_tracker_connection_changed(connected: bool, text: String) -> void:
	_tracker_text = text
	_update_tracker_label()
	control_window.set_link(connected, text)  # 터치 화면 맨 아래에도 연결 상태


## 공이 멈춘 자리를 K 로 맞추기를 확인할 때 매트에 흰 십자로, F2 설정에 mm 숫자로 보여줘요.
## 흰 십자가 진짜 공 위에 안 그려지면 → C 키로 매트를 다시 맞춰야 해요.
func _on_stop_seen(point: Vector2, mm: Vector2, accepted: bool) -> void:
	if calibration.active:
		calibration.add_ball_stop(mm)  # 공 맞추기 점 하나 더
	var mm_text := "" if mm.x < 0 else "%d, %d mm" % [roundi(mm.x), roundi(mm.y)]
	mat_view.show_stop(point, mm_text)
	_stop_line = "마지막 멈춤: " + (mm_text if mm_text != "" else "마우스")
	if not accepted:
		ball_trail.clear()  # 공을 안 받을 때 친 것도 길은 남기지 않아요
		_view().clear_ball()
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
	_miss_info.text = text.replace("\n", " · ")  # 무대 맨 아래에 한 줄로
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
	input_source.blocked = true  # 맞추는 동안 친 공은 게임에 안 세요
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
	input_source.blocked = _guide_open()
	if start_menu.visible:
		_place_buttons()
	info_label.text = "매트 좌표를 저장했어요" + _hole_warning()
	if tracker_client.mapping.shared_saved:
		mat_view.show_notice("모든 게임에 같이 저장했어요")
		info_label.text = "매트 좌표를 모든 게임에 같이 저장했어요" + _hole_warning()


# ---------- 패를 가져갔을 때 ----------

## 1번 매트에서 카드가 다 뒤집히면 → 정면에서 좌악~
func _on_card_flipped(card: Card) -> void:
	if not _match_active or game.is_finished:
		return
	var player := game.current_player()
	# 매트(프로젝터)에는 글자를 넣지 않아요. 누구 패인지는 정면의 선수 카드에서 보여요.
	ball_marker.visible = false
	mat_view.clear_stop()
	var first_card: bool = int(player["slots"]) == 0
	info_label.text = "%s %s 가져갔어요!" % [Korean.i_ga(player["name"]), Korean.eul_reul(card.card_name)]
	if not _say_ai("pick", player.get("character", ""), "", 0.65):  # 좌악~ 이나 "탁!" 소리가 끝난 뒤에
		announcer.say_now("%s, %s!" % [player["name"], card.card_name])
	if first_card:
		info_label.text += "\n한 장 더 쳐 주세요!"
	reveal_spot.reveal(card, player["name"], player.get("character", ""))
	if not Fx.on():
		sounds.play("slide")  # 연출을 끄면 손 없이 미끄러져요. 손이 있을 때는 slap_soon 에서 "탁!"
	_turn_voice_deferred = true  # 다음 차례 멘트는 좌악~ 과 연출이 끝난 뒤에
	var taker := game.current_index
	game.give_card(card)  # 여기서 다음 사람 차례로 넘어가요
	if player["cards"].size() >= GameManager.CARDS_PER_PLAYER:
		_fx_hand = game.hand_of(taker)
		_fx_cards = player["cards"].duplicate()
		_fx_who = player
		_fx_hand_name = str(_fx_hand.get("name", ""))
	_refresh()
	effects.header.react("happy")


## 손이 패를 바닥에 딱! 내리친 순간
func _on_slapped() -> void:
	effects.shake(9.0)


## 가져간 패는 매트에서 사라지게 해요. (그 자리에 공이 멈추면 "빈 곳")
func _remove_taken_cards() -> void:
	for player in game.players:
		for card in player["cards"]:
			card.remove_from_mat()


func _on_reveal_finished() -> void:
	var flow := _flow_id
	await get_tree().create_timer(REVEAL_HOLD_SECONDS).timeout  # 무슨 패인지 볼 시간
	if flow != _flow_id:
		return
	# "이 패 가져갈게요" 멘트가 아직 나오는 중이면 끝날 때까지 기다려요 (연출 소리와 겹치지 않게)
	if voice_bank.is_busy():
		await voice_bank.line_finished
		if flow != _flow_id:
			return
	reveal_spot.clear()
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


## 족보 이름이 화면에 나오는 순간: 이름도 같이 말해요. (예전에는 연출이 다 끝난 뒤에 말해서 늦었어요)
func _on_hand_named() -> void:
	if _previewing:
		_say_ai("jokbo", _preview_char, _preview_name)
	else:
		_say_ai("jokbo", _fx_who.get("character", ""), _fx_hand_name)


func _on_hand_fx_finished() -> void:
	if _previewing:
		# F 키 미리 보기였어요: 게임 흐름은 건드리지 않아요
		_previewing = false
		input_source.accepting = _preview_prev_accepting
		return
	# 족보 멘트가 아직 나오는 중이면 끝난 다음에 다음 순서로 가요
	var flow := _flow_id
	if voice_bank.is_busy():
		await voice_bank.line_finished
		if flow != _flow_id:
			return
	_after_reveal()


func _after_reveal() -> void:
	_revealing = false
	_remove_taken_cards()
	if not game.is_finished:
		input_source.accepting = true
		sounds.play("turn")  # 좌악~ 이 끝나면 다음 차례 "띵"
		if _shown != game.current_index:
			_show_turn()
		_speak_deferred_turn()
		return
	_turn_voice_deferred = false
	_hole_over()


# ---------- 홀이 끝났을 때 ----------

## 한 홀(섯다 한 판)이 끝난 뒤의 흐름이에요:
##   홀 결과 5초 (다음 버튼이나 Enter 로 바로) → 다음 홀, 마지막 홀이면 우승 화면
##   비겨서 "다시 해요" 가 나오면 점수 없이 같은 홀을 다시 해요.
func _hole_over() -> void:
	if _hole_ending:
		return
	_hole_ending = true
	var flow := _flow_id
	_refresh()
	mat_view.set_turn_color(Color.BLACK)
	await get_tree().create_timer(0.6).timeout
	if flow != _flow_id or not game.is_finished:
		return  # 그 사이에 R, 그만두기를 눌렀어요
	if _ending_sound != "":
		sounds.play(_ending_sound)  # 승리 팡파레!
		_ending_sound = ""
	if not _ending_voice.is_empty():
		_say_ai(_ending_voice["when"], _ending_voice["char"], "", 0.9)  # 팡파레가 끝난 뒤에
		_ending_voice = {}
	if game.last_result.get("redeal", false):
		effects.tier_small("다시 해요!", _hole_reason)
		await get_tree().create_timer(2.5).timeout
		if flow == _flow_id:
			new_round(tournament.first_player())  # 같은 홀을 다시
		return
	_card_left = HOLE_CARD_SECONDS
	_update_hole_note()
	effects.hole_win(_hole_card())


## 홀 결과 표 (칸에는 그 홀에서 얻은 점수, 이긴 홀은 금색 동그라미)
func _hole_card() -> Dictionary:
	var winners: Array = game.last_result.get("winners", [])
	var players := []
	for p in game.players.size():
		var cells := []
		var wins := []
		for h in tournament.hole:
			var point: int = tournament.points[p][h]
			cells.append(str(point) if point >= 0 else "")
			if point > 0:
				wins.append(h)
		players.append({"name": game.players[p]["name"], "face": _character_of(p),
			"color": Characters.color_of(_character_of(p)), "cells": cells, "wins": wins,
			"winner": p in winners, "tied": winners.size() > 1 and p in winners, "score": str(tournament.total_of(p))})
	return {"title": _hole_summary, "holes": tournament.holes_total, "score_title": "WIN", "players": players}


func _update_hole_note() -> void:
	var tail := "우승 발표까지" if tournament.is_last_hole() else "다음 홀까지"
	_hole_note.text = ("" if _hole_reason == "" else _hole_reason + "\n") + "%s %d초" % [tail, ceili(_card_left)]
	_hole_note.visible = _card_left > 0.0


## 홀 결과를 다 봤어요 (시간이 됐거나 다음 버튼, Enter) → 다음 홀 / 우승 화면
func _finish_hole_card() -> void:
	if effects.cards.mode != "card":
		return
	_card_left = 0.0
	_update_hole_note()
	effects.cards.hide_now()
	if tournament.advance():
		new_round(tournament.first_player())  # 지난 홀 1등부터 (아너)
	else:
		_celebrate_final()


## 라운드 최종 우승 축하
func _celebrate_final() -> void:
	var best_players := tournament.final_winners()
	var solo := game.players.size() == 1
	var winners := []
	var lines := []
	for p in game.players.size():
		lines.append("%s %d WIN" % [game.players[p]["name"], tournament.total_of(p)])
		if p in best_players:
			winners.append({"name": game.players[p]["name"], "face": _character_of(p),
				"color": Characters.color_of(_character_of(p)), "win": tournament.total_of(p)})
	_match_over = true
	input_source.accepting = false
	sounds.play("win")
	effects.champion({"subtitle": "%s · %d홀" % [deck.level_name(), tournament.holes_total],
		"title": "끝까지 했어요!" if solo else "", "tie": winners.size() > 1, "winners": winners, "lines": lines})
	if not _say_ai("final_win", winners[0].face if winners.size() == 1 else "", "", 1.9):  # 팡파레가 끝난 뒤에
		announcer.say("%s 우승! 축하합니다!" % ", ".join(winners.map(func(w): return w.name)))


## 잘못 눌러도 경기가 안 사라지게 3초 안에 두 번 눌러야 해요. 우승 화면에서는 한 번이면 돼요.
func _quit_match() -> void:
	if start_menu.visible:
		return
	if _match_over or Time.get_ticks_msec() < _quit_until:
		show_start_menu()
	else:
		_ask_again(QUIT_AGAIN)


## 런처에서 켰을 때 처음 메뉴에서 Q 를 3초 안에 두 번 누르면 다른 게임을 고르러 가요.
func _quit_by_key() -> void:
	if Time.get_ticks_msec() < _quit_until:
		start_menu.home_button.pressed.emit()
	else:
		_ask_again(HOME_AGAIN)


func _ask_again(text: String) -> void:
	_quit_until = Time.get_ticks_msec() + 3000
	_quit_notice.text = text
	_quit_notice.show()


# ---------- 규칙 보기와 족보 보기 ----------

## 규칙이나 족보 창이 열려 있는지 (정면 또는 터치 창)
func _guide_open() -> bool:
	return guide.is_open or guide_touch.is_open or rules.is_open or touch_rules.is_open


func _can_open_guide() -> bool:
	return not (_guide_open() or calibration.active or settings_menu.visible or _match_over)


## J 키 / "규칙 보기" 버튼. 열려 있는 동안은 공을 받지 않아요 (닫으면 이어서).
func _open_rules() -> void:
	if not _can_open_guide():
		return
	input_source.blocked = true
	_miss_info.hide()
	var choice := start_menu.choice() if start_menu.visible else _choice
	for window_guide in ([rules, touch_rules] if _control_on else [rules]):
		window_guide.open("섯다 규칙", rules_lines(choice), _draw_rules_picture)


## 규칙 글. 숫자는 처음 메뉴에서 고른 값을 읽어요.
static func rules_lines(choice: Dictionary) -> Array[String]:
	var open_view: bool = choice.get("card_view", 0) == 1
	var seconds := roundi(clampf(float(SettingsStore.get_value("deck", "show_seconds", 3.0)), 1.0, 10.0))
	var lines: Array[String] = ["패가 계속 보여요. 갖고 싶은 패를 골라서 쳐요!" if open_view
			else "패를 %d초 동안 보여 줘요. 자리를 잘 기억해요!" % seconds,
		"%s 패 위에 공을 세우면 그 패는 내 거예요." % ("남은" if open_view else "엎어진"),
		"한 홀에 패 2장을 모아서 족보를 만들어요."]
	if choice.mulligans > 0:
		lines.append("멀리건은 한 홀에 %d번! 빗나가면 저절로 1번 쓰고 다시 쳐요." % choice.mulligans)
		lines.append("첫 패가 마음에 안 들면 [멀리건 쓰기]로 돌려놓아요. 두 번째 패는 안 돼요.")
		lines.append("멀리건이 없을 때 빗나가면 이번 홀은 끝이에요.")
	else:
		lines.append("공이 빗나가면 이번 홀은 끝이에요.")
	if choice.count > 1:
		lines.append("족보가 가장 센 사람이 +1 WIN. 비기면 모두 +1 WIN.")
		lines.append("%d홀 뒤 WIN이 가장 많으면 우승!" % choice.holes)
	else:
		lines.append("혼자 하면 패 2장을 모을 때마다 +1 WIN. %d홀에 도전!" % choice.holes)
	return lines


## 규칙 창의 그림: 센 족보 세 가지
func _draw_rules_picture(canvas: CanvasItem, box: Rect2) -> void:
	var samples := [["삼팔광땡", "03_1", "08_1"], ["장땡", "10_1", "10_2"], ["갑오", "04_2", "05_1"]]
	var stacked := box.size.y > box.size.x  # 좁고 길면 위아래로, 넓으면 옆으로
	var cell := box.size / (Vector2(1, 3) if stacked else Vector2(3, 1))
	var size := Card.CARD_SIZE * minf((cell.y - 74.0) / Card.CARD_SIZE.y, (cell.x - 34.0) / (Card.CARD_SIZE.x * 2.0))
	for i in samples.size():
		var at := box.position + (Vector2(0, cell.y * i) if stacked else Vector2(cell.x * i, 0))
		for k in 2:
			Card.draw_picture(canvas, Rect2(at.x + cell.x / 2.0 + (k - 1) * (size.x + 10.0) + 5.0, at.y + 4.0, size.x, size.y),
				CardData.IMAGE_DIR + samples[i][k + 1] + ".png")
		canvas.draw_string(ThemeDB.fallback_font, Vector2(at.x, at.y + size.y + 50.0), samples[i][0],
			HORIZONTAL_ALIGNMENT_CENTER, cell.x, 42, Color("ffda73"))


## G 키 / "족보 보기" 버튼
func _open_guide() -> void:
	if not _can_open_guide():
		return
	input_source.blocked = true
	for window_guide in ([guide, guide_touch] if _control_on else [guide]):
		window_guide.open(game.rules)


func _close_guide(with_sound := true) -> void:
	if not _guide_open():
		return
	for window_guide in [guide, guide_touch, rules, touch_rules]:
		window_guide.close()
	input_source.blocked = calibration.active
	if with_sound:
		sounds.play("cancel")


## F 키: 족보 공개 연출을 등급별로 미리 봐요. (끗 → 좋은 끗 → 땡 → 광땡 순서로 돌아가며)
func _preview_hand_fx() -> void:
	# 게임이 진행 중일 때(공을 받는 중이 아닐 때)는 흐름이 꼬이지 않게 미리 보기를 하지 않아요
	if start_menu.visible or hand_fx.playing or effects.cards.mode != "" or _guide_open() or calibration.active or not input_source.accepting:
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


# ---------- 차례와 멘트 ----------

func _on_turn_changed(_player: Dictionary) -> void:
	if not _revealing:
		_show_turn()
	if _turn_voice_deferred and voice_bank.is_active():
		return  # 효과음, 연출이 끝난 뒤에 말해요 (_speak_deferred_turn)
	if not _revealing:
		_speak_turn(0.5)


## 정면의 "지금 차례"를 진짜 차례로 바꿔요. 매트에는 그 친구의 색만 아주 살짝 깔아요.
func _show_turn() -> void:
	_shown = game.current_index
	effects.turn_start(_turn_info())
	mat_view.set_turn_color(Characters.color_of(_character_of(_shown)))


## 글자와 점수만 새로 고쳐요.
func _refresh() -> void:
	effects.header.update_info(_turn_info())


## 정면 화면에 보여 줄 값 (칸 이름은 SeatBoard 와 TurnHeader 설명을 봐요)
func _turn_info() -> Dictionary:
	if game.players.is_empty() or not _match_active:
		return {"seats": [{"name": "펭귄", "face": "penguin", "color": Characters.color_of("penguin"), "win": 0, "cells": []}],
			"active": -1, "holes": 9, "hole": -1, "sub": "섯다", "rows": []}
	var seats := []
	var rows := []
	for p in game.players.size():
		var color := Characters.color_of(_character_of(p))
		var wins := tournament.total_of(p)
		seats.append({"name": game.players[p]["name"], "face": _character_of(p), "color": color, "win": wins, "cells": _seat_cells(p)})
		rows.append({"name": game.players[p]["name"], "color": color, "text": "%d WIN" % wins})
	var now: Dictionary = game.players[_shown]
	var cards: Array = now["cards"]
	return {"seats": seats, "rows": rows, "holes": tournament.holes_total, "hole": tournament.hole - 1,
		"active": -1 if _hole_ending else _shown, "mulligan_total": game.mulligans.total, "mulligan_left": game.mulligans.left(_shown),
		"turn_score": "%d월" % cards[-1].month if not cards.is_empty() else "",
		"name": now["name"], "face": now["character"], "color": seats[_shown].color,
		"sub": "%d번 홀 / %d홀 · %s" % [tournament.hole, tournament.holes_total, deck.level_name()],
		"cell_count": GameManager.CARDS_PER_PLAYER, "cells": cards.map(func(card): return "%d월" % card.month),
		"hint": "%s 패 · 멀리건 %d번" % ["첫 번째" if int(now["slots"]) == 0 else "두 번째", game.mulligans.left(_shown)]}


## 한 사람이 지금 가진 패의 그림 파일들
func _card_pictures(player: int) -> Array:
	return game.players[player]["cards"].map(func(card): return card.image_path)


## 선수 카드의 홀 칸: 그 홀에 가져간 패 그림 (이긴 홀은 금색 테두리)
func _seat_cells(player: int) -> Array:
	var cells := []
	for h in tournament.hole:
		if tournament.points[player][h] != Tournament.UNPLAYED and (h < tournament.hole - 1 or _hole_ending):
			cells.append([{"cards": tournament.cards[player][h], "won": tournament.points[player][h] > 0}])
		else:
			var pictures := _card_pictures(player)
			cells.append([] if pictures.is_empty() else [{"cards": pictures, "won": false}])
	return cells


## SeatBoard 의 홀 칸 하나를 섯다답게 그려요: 가져간 패 그림. 이긴 홀은 금색으로 빛나고, 패가 없으면 "-".
func _draw_seat_cell(canvas: CanvasItem, area: Rect2, values: Array) -> bool:
	var cell: Dictionary = values[0]
	var count: int = cell.cards.size()
	if count == 0:
		canvas.draw_string(ThemeDB.fallback_font, Vector2(area.position.x, area.get_center().y + 14.0), "-",
			HORIZONTAL_ALIGNMENT_CENTER, area.size.x, 40, Color(0.8, 0.86, 0.94))
		return true
	if cell.won:
		canvas.draw_rect(area.grow(-3.0), Color(1.0, 0.82, 0.2, 0.3))
		canvas.draw_rect(area.grow(-3.0), Color.GOLD, false, 4.0)
	var size := Card.CARD_SIZE * minf((area.size.y - 12.0) / Card.CARD_SIZE.y, (area.size.x - 18.0) / (Card.CARD_SIZE.x * 2.0))
	for i in count:
		Card.draw_picture(canvas, Rect2(area.get_center().x + (i - 1) * (size.x + 4.0) + 2.0,
			area.get_center().y - size.y / 2.0, size.x, size.y), cell.cards[i])
	return true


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


func _on_round_finished(_players: Array) -> void:
	var result := game.last_result
	_hole_reason = ""
	var speech := ""
	if result["redeal"]:
		_ending_sound = "draw"
		var reason: String = result["reason"]
		_hole_reason = ("%s 다시 해요" % reason if reason.ends_with("서")
			else "%s 나와서 다시 해요" % Korean.i_ga(reason))
		speech = "다시 해요."
		_ending_voice = {"when": "redeal", "char": _character_of(tournament.first_player())}
	else:
		# 이긴 사람 +1점 (비기면 비긴 사람 모두 +1점). 점수 장부에 적어요.
		var winners: Array = result["winners"]
		var names := winners.map(func(i): return game.players[i]["name"])
		var hands := []
		for i in game.players.size():
			hands.append(result["results"][i]["name"] if game.players[i]["cards"].size() >= GameManager.CARDS_PER_PLAYER else "-")
		tournament.record_hole(winners, hands, range(game.players.size()).map(_card_pictures))
		var best: String = result["results"][winners[0]]["name"]
		_ending_sound = "win"
		if game.players.size() == 1:
			_hole_summary = "%d홀 · 내 족보: %s" % [tournament.hole, best]
			speech = "내 족보는 %s." % best
		elif winners.size() == 1:
			_hole_reason = HandEvaluator.explain(result, _player_names())
			_hole_summary = "%d홀 · %s 승리! %s" % [tournament.hole, names[0], best]
			speech = "%s 이겼어요. %s." % [Korean.i_ga(names[0]), best]
		else:
			_hole_reason = HandEvaluator.explain(result, _player_names())
			_hole_summary = "%d홀 · 비겼어요! %s" % [tournament.hole, best]
			speech = "비겼어요. %s." % ", ".join(names)
		_ending_voice = {"when": "draw" if winners.size() > 1 else "hole_win", "char": _character_of(winners[0])}
	# AI 음성 멘트가 있으면 그걸 홀 결과 소리 다음에 들려주고(_hole_over), 없으면 예전 음성 안내
	if not (voice_bank.is_active() and voice_bank.has_line(_ending_voice["when"], _ending_voice["char"])):
		_ending_voice = {}
		announcer.say(speech)


# ---------- 화면 배치 ----------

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
		deck.set_level(start_menu.level)  # F2 에서 바꾼 크기를 매트에 바로 보여 줘요
	if deck.boost_note() != "":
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


## 정면 화면 배치: 가로(1920×1080) 또는 세로(1080×1920). rotation 이 0 이 아니면 90° 돌려요.
func _apply_layout(portrait: bool, rotation: int = 0) -> void:
	_portrait = portrait
	_screen = Vector2(1080, 1920) if portrait else Vector2(1920, 1080)
	var turn := Transform2D.IDENTITY
	if rotation == 0:
		get_window().content_scale_size = Vector2i(_screen)
	else:
		get_window().content_scale_size = Vector2i(int(_screen.y), int(_screen.x))
		turn = Transform2D(PI / 2, Vector2(_screen.y, 0)) if rotation > 0 else Transform2D(-PI / 2, Vector2(0, _screen.x))
	get_window().canvas_transform = turn
	for layer in [rules, guide, hand_fx, _reveal_layer] + ([] if _control_on else [settings_menu, touch_layer, start_menu]):
		layer.transform = turn
	rules.fit_screen(_screen)
	guide.fit_screen(_screen)
	hand_fx.fit_screen(_screen, _screen / 2.0)
	effects.seats.stage = SeatBoard.STAGE
	effects.seats.stage.end.y = 1064  # 경기 중에는 정면에 버튼이 없어서 아래 끝까지 써요
	if display.show_info:
		effects.seats.stage.end.y -= 72  # 연결 상태와 키 설명 두 줄
	portrait_view.visible = portrait
	portrait_view.position = PORTRAIT_STAGE.position
	portrait_view.size = PORTRAIT_STAGE.size
	reveal_spot.show_who = portrait
	reveal_spot.position = PORTRAIT_STAGE.get_center() if portrait else Vector2(_screen.x / 2.0, 500)
	effects.apply_layout(_screen, turn, PORTRAIT_STAGE if portrait else effects.seats.center())
	if portrait:
		effects.header.fit(Rect2(40, 140, 1000, 700))
	_miss_info.position = Vector2(50, 1518) if portrait else Vector2(640, 1062)
	_miss_info.add_theme_font_size_override("font_size", 16 if portrait else 12)
	if not _control_on:
		settings_menu.fit_screen(_screen)
	_place_buttons()


## 제목과 안내 글 자리. 무대 자리가 정해지면 ShowEffects 가 불러요.
func _place_stage(stage: Rect2) -> void:
	var width := 460.0 if _portrait else SeatBoard.CARD_WIDTH  # 가로는 아래 선수 카드의 가운데에 맞춰요
	var size := mini(64, SeatBoard.fit_text(ThemeDB.fallback_font, title_en_label.text, width, 64))
	for title in [title_label, title_en_label]:
		title.add_theme_font_size_override("font_size", size)
		_place(title, Rect2(40.0 if title == title_label else _screen.x - 40.0 - width, 30 if _portrait else 6, width, 100))
	info_label.add_theme_font_size_override("font_size", 34 if _portrait else 26)
	_place(info_label, Rect2(40, 1545, 1000, 100) if _portrait else NOTICE_AREA)
	_place(_quit_notice, Rect2(40, 1545, 1000, 100) if _portrait else NOTICE_AREA)
	_place(_hole_note, Rect2(40, _screen.y - (420 if _portrait else 150), _screen.x - 80, 110))
	_place(tracker_label, Rect2(20, 0, _screen.x - 40, 30) if _portrait else Rect2(40, 996, 1840, 40))
	_place(help_label, Rect2(20, 130, _screen.x - 40, 24) if _portrait else Rect2(40, 1038, 1840, 30))
	help_label.add_theme_font_size_override("font_size", 11 if _portrait else 20)
	tracker_label.visible = display.show_info
	help_label.visible = display.show_info
	backdrop.set_layout(_screen, stage)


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


## 3번 화면(터치)을 켜거나 꺼요. 켜면 처음 메뉴·설정 메뉴·버튼을 그 창으로 옮겨요.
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
	if on:
		for layer in [start_menu, settings_menu, touch_layer]:
			layer.transform = Transform2D.IDENTITY
		settings_menu.fit_screen(Vector2(ControlWindow.DESIGN_SIZE))


# ---------- 버튼 ----------

## 지금 보여 줄 버튼을 두 줄로 돌려줘요: [경기 버튼, 도움 버튼]
func _button_rows() -> Array:
	var play: Array[Button] = []
	var help: Array[Button] = []
	if not start_menu.visible:
		if effects.cards.mode == "card":
			play.append(next_button)
		if game.mulligans.total > 0 and not _match_over:
			play.append(mulligan_button)
		play.append_array([restart_button, quit_button])
	if not _match_over:
		help.append_array([rules_button, guide_button])
	help.append(settings_button)
	if home_button and _match_over:  # 처음 메뉴에는 메뉴가 만든 🏠 버튼이 있어요
		help.append(home_button)
	return [play, help]


## 가로 정면 화면은 경기 중에 버튼을 안 보여요. 터치 창이 있으면 거기서, 없으면 키보드로 눌러요.
func _front_buttons_hidden() -> bool:
	return not _control_on and not _portrait and not start_menu.visible and not _match_over


func _update_buttons() -> void:
	var rows := _button_rows()
	var hidden := _front_buttons_hidden()
	for button in [next_button, mulligan_button, restart_button, quit_button, rules_button, guide_button, settings_button, home_button]:
		if button:
			button.visible = not hidden and (button in rows[0] or button in rows[1])
	mulligan_button.disabled = not _can_mulligan()
	mulligan_button.text = ("↶  멀리건 쓰기\n남은 기회 %d번" if _control_on else "↶  멀리건 %d번") % game.mulligans.left(_shown)
	quit_button.text = "☰  처음 메뉴" if _match_over else "■  그만두기"


## 메뉴, 경기, 우승 화면마다 있는 버튼만 고르게 놓아요.
func _place_buttons() -> void:
	_update_buttons()
	_button_look = _look()
	var screen := Vector2(ControlWindow.DESIGN_SIZE) if _control_on else _screen
	start_menu.fit(screen, _control_on)
	# 터치 창은 위에 버튼과 제목이 있어서 맨 아래에, 정면은 맨 위에 놓아요
	_place(notice_label, Rect2(40, 1046, 1840, 30) if _control_on else Rect2(40, 0, screen.x - 80, 110 if _portrait else 40))
	var rows := _button_rows()
	if start_menu.visible and _control_on:  # 터치 메뉴: 오른쪽 위
		_place_button(guide_button, Rect2(1150, 14, 230, 100), 34)
		_place_button(rules_button, Rect2(1400, 14, 230, 100), 34)
		_place_button(settings_button, Rect2(1650, 14, 230, 100), 34)
	elif start_menu.visible and not _portrait:  # 정면 메뉴: 아래 양쪽 끝
		_place_button(guide_button, Rect2(40, 810, 290, 120), 34)
		_place_button(rules_button, Rect2(40, 950, 290, 120), 34)
		_place_button(settings_button, Rect2(1590, 950, 290, 120), 34)
	elif _control_on:  # 터치 모니터: 위에 경기 버튼, 아래에 도움 버튼
		_place_row(rows[0], Rect2(60, 430, 1800, 300), 40, 60)
		_place_row(rows[1], Rect2(60, 770, 1800, 220), 40, 60)
	elif _portrait:
		_place_row(rows[0], Rect2(40, 1650, 1000, 120), 16, 34)
		_place_row(rows[1], Rect2(40, 1785, 1000, 120), 16, 34)
	else:  # 가로 정면의 우승 화면: 한 줄
		_place_row(rows[0] + rows[1], Rect2(170, 950, 1580, 120), 20, 34)


func _look() -> Array:
	return [start_menu.visible, effects.cards.mode, _control_on, _match_over, game.mulligans.total > 0]


func _place_row(buttons: Array, area: Rect2, gap: float, size: int) -> void:
	if buttons.is_empty():
		return
	var width := (area.size.x - gap * (buttons.size() - 1)) / buttons.size()
	for i in buttons.size():
		_place_button(buttons[i], Rect2(area.position + Vector2((width + gap) * i, 0), Vector2(width, area.size.y)), size)


## 글자 크기를 먼저 정하고 자리를 잡아요. 순서가 바뀌면 버튼이 안 줄어서 옆 버튼을 덮어요.
func _place_button(button: Button, rect: Rect2, size: int) -> void:
	var font := button.get_theme_font("font")
	while size > 12 and font.get_multiline_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > rect.size.x - 24:
		size -= 1
	button.add_theme_font_size_override("font_size", size)
	_place(button, rect)


func _process(delta: float) -> void:
	if _quit_notice.visible and Time.get_ticks_msec() >= _quit_until:
		_quit_notice.hide()
	info_label.visible = not _quit_notice.visible  # 같은 자리라서 한 가지만
	_update_buttons()
	if _button_look != _look():
		_place_buttons()
	if _card_left > 0.0 and not (_guide_open() or calibration.active or settings_menu.visible):
		_card_left -= delta
		_update_hole_note()
		if _card_left <= 0.0:
			_finish_hole_card()
	if _control_on:
		control_window.status_label.text = _touch_text()


## 터치 창 위쪽 글: 누구 차례인지와 안내. 처음 메뉴에서는 비워요.
func _touch_text() -> String:
	if start_menu.visible:
		return ""
	if _quit_notice.visible:
		return _quit_notice.text
	if effects.cards.mode != "" or _hole_ending:
		return "우승을 축하해요!" if _match_over else _hole_summary
	return "%s 차례\n%s" % [game.players[_shown]["name"], info_label.text.get_slice("\n", 0)]
