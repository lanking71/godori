class_name HandFx
extends CanvasLayer
## 한 사람이 패 2장을 다 가졌을 때, 2번 모니터에 보여 주는 "족보 공개" 연출이에요.
## 족보 등급(HandEvaluator.Tier)에 따라 점점 화려해져요.
##
##   끗      : 카드 2장이 빙글 뒤집히며 커졌다가 "탁" + 반짝이 (1.3초)
##   좋은 끗 : + 카드 테두리 반짝임 + 색종이 대포와 폭죽 (2초)
##   땡      : + 화면 흔들기 + 금빛 번쩍임(셰이더) + 족보 글씨가 "쾅" + 벚꽃잎 (2.8초)
##   광땡    : + 어두워지며 스포트라이트 + 금색 빛줄기 + 불꽃놀이 + 금빛 비 + 글씨가 한 글자씩 천천히 (4.4초)
## 폭죽·색종이·꽃잎은 HandParty 가 만들어요. (F2 연출 세기를 따라요)
##
## 연출은 이 창(모니터)에만 나와요. 연출 중에는 main 이 다음 퍼팅을 받지 않아요.
## 쓰는 법: hand_fx.play(HandEvaluator.Tier.DDAENG, "육땡", [카드 정보 2개], "곰돌이", "bear_m")
##          카드 정보 = {"image": 그림 파일 경로, "name": "6월"}

## 연출이 끝났어요 (cancel 로 멈출 때는 알리지 않아요)
signal finished
## 족보 이름이 화면에 나오는 순간이에요. main 이 여기에 맞춰 족보 이름을 말해요.
signal named

const Tier = HandEvaluator.Tier
## 등급별 연출 길이 (초)
const TIER_TIME := {Tier.KKEUT: 1.3, Tier.GOOD: 2.0, Tier.DDAENG: 2.8, Tier.GWANG: 4.4}
## 등급별 효과음 (SoundBoard 이름)
const TIER_SOUND := {Tier.KKEUT: "hand_kkeut", Tier.GOOD: "hand_good",
		Tier.DDAENG: "hand_ddaeng", Tier.GWANG: "hand_gwang"}
## 등급별 카드 확대 배율
const TIER_SCALE := {Tier.KKEUT: 2.0, Tier.GOOD: 2.2, Tier.DDAENG: 2.4, Tier.GWANG: 2.7}
## 등급별 족보 글씨 크기
const TIER_FONT := {Tier.KKEUT: 96, Tier.GOOD: 116, Tier.DDAENG: 150, Tier.GWANG: 190}
const CARD_SIZE := Vector2(140, 220)
const GOLD := Color(1.0, 0.82, 0.3)
## 카드가 다 뒤집힌 순간 (초)
const FLIP_DONE := 0.62
## 광땡 글씨가 나오기 시작하는 때와 한 글자에 걸리는 시간 (초)
const LETTERS_FROM := 0.85
const LETTER_TIME := 0.3

## 번쩍이는 금빛 띠 (카드 위를 대각선으로 쓸고 지나가요)
const SHINE_SHADER := """
shader_type canvas_item;
render_mode blend_add;
uniform float progress = 0.0;
uniform vec4 shine_color : source_color = vec4(1.0, 0.85, 0.35, 1.0);
void fragment() {
	float d = UV.x + UV.y * 0.35;
	float x = d - (progress * 1.9 - 0.45);
	float band = smoothstep(0.22, 0.0, abs(x));
	COLOR = vec4(shine_color.rgb * band, band);
}
"""
## 스포트라이트: 카드 둘레만 밝고 나머지는 어두워요
const SPOT_SHADER := """
shader_type canvas_item;
uniform vec2 center = vec2(0.5, 0.5);
uniform float radius = 0.3;
uniform float softness = 0.2;
uniform float darkness = 0.88;
uniform float aspect = 0.5625;
void fragment() {
	vec2 p = UV - center;
	p.x *= aspect;
	float a = smoothstep(radius, radius + softness, length(p)) * darkness;
	COLOR = vec4(0.0, 0.0, 0.02, a);
}
"""

