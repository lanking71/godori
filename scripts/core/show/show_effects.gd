class_name ShowEffects
extends Node
## 모니터 연출 한 묶음이에요: 차례 카드, 큰 글자, 폭죽, 스코어카드, 우승 화면, 화면 흔들기, 소리.
## 게임은 "이 일은 몇 등급" 만 정해서 tier_* 함수를 부르면 돼요. (그림은 F2 연출 세기가 끄기여도 소리는 나요)
##
##   등급        화면                                          소리                     캐릭터
##   tier_miss   "앗!" 배너(빨강 계열)                          miss                     head (고개 숙임)
##   tier_small  큰 글자 배너만                                 hit_small                -
##   tier_good   배너 + 화면 번쩍(테마 색)                      hit_good                 happy
##   tier_great  배너 + 햇살 + 번개/금빛 폭발 + 흔들림 + 폭죽   hit_great + cheer       happy
##   tier_legend 뒤 어둡게 + 햇살 + 폭죽 많이 + 꽃가루 + 번개   legend + cheer          happy 3초
##
## 붙이는 법 (main.gd 가 해 줘요):
##   effects.sounds = sounds ; effects.info_label = info_label ; effects.setup_nodes(self)
##   effects.apply_layout(screen, turn, stage)   ← 가로/세로가 바뀔 때마다

signal tier_played(tier: String)
signal layout_changed(stage: Rect2)

var sounds: SoundBoard
var voice_bank: VoiceBank  ## 있으면 캐릭터가 말하는 동안 효과음을 줄여요
var info_label: Label      ## 있으면 큰 글자가 떠 있는 동안 숨겨요
var seats := SeatBoard.new()
var _stage: Rect2
var header := TurnHeader.new()
var banner := BigBanner.new()
var particles := Particles.new()
var cards := ResultCards.new()
var live := LiveViewBase.new()
var _fx_layer := CanvasLayer.new()
var _screen := Vector2(1080, 1920)
var _base := Transform2D.IDENTITY  ## 모니터 화면 돌리기 (흔들림이 끝나면 여기로)
var _shake_tween: Tween
var _host: Node


func setup_nodes(host: Node) -> void:
	_host = host
	host.add_child(live)
	host.add_child(header)
	seats.header = header
	seats.visible = false
	host.add_child(seats)
	header.info_changed.connect(_fit_seats)
	host.add_child(banner)
	_fx_layer.layer = 8  # 글자 위에 폭죽이 보이게 나중에 넣어요
	_fx_layer.add_child(particles)
	host.add_child(_fx_layer)
	host.add_child(cards)
	host.add_child(self)
	header.count.chip_arrived.connect(func(i: int): _play("count", 1.0 + 0.18 * i))


## 화면 배치: screen = 1080×1920(세로) / 1920×1080(가로), turn = 90° 돌리기, stage = 무대(작은 경기장) 자리
func apply_layout(screen: Vector2, turn: Transform2D, stage: Rect2) -> void:
	_screen = screen
	_base = turn
	for layer in [header, seats, banner, _fx_layer, cards]:
		layer.transform = turn
	cards.fit(screen)
	header.fit(header_area(screen))
	_stage = stage
	_fit_seats(true)


func _fit_seats(force := false) -> void:
	if not _stage.has_area():
		return
	var enabled: bool = header.wide and not header.info.get("seats", []).is_empty()
	if not force and seats.visible == enabled:
		return
	seats.visible = enabled
	header.visible = not enabled
	var rect := seats.center() if enabled else _stage
	banner.fit(_screen)
	_place_banner()
	live.position = rect.position
	live.size = rect.size
	layout_changed.emit(rect)


## 결과가 나오는 순간의 목표 크기로 빈자리를 다시 재요.
func _place_banner() -> void:
	seats.fit_stage()
	if seats.view.visible:
		var area := seats.view.result_area()
		area.position += seats.view.position
		banner.set_area(area)
	elif seats.visible:
		var box := seats.center()
		banner.set_area(Rect2(box.position.x, box.end.y - 200, box.size.x, 190))
	else:
		banner.set_area(Rect2())


## 차례 카드 자리: 세로는 위쪽 아래로 길게, 가로는 왼쪽 카드 + 오른쪽 점수 줄
static func header_area(screen: Vector2) -> Rect2:
	return Rect2(40, 170, 1000, 870) if screen.y > screen.x else Rect2(40, 160, 1840, 480)


