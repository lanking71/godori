class_name HandParty
extends Node2D
## 족보가 나왔을 때 터지는 축하 알갱이(파티클)예요. HandFx 가 불러요.
## 높은 족보일수록 더 많이, 더 오래 터져요.
##   끗 = 반짝이와 색종이 조금   좋은 끗 = 색종이 대포 + 폭죽 2발
##   땡 = 색종이 대포 두 번 + 폭죽 6발 + 벚꽃잎   광땡 = 폭죽 12발 + 색종이 세 번 + 벚꽃잎 + 금빛 비
## 두 장을 겹쳐 써요: 패 뒤(front = false)는 폭죽과 빛 고리, 패 앞(front = true)은 색종이와 꽃잎.
## F2 연출 세기: "화려하게"면 더 많이, "끄기"면 하나도 안 나와요. (Fx.amount)

const Tier = HandEvaluator.Tier
const PAPER := [Color("ff4d5e"), Color("ffd23f"), Color("4dd2ff"), Color("7dff6b"), Color("ff8ce6"), Color("ffffff")]
const FIRE := [Color("ffc940"), Color("ff5a5a"), Color("58c8ff"), Color("8dff70"), Color("ff7ad9"), Color("ffa040")]
const GOLD := Color(1.0, 0.82, 0.3)
const GRAVITY := 1100.0
## 폭죽 불씨가 바닥에서 올라가는 시간 (초)
const ROCKET_TIME := 0.4

var _screen := Vector2.ZERO
var _center := Vector2.ZERO
var _glow: Texture2D
var _paper: Texture2D
var _petal: Texture2D
var _add_light := CanvasItemMaterial.new()
## 퍼지는 빛 고리들: [자리, 정도(0~1), 크기, 색]
var _rings: Array = []


func _init(screen: Vector2, center: Vector2) -> void:
	_screen = screen
	_center = center
	_add_light.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow = _make_glow()
	_paper = _make_picture(Vector2i(16, 26), func(_p: Vector2): return 1.0)
	# 벚꽃잎: 위가 둥글고 아래가 뾰족한 잎, 위쪽 가운데가 살짝 파였어요
	_petal = _make_picture(Vector2i(40, 48), func(p: Vector2):
		var wide := 0.92 * sqrt(maxf(0.0, 1.0 - pow(absf(p.y + 0.15) / 1.0, 2.2))) * (1.0 - 0.45 * maxf(p.y, 0.0))
		var notch := p.y < -0.62 and absf(p.x) < (-0.62 - p.y) * 0.8
		return 0.0 if notch else clampf((wide - absf(p.x)) * 10.0, 0.0, 1.0))


## 터뜨려요. hit = 족보 글씨가 "쾅" 나오는 순간(초), total = 연출 전체 길이(초)
func play(tier: int, front: bool, hit: float, total: float) -> void:
	if Fx.amount() <= 0.0:
		return
	if front:
		_play_front(tier, hit, total)
	else:
		_play_back(tier, hit, total)


func _play_back(tier: int, hit: float, total: float) -> void:
	match tier:
		Tier.KKEUT:
			_ring_at(hit, _center, 420.0, Color(0.7, 0.95, 1.0))
			_at(hit, func(): _burst(_center, 70, 620.0, 0.9, [Color(0.75, 0.95, 1.0), Color.WHITE], 0.9))
		Tier.GOOD:
			_ring_at(hit, _center, 620.0, Color(0.5, 1.0, 0.8))
			_at(hit, func(): _burst(_center, 110, 800.0, 1.1, [Color(0.6, 1.0, 0.8), Color.WHITE, GOLD], 0.9))
			_fireworks(2, hit + 0.1, hit + 0.45)
		Tier.DDAENG:
			for i in 2:
				_ring_at(hit + i * 0.16, _center, 760.0 + i * 160.0, GOLD)
			_at(hit, func(): _burst(_center, 170, 1000.0, 1.3, [GOLD, Color.WHITE, Color(1, 0.55, 0.2)], 0.9))
			_fireworks(6, hit, total - 1.0)
		Tier.GWANG:
			for i in 3:
				_ring_at(hit + i * 0.16, _center, 860.0 + i * 180.0, GOLD)
			_at(hit, func(): _burst(_center, 240, 1200.0, 1.6, [GOLD, Color.WHITE, Color(1, 0.6, 0.25)], 0.9))
			_fireworks(12, 0.6, total - 1.0)