## 효과음 (main 이 넣어 줘요. 없으면 조용해요)
var sounds: SoundBoard
## 화면 흔들기에 같이 흔들 노드 (main). 없으면 연출 안의 것만 흔들려요.
var shake_target: Node2D
## 지금 연출 중인지
var playing := false

var SCREEN := Vector2(1080, 1920)
## 카드를 놓을 가운데 자리 (화면 좌표)
var _center := Vector2(540, 835)
var _root := Control.new()
var _stuff: Array[Node] = []  # 이번 연출에서 만든 것들 (끝나면 모두 치워요)
var _tweens: Array[Tween] = []
var _target_base := Vector2.ZERO
var _tier := Tier.KKEUT


func _ready() -> void:
	layer = 6
	visible = false
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)


## 화면 크기와 카드 놓을 자리를 알려 줘요. (가로 / 세로 화면 모두)
func fit_screen(screen: Vector2, center: Vector2) -> void:
	SCREEN = screen
	_center = center


## 연출을 시작해요. cards = [{"image":..., "name":...}, ...] (2장)
func play(tier: int, hand_name: String, cards: Array, who_name := "", who_character := "") -> void:
	_stop(false)
	_tier = tier
	playing = true
	visible = true
	if shake_target != null:
		_target_base = shake_target.position
	var total: float = TIER_TIME[tier]
	# 가로 화면처럼 낮은 화면에서는 카드를 줄여서 글씨까지 화면 안에 들어오게 해요
	var s: float = minf(TIER_SCALE[tier], SCREEN.y * 0.42 / CARD_SIZE.y)
	if sounds != null:
		sounds.play(TIER_SOUND[tier])

	# ---- 바탕: 어두움 / 스포트라이트 / 빛줄기 ----
	var dim: ColorRect = _add(ColorRect.new())
	dim.size = SCREEN
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if tier == Tier.GWANG:
		var mat := ShaderMaterial.new()
		mat.shader = Shader.new()
		mat.shader.code = SPOT_SHADER
		mat.set_shader_parameter("center", _center / SCREEN)
		mat.set_shader_parameter("aspect", SCREEN.x / SCREEN.y)
		mat.set_shader_parameter("radius", 500.0 / SCREEN.y)
		mat.set_shader_parameter("softness", 260.0 / SCREEN.y)
		dim.material = mat
		dim.color = Color.WHITE
	else:
		dim.color = Color(0, 0, 0, 0.6 if tier == Tier.DDAENG else 0.5)
	dim.modulate.a = 0.0
	_tween().tween_property(dim, "modulate:a", 1.0, 0.3)
	var rays: Node2D = null
	if tier == Tier.GWANG:
		rays = _add(Node2D.new())
		rays.position = _center
		rays.draw.connect(_draw_rays.bind(rays))
		rays.modulate.a = 0.0
		_tween().tween_property(rays, "modulate:a", 1.0, 0.8)
		_tween().set_loops().tween_property(rays, "rotation", TAU, 14.0).from(0.0)

	# ---- 축하 알갱이: 폭죽은 패 뒤, 색종이와 꽃잎은 패 앞 (글씨는 안 가려요) ----
	var hit := _hit_time(tier, hand_name)
	var party_back: HandParty = _add(HandParty.new(SCREEN, _center))
	party_back.play(tier, false, hit, total)

	# ---- 누구 패인지 (위쪽) ----
	var card_h := CARD_SIZE.y * s
	_add_who(who_name, who_character, _center.y - card_h / 2.0 - 120.0)

	# ---- 카드 2장 ----
	var gap := 30.0 * s
	var fx_cards: Array[Control] = []
	for i in range(mini(cards.size(), 2)):
		var card := _make_card(cards[i])
		var side := -1.0 if i == 0 else 1.0
		card.position = _center + Vector2(side * (CARD_SIZE.x * s + gap) / 2.0, 0.0) - CARD_SIZE / 2.0
		card.scale = Vector2.ONE * s * 0.5
		card.rotation = side * 0.35
		card.modulate.a = 0.0
		fx_cards.append(card)
		_flip_card(card, s, 0.06 * i)

	var party_front: HandParty = _add(HandParty.new(SCREEN, _center))
	party_front.play(tier, true, hit, total)

	# ---- 족보 글씨 ----
	var label := _make_name_label(hand_name, tier, _center.y + card_h / 2.0 + 24.0)
	_effects(tier, label, fx_cards, FLIP_DONE, hit)

	# ---- 이름을 말할 때 (목소리 파일 앞의 조용한 0.1초만큼 일찍) ----
	var name_tween := _tween()
	name_tween.tween_interval((LETTERS_FROM if tier == Tier.GWANG else hit) - 0.1)
	name_tween.tween_callback(named.emit)

	# ---- 끝 ----
	var end_tween := _tween()
	end_tween.tween_interval(total - 0.12)
	end_tween.tween_property(_root, "modulate:a", 0.0, 0.12)
	end_tween.tween_callback(func(): _stop(true))