func clear() -> void:
	seats.view.clear_ball()
	banner.hide_now()
	particles.clear()
	cards.hide_now()
	live.cancel()
	header.count.stop()
	if _shake_tween:
		_shake_tween.kill()
		_shake_tween = null
		if _host != null and _host.is_inside_tree():
			_host.get_window().canvas_transform = _base


func _process(_delta: float) -> void:
	# 큰 글자가 떠 있는 동안은 안내 글을 잠깐 숨겨요 (겹치지 않게)
	if info_label != null:
		info_label.modulate.a = 0.0 if banner.visible else 1.0
	# 캐릭터가 말하는 동안 효과음을 줄여요
	if sounds != null and voice_bank != null:
		sounds.set_ducked(voice_bank.is_busy())


func _play(sound_name: String, pitch := 1.0) -> void:
	if sounds != null:
		sounds.play(sound_name, pitch)


# ---------- 차례 ----------

## 새 차례 (캐릭터가 쓱 들어와요). info 는 TurnHeader.show_turn 설명을 봐요.
func turn_start(info: Dictionary) -> void:
	banner.hide_now()
	particles.clear()
	cards.hide_now()
	header.show_turn(info)


# ---------- 사건 등급 5개 ----------

func tier_miss(text: String, sub := "") -> void:
	_play("miss")
	header.react("head")
	if Fx.on():
		_place_banner()
		banner.show_text(text, Color(1.0, 0.55, 0.45), sub, 170)
	tier_played.emit("miss")


func tier_small(text: String, sub := "") -> void:
	_play("hit_small")
	if Fx.on():
		_place_banner()
		banner.show_text(text, Color(1, 0.95, 0.6), sub, 240)
	tier_played.emit("small")


func tier_good(text: String, sub := "") -> void:
	_play("hit_good")
	header.react("happy")
	if Fx.on():
		particles.flash(_screen, ShowTheme.current.neon, 0.4)
		_place_banner()
		banner.show_text(text, ShowTheme.current.neon.lightened(0.45), sub, 200)
	tier_played.emit("good")


func tier_great(text: String, sub := "") -> void:
	_play("hit_great")
	_play("cheer")
	header.react("happy")
	if Fx.on():
		var amount := Fx.amount()
		var gold := ShowTheme.current.accent
		if randi() % 2 == 0:
			particles.lightning(_screen, maxi(1, int(3 * amount)))
		else:
			particles.burst(_screen / 2.0, int(60 * amount))
		for i in int(3 * amount):
			particles.firework(_random_spot(), 28, gold)
		_place_banner()
		banner.show_text(text, gold, sub, 220, false, true)
		_shake(15.0 * amount)
	tier_played.emit("great")


func tier_legend(text: String, sub := "") -> void:
	_play("legend")
	_play("cheer")
	header.react("happy", 3.0)
	if Fx.on():
		var amount := Fx.amount()
		for i in int(10 * amount):
			particles.firework(_random_spot(), 30)
		particles.confetti(_screen.x, int(120 * amount))
		particles.lightning(_screen, maxi(1, int(4 * amount)))
		_place_banner()
		banner.show_text(text, ShowTheme.current.accent, sub, 200, true, true)
		_shake(28.0 * amount)
	tier_played.emit("legend")


# ---------- 홀 끝 / 최종 ----------

## 홀 승자: hole_win 소리 + 스코어카드 (표 데이터는 ResultCards 설명을 봐요)
func hole_win(card: Dictionary) -> void:
	_play("hole_win")
	banner.hide_now()
	cards.show_card(card)
	tier_played.emit("hole_win")


## 최종 우승: champion 소리 + 우승 화면
func champion(data: Dictionary) -> void:
	_play("champion")
	banner.hide_now()
	if data.get("tie", false):
		particles.clear()
	cards.show_champion(data)
	tier_played.emit("champion")


## 화면 흔들기 (Fx 가 끄기면 안 흔들려요)
func shake(strength: float) -> void:
	_shake(strength * Fx.amount())


func _random_spot() -> Vector2:
	return Vector2(randf_range(0.12, 0.88) * _screen.x, randf_range(0.12, 0.75) * _screen.y)


func _shake(strength: float) -> void:
	if strength <= 0.0 or _host == null or not _host.is_inside_tree():
		return
	if _shake_tween:
		_shake_tween.kill()
	var window := _host.get_window()
	_shake_tween = create_tween()
	_shake_tween.tween_method(func(left: float):
		window.canvas_transform = _base.translated(Vector2(randf_range(-1, 1), randf_range(-1, 1)) * left),
		strength * 2.0, 0.0, 0.6)
	_shake_tween.tween_callback(func(): window.canvas_transform = _base)