func _play_front(tier: int, hit: float, total: float) -> void:
	match tier:
		Tier.KKEUT:
			_cannons(hit, 16)
		Tier.GOOD:
			_cannons(hit, 45)
		Tier.DDAENG:
			_cannons(hit, 70)
			_cannons(hit + 0.6, 50)
			_petals(0.3, total - 1.2, 40)
		Tier.GWANG:
			_cannons(0.7, 45)
			_cannons(hit, 90)
			_cannons(hit + 0.7, 70)
			_petals(0.2, total - 1.2, 80)
			_gold_rain(hit, total - hit - 0.9, 90)


# ---------- 하나하나 ----------

## at 초 뒤에 해요. 이 노드가 치워지면 같이 없어져요.
func _at(at: float, what: Callable) -> void:
	var tween := create_tween()
	tween.tween_interval(maxf(at, 0.001))
	tween.tween_callback(what)


## 가운데에서 사방으로 터지는 빛 알갱이
func _burst(pos: Vector2, amount: int, speed: float, life: float, colors: Array, size := 0.5) -> void:
	var p := _make(amount, life, _glow, colors, true)
	p.position = pos
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.25
	p.initial_velocity_max = speed
	p.damping_min = speed * 0.55
	p.damping_max = speed * 0.8
	p.gravity = Vector2(0, 160)
	p.scale_amount_min = size * 0.25
	p.scale_amount_max = size
	p.emitting = true


## 폭죽 여러 발을 from 초 ~ to 초 사이에 고르게. 왼쪽과 오른쪽을 번갈아 써서 패를 안 가려요.
func _fireworks(count: int, from: float, to: float) -> void:
	for i in count:
		var side := -1.0 if i % 2 == 0 else 1.0
		var target := Vector2(_screen.x * (0.5 + side * randf_range(0.2, 0.42)), _screen.y * randf_range(0.14, 0.5))
		var color: Color = FIRE[(i + randi() % 2) % FIRE.size()]
		_at(lerpf(from, to, float(i) / maxf(count - 1, 1)) - ROCKET_TIME, _rocket.bind(target, color))


## 폭죽 한 발: 불씨가 슝~ 올라가서 팡!
func _rocket(target: Vector2, color: Color) -> void:
	var tail := _make(26, 0.35, _glow, [color, Color.WHITE], true)
	tail.one_shot = false
	tail.explosiveness = 0.0
	tail.local_coords = false
	tail.position = Vector2(lerpf(target.x, _screen.x / 2.0, 0.25), _screen.y + 20.0)
	tail.direction = Vector2.DOWN
	tail.spread = 14.0
	tail.initial_velocity_min = 40.0
	tail.initial_velocity_max = 160.0
	tail.scale_amount_min = 0.1
	tail.scale_amount_max = 0.28
	tail.emitting = true
	var tween := create_tween()
	tween.tween_property(tail, "position", target, ROCKET_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func():
		tail.emitting = false
		_burst(target, 90, 760.0, 1.3, [color, color.lightened(0.4)])
		_burst(target, 30, 330.0, 0.9, [Color.WHITE, color.lightened(0.7)])
		_ring_at(0.0, target, 230.0, color))


## 화면 아래 양쪽 끝에서 색종이 대포 펑!
func _cannons(at: float, amount: int) -> void:
	_at(at, func():
		for side: float in [-1.0, 1.0]:
			var speed := sqrt(2.0 * GRAVITY * _screen.y * 0.92)
			var p := _make(amount, 2.6, _paper, PAPER, false)
			p.position = Vector2(_screen.x * (0.5 + side * 0.5), _screen.y)
			p.direction = Vector2(-side * minf(0.62, _screen.x / _screen.y * 0.4), -1.0)
			p.spread = 17.0
			p.explosiveness = 0.92
			p.initial_velocity_min = speed * 0.5
			p.initial_velocity_max = speed
			p.gravity = Vector2(0, GRAVITY)
			p.damping_min = 40.0
			p.damping_max = 160.0
			p.angle_max = 360.0
			p.angular_velocity_min = -520.0
			p.angular_velocity_max = 520.0
			p.scale_amount_min = 0.7
			p.scale_amount_max = 1.5
			p.emitting = true)