## 연출을 멈추고 치워요. (R 키 등으로 끊을 때) finished 방송은 하지 않아요.
func cancel() -> void:
	if playing:
		_stop(false)


# ---------- 등급별 효과 ----------

## 족보 글씨가 "쾅" 나오는 순간 (초). 폭죽과 흔들기를 여기에 맞춰요.
static func _hit_time(tier: int, hand_name: String) -> float:
	match tier:
		Tier.GWANG:
			return LETTERS_FROM + LETTER_TIME * hand_name.length() + 0.3
		Tier.DDAENG:
			return FLIP_DONE + 0.22
	return FLIP_DONE


func _effects(tier: int, label: Label, fx_cards: Array[Control], t0: float, hit: float) -> void:
	match tier:
		Tier.KKEUT:
			_pop_label(label, t0 - 0.1, 0.12, 0.5)
		Tier.GOOD:
			_pop_label(label, t0 - 0.1, 0.15, 0.5)
			for card in fx_cards:
				_border_glow(card, t0 - 0.12)
				_sparkles(card.position + CARD_SIZE / 2.0, t0 - 0.1, 26, 1.0, 1.0)
		Tier.DDAENG:
			for card in fx_cards:
				_border_glow(card, t0 - 0.12)
				_shine(card, t0 - 0.05)
				_sparkles(card.position + CARD_SIZE / 2.0, t0, 40, 1.0, 1.0)
			_stamp(label, hit - 0.2, 3.2, 0.2)
			_shake_at(hit, 16.0, 0.4)
			_flash_at(hit, 0.55)
		Tier.GWANG:
			for card in fx_cards:
				_border_glow(card, t0 - 0.12)
				_shine(card, t0 + 0.2)
				_shine(card, t0 + 1.6)
			_sparkles(_center, t0 + 0.1, 70, 1.0, 1.0)
			# 글씨 슬로모션: 한 글자씩 천천히 → 마지막에 쾅
			var count := label.text.length()
			label.visible_characters = 0
			label.modulate.a = 1.0
			label.scale = Vector2.ONE
			var letters := _tween()
			letters.tween_interval(LETTERS_FROM)
			for k in range(count):
				letters.tween_callback(func(): label.visible_characters = k + 1)
				letters.tween_interval(LETTER_TIME)
			_stamp(label, hit - 0.3, 1.5, 0.3)
			_shake_at(hit, 24.0, 0.5)
			_flash_at(hit, 0.7)
			_sparkles(label.position + label.size / 2.0, hit, 80, 1.3, 1.0)


## 족보 글씨: 작게 시작해서 통 하고 나타나요
func _pop_label(label: Label, at: float, time: float, from_scale: float) -> void:
	label.modulate.a = 0.0
	label.scale = Vector2.ONE * from_scale
	var tween := _tween()
	tween.tween_interval(maxf(at, 0.0))
	tween.set_parallel(true)
	tween.tween_property(label, "modulate:a", 1.0, time)
	tween.tween_property(label, "scale", Vector2.ONE, time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## 족보 글씨: 크게 찍히는 "쾅"
func _stamp(label: Label, at: float, from_scale: float, time: float) -> void:
	label.modulate.a = 0.0 if _tier == Tier.DDAENG else 1.0
	label.scale = Vector2.ONE * from_scale
	var tween := _tween()
	tween.tween_interval(at)
	tween.set_parallel(true)
	tween.tween_property(label, "modulate:a", 1.0, 0.05)
	tween.tween_property(label, "scale", Vector2.ONE, time).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)


## 카드 테두리가 반짝반짝
func _border_glow(card: Control, at: float) -> void:
	var border: Panel = card.get_node("Border")
	var tween := _tween()
	tween.tween_interval(maxf(at, 0.0))
	for _i in range(3):
		tween.tween_property(border, "modulate:a", 1.0, 0.09)
		tween.tween_property(border, "modulate:a", 0.35, 0.09)
	tween.tween_property(border, "modulate:a", 1.0, 0.1)


## 금빛 띠가 카드 위를 쓱 지나가요 (셰이더)
func _shine(card: Control, at: float) -> void:
	var shine: ColorRect = card.get_node("Shine")
	var mat: ShaderMaterial = shine.material
	var tween := _tween()
	tween.tween_interval(maxf(at, 0.0))
	tween.tween_property(mat, "shader_parameter/progress", 1.0, 0.6).from(0.0)


## 화면 번쩍
func _flash_at(at: float, strength: float) -> void:
	var flash := _add(ColorRect.new())
	flash.size = SCREEN
	flash.color = Color(1.0, 0.9, 0.55)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.modulate.a = 0.0
	var tween := _tween()
	tween.tween_interval(at)
	tween.tween_property(flash, "modulate:a", strength, 0.04)
	tween.tween_property(flash, "modulate:a", 0.0, 0.32)


## 화면 흔들기: 연출 안의 것과 main 화면을 같이 흔들어요
func _shake_at(at: float, strength: float, time: float) -> void:
	var tween := _tween()
	tween.tween_interval(at)
	tween.tween_method(func(k: float):
		var amount := strength * (1.0 - k)
		var jitter := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * amount
		_root.position = jitter
		if shake_target != null:
			shake_target.position = _target_base + jitter, 0.0, 1.0, time)
	tween.tween_callback(_reset_shake)


func _reset_shake() -> void:
	_root.position = Vector2.ZERO
	if shake_target != null:
		shake_target.position = _target_base


## 작은 반짝이 (금색 알갱이가 사방으로 퍼져요)
func _sparkles(pos: Vector2, at: float, amount: int, speed: float, life: float) -> void:
	var tween := _tween()
	tween.tween_interval(maxf(at, 0.0))
	tween.tween_callback(func():
		var p := _particles(pos, amount, 0.9 * life, 90.0 * speed, 300.0 * speed, 4.0, 9.0,
			Color(1, 1, 0.85), GOLD, Vector2(0, 60))
		p.emitting = true)


## 알갱이 터뜨리기 (CPUParticles2D) 를 하나 만들어 돌려줘요. 한 번만 터져요.
func _particles(pos: Vector2, amount: int, lifetime: float, speed_min: float, speed_max: float,
		scale_min: float, scale_max: float, color_a: Color, color_b: Color, gravity: Vector2) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.position = pos
	p.one_shot = true
	p.emitting = false
	p.amount = amount
	p.lifetime = lifetime
	p.explosiveness = 1.0
	p.direction = Vector2(0, -1)
	p.spread = 180.0
	p.initial_velocity_min = speed_min
	p.initial_velocity_max = speed_max
	p.gravity = gravity
	p.scale_amount_min = scale_min
	p.scale_amount_max = scale_max
	p.angular_velocity_min = -300.0
	p.angular_velocity_max = 300.0
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([color_a, color_b, Color(color_b.r, color_b.g, color_b.b, 0.0)])
	ramp.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	p.color_ramp = ramp
	_root.add_child(p)
	_stuff.append(p)
	return p