## 위에서 벚꽃잎이 살랑살랑
func _petals(at: float, seconds: float, amount: int) -> void:
	_at(at, func():
		var p := _fall(amount, 3.2, _petal, [Color("ffc2d6"), Color("ff9dbf"), Color("ffe6ee")], false)
		p.initial_velocity_min = _screen.y * 0.22
		p.initial_velocity_max = _screen.y * 0.42
		p.angle_max = 360.0
		p.angular_velocity_min = -160.0
		p.angular_velocity_max = 160.0
		p.tangential_accel_min = -60.0
		p.tangential_accel_max = 60.0
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.1
		_at(seconds, func(): p.emitting = false))


## 위에서 금빛 반짝이가 비처럼
func _gold_rain(at: float, seconds: float, amount: int) -> void:
	_at(at, func():
		var p := _fall(amount, 1.8, _glow, [GOLD, Color(1, 0.95, 0.7)], true)
		p.initial_velocity_min = _screen.y * 0.4
		p.initial_velocity_max = _screen.y * 0.8
		p.scale_amount_min = 0.1
		p.scale_amount_max = 0.32
		_at(seconds, func(): p.emitting = false))


func _fall(amount: int, life: float, picture: Texture2D, colors: Array, light: bool) -> CPUParticles2D:
	var p := _make(amount, life, picture, colors, light)
	p.one_shot = false
	p.explosiveness = 0.0
	p.position = Vector2(_screen.x / 2.0, -30.0)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(_screen.x / 2.0, 20.0)
	p.direction = Vector2(0.15, 1.0)
	p.spread = 12.0
	p.gravity = Vector2.ZERO
	p.emitting = true
	return p


## 알갱이 묶음 하나. 색은 colors 에서 골고루, 끝에는 스르르 사라져요.
func _make(amount: int, life: float, picture: Texture2D, colors: Array, light: bool) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = maxi(1, roundi(amount * Fx.amount()))
	p.lifetime = life
	p.lifetime_randomness = 0.3
	p.texture = picture
	if light:
		p.material = _add_light
	var pick := Gradient.new()
	pick.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var steps := PackedFloat32Array()
	for i in colors.size():
		steps.append(float(i) / colors.size())
	pick.offsets = steps
	pick.colors = PackedColorArray(colors)
	p.color_initial_ramp = pick
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.65, 1.0])
	fade.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	p.color_ramp = fade
	add_child(p)
	return p


# ---------- 빛 고리 ----------

func _ring_at(at: float, pos: Vector2, size: float, color: Color) -> void:
	var ring := [pos, 0.0, size, color]
	var tween := create_tween()
	tween.tween_interval(maxf(at, 0.001))
	tween.tween_callback(func(): _rings.append(ring))
	tween.tween_method(func(k: float):
		ring[1] = k
		queue_redraw(), 0.0, 1.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func(): _rings.erase(ring))


func _draw() -> void:
	for ring in _rings:
		var left: float = 1.0 - ring[1]
		draw_arc(ring[0], maxf(ring[2] * ring[1], 1.0), 0, TAU, 96, Color(ring[3], 0.8 * left), maxf(26.0 * left, 1.0), true)


# ---------- 알갱이 그림 (파일 없이 코드로 만들어요) ----------

static func _make_glow() -> Texture2D:
	var soft := Gradient.new()
	soft.offsets = PackedFloat32Array([0.0, 0.18, 0.45, 1.0])
	soft.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.95), Color(1, 1, 1, 0.25), Color(1, 1, 1, 0)])
	var picture := GradientTexture2D.new()
	picture.gradient = soft
	picture.fill = GradientTexture2D.FILL_RADIAL
	picture.fill_from = Vector2(0.5, 0.5)
	picture.fill_to = Vector2(1.0, 0.5)
	return picture


## shape(자리) = 진하기. 자리는 가운데가 (0, 0), 끝이 -1 ~ 1
static func _make_picture(size: Vector2i, shape: Callable) -> Texture2D:
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			var at := Vector2((x + 0.5) / size.x, (y + 0.5) / size.y) * 2.0 - Vector2.ONE
			image.set_pixel(x, y, Color(1, 1, 1, shape.call(at)))
	return ImageTexture.create_from_image(image)