# ---------- 카드 / 글씨 만들기 ----------

## 카드 한 장: 뒷면 + 앞면 그림 + 번쩍임 + 테두리
func _make_card(info: Dictionary) -> Control:
	var card := Control.new()
	card.size = CARD_SIZE
	card.pivot_offset = CARD_SIZE / 2.0
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(card)
	_stuff.append(card)

	var back := Panel.new()
	back.name = "Back"
	back.size = CARD_SIZE
	var back_style := StyleBoxFlat.new()
	back_style.bg_color = Color(0.08, 0.35, 0.2)
	back_style.border_color = Color(0.95, 0.9, 0.7)
	back_style.set_border_width_all(6)
	back_style.set_corner_radius_all(10)
	back.add_theme_stylebox_override("panel", back_style)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(back)

	var front := Control.new()
	front.name = "Front"
	front.size = CARD_SIZE
	front.visible = false
	front.clip_contents = true
	front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(front)
	var path: String = info.get("image", "")
	if path != "" and ResourceLoader.exists(path):
		var art := TextureRect.new()
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE  # 그림이 커도 카드 크기에 맞춰요 (그림보다 먼저 정해야 해요)
		art.stretch_mode = TextureRect.STRETCH_SCALE
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.texture = load(path)
		art.size = CARD_SIZE
		front.add_child(art)
	else:
		var paper := ColorRect.new()
		paper.color = Color(0.98, 0.95, 0.88)
		paper.size = CARD_SIZE
		front.add_child(paper)
		var text := Label.new()
		text.text = info.get("name", "")
		text.size = CARD_SIZE
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		text.add_theme_font_size_override("font_size", 28)
		text.add_theme_color_override("font_color", Color(0.6, 0.1, 0.1))
		front.add_child(text)
	Card.add_gwang_mark(front, path, Card.GWANG_SIZE_BIG)

	var shine := ColorRect.new()
	shine.name = "Shine"
	shine.size = CARD_SIZE
	shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = SHINE_SHADER
	mat.set_shader_parameter("progress", -1.0)
	shine.material = mat
	card.add_child(shine)

	var border := Panel.new()
	border.name = "Border"
	border.size = CARD_SIZE
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var border_style := StyleBoxFlat.new()
	border_style.bg_color = Color(0, 0, 0, 0)
	border_style.border_color = Color(1.0, 0.92, 0.45)
	border_style.set_border_width_all(7)
	border_style.set_corner_radius_all(10)
	border_style.draw_center = false  # 안쪽은 비워 둬요 (그림이 보이게)
	border.add_theme_stylebox_override("panel", border_style)
	border.modulate.a = 0.0
	card.add_child(border)
	# 테두리 바깥으로 번지는 후광 (그림자를 쓰면 안쪽까지 노랗게 덮여서 따로 만들어요)
	var halo := Panel.new()
	halo.position = Vector2(-10, -10)
	halo.size = CARD_SIZE + Vector2(20, 20)
	halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var halo_style := StyleBoxFlat.new()
	halo_style.draw_center = false
	halo_style.border_color = Color(1.0, 0.85, 0.3, 0.4)
	halo_style.set_border_width_all(10)
	halo_style.set_corner_radius_all(18)
	halo.add_theme_stylebox_override("panel", halo_style)
	border.add_child(halo)
	return card


## 빙글 뒤집히며 커졌다가 "탁" 제자리
func _flip_card(card: Control, s: float, delay: float) -> void:
	var front: Control = card.get_node("Front")
	var back: Control = card.get_node("Back")
	var tween := _tween()
	tween.tween_interval(delay)
	# 1) 뒷면인 채로 나타나요
	tween.set_parallel(true)
	tween.tween_property(card, "modulate:a", 1.0, 0.1)
	tween.tween_property(card, "scale", Vector2.ONE * s, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(card, "rotation", 0.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	# 2) 빙글: 옆으로 납작해졌다가 앞면으로
	tween.chain().tween_property(card, "scale:x", 0.0, 0.12).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(func():
		back.visible = false
		front.visible = true)
	# 3) 커졌다가
	tween.chain().tween_property(card, "scale:x", s * 1.3, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(card, "scale:y", s * 1.3, 0.14).set_ease(Tween.EASE_OUT)
	# 4) "탁" 제자리
	tween.chain().tween_property(card, "scale", Vector2.ONE * s, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _make_name_label(text: String, tier: int, y: float) -> Label:
	var label := _add(Label.new())
	label.text = text
	label.position = Vector2(0, y)
	label.size = Vector2(SCREEN.x, 220.0)
	label.pivot_offset = label.size / 2.0
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var color := Color.WHITE
	var outline := Color(0.1, 0.25, 0.15)
	match tier:
		Tier.GOOD:
			color = Color(0.85, 1.0, 0.9)
			outline = Color(0.0, 0.35, 0.3)
		Tier.DDAENG:
			color = GOLD
			outline = Color(0.45, 0.22, 0.0)
		Tier.GWANG:
			color = Color(1.0, 0.95, 0.5)
			outline = Color(0.65, 0.3, 0.0)
	label.add_theme_font_size_override("font_size", int(TIER_FONT[tier] * clampf(SCREEN.y / 1500.0, 0.6, 1.0)))
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("outline_size", 24 if tier >= Tier.DDAENG else 14)
	label.add_theme_color_override("font_outline_color", outline)
	label.modulate.a = 0.0
	return label


## 위쪽에 "얼굴 + 이름"
func _add_who(who_name: String, character_id: String, y: float) -> void:
	if who_name == "":
		return
	var box := _add(HBoxContainer.new())
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 16)
	box.position = Vector2(0, maxf(y, 20.0))
	box.size = Vector2(SCREEN.x, 100)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var texture := Characters.texture_of(character_id) if character_id != "" else null
	if texture != null:
		var face := TextureRect.new()
		face.texture = texture
		face.custom_minimum_size = Vector2(96, 96)
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		box.add_child(face)
	var name_label := Label.new()
	name_label.text = who_name
	name_label.add_theme_font_size_override("font_size", 64)
	name_label.add_theme_color_override("font_color", Color.WHITE)
	name_label.add_theme_constant_override("outline_size", 12)
	name_label.add_theme_color_override("font_outline_color", Color(0.1, 0.2, 0.12))
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	box.add_child(name_label)


## 금색 빛줄기 (광땡 때 카드 뒤에서 돌아요)
func _draw_rays(node: Node2D) -> void:
	for i in range(16):
		var a := TAU * i / 16.0
		var w := 0.09
		var points := PackedVector2Array([Vector2.ZERO,
			Vector2(cos(a - w), sin(a - w)) * 2400.0, Vector2(cos(a + w), sin(a + w)) * 2400.0])
		node.draw_colored_polygon(points, Color(1, 0.85, 0.35, 0.22 if i % 2 == 0 else 0.1))
	for r in [300.0, 230.0, 170.0]:
		node.draw_circle(Vector2.ZERO, r, Color(1, 0.85, 0.4, 0.08))


# ---------- 도우미 ----------

## 만든 것을 기억해 두고 (끝나면 치우려고) 연출 바탕에 붙여요.
func _add(node: Node) -> Node:
	_root.add_child(node)
	_stuff.append(node)
	return node


func _tween() -> Tween:
	var tween := create_tween()
	_tweens.append(tween)
	return tween


## 연출을 끝내고 다 치워요. announce = true 면 finished 방송도 해요.
func _stop(announce: bool) -> void:
	var was_playing := playing
	playing = false
	for tween in _tweens:
		if tween != null and tween.is_valid():
			tween.kill()
	_tweens.clear()
	_reset_shake()
	for node in _stuff:
		if is_instance_valid(node):
			node.queue_free()
	_stuff.clear()
	_root.modulate.a = 1.0
	visible = false
	if announce and was_playing:
		finished.emit()
