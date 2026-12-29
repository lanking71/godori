class_name SeaFriends
extends RefCounted
## 바다 친구 8명: 이름, 색, 그리기. 모든 게임의 처음 메뉴와 선수 카드가 같이 써요. (게임은 ShowFace.draw 로 불러요)
## 그림은 assets/characters/<id>.png, <id>_happy.png, <id>_sad.png
## 그림 파일이 없으면 코드로 간단히 그려요.
## pose: "idle" 가만히, "happy" 기뻐서 폴짝, "head" 머리 감싸기, "trophy" 트로피 들기

const IDS := ["penguin", "seal", "turtle", "octopus", "dolphin", "crab", "seahorse", "whale"]
const NAMES := {"penguin": "펭귄", "seal": "물개", "turtle": "거북이", "octopus": "문어",
	"dolphin": "돌고래", "crab": "꽃게", "seahorse": "해마", "whale": "아기고래"}
const COLORS := {"penguin": Color("343a55"), "seal": Color("d9c3ac"),
	"turtle": Color("7fd65a"), "octopus": Color("ff7fb6"), "dolphin": Color("45c4f5"),
	"crab": Color("f4483a"), "seahorse": Color("ffc51f"), "whale": Color("8a6cf0")}
## 동작마다 쓰는 표정 그림: 기쁨 = 스트라이크·스페어·우승, 아쉬움 = 거터
const FACES := {"happy": "_happy", "trophy": "_happy", "head": "_sad"}
const DARK := Color(0.08, 0.08, 0.12)

static var _pictures := {}  ## 불러온 그림을 붙잡아 둬요 (안 그러면 흰 네모가 돼요)


## 동작에 맞는 그림 파일. 그 표정이 없으면 보통 그림.
static func face_path(id: String, pose := "idle") -> String:
	var base := "res://assets/characters/" + id
	var path: String = base + FACES.get(pose, "") + ".png"
	return path if ResourceLoader.exists(path) else base + ".png"


static func _picture(path: String) -> Texture2D:
	if not _pictures.has(path):
		_pictures[path] = load(path)
	return _pictures[path]


## canvas 의 center 자리에 반지름 r 크기로 그려요. time(초)은 움직임, base 는 부르는 쪽이 이미 옮겨 놓은 자리예요.
static func draw(canvas: CanvasItem, id: String, center: Vector2, r: float, pose := "idle", time := 0.0,
		base := Transform2D.IDENTITY) -> void:
	var c := center
	var tilt := 0.0
	match pose:
		"happy":
			c.y -= absf(sin(time * 7.0)) * r * 0.35
			tilt = sin(time * 7.0) * 0.12
		"head":
			c.x += sin(time * 22.0) * r * 0.05
		"trophy":
			c.y -= absf(sin(time * 4.0)) * r * 0.12
		_:
			c.y += sin(time * 2.5) * r * 0.04
	var path := face_path(id, pose)
	if ResourceLoader.exists(path):
		# 그림에서 몸통은 가운데 (256, 276), 반지름 165 픽셀 → 몸통 반지름이 r 이 되게
		canvas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # 작게 그려도 매끈하게
		canvas.draw_set_transform_matrix(base * Transform2D(tilt, c))
		canvas.draw_texture_rect(_picture(path), Rect2(-r * 1.55, -r * 1.67, r * 3.1, r * 3.1), false)
		canvas.draw_set_transform_matrix(base)
		if pose == "trophy":
			_trophy(canvas, c + Vector2(0, -r * 1.75), r)
		return
	var color: Color = COLORS.get(id, Color.GRAY)
	var shade := color.darkened(0.25)
	# 몸 뒤에 있는 것
	match id:
		"turtle":
			canvas.draw_circle(c, r * 1.22, Color(0.45, 0.3, 0.15))
			canvas.draw_arc(c, r * 1.1, 0, TAU, 32, Color(0.65, 0.48, 0.25), r * 0.08)
		"octopus":
			for i in 5:
				var x := (i - 2) * r * 0.45
				var wave := sin(time * 4.0 + i) * r * 0.12
				canvas.draw_line(c + Vector2(x, r * 0.5), c + Vector2(x * 1.3 + wave, r * 1.35), color, r * 0.3)
				canvas.draw_circle(c + Vector2(x * 1.3 + wave, r * 1.35), r * 0.15, color)
		"dolphin":
			canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.3, -r * 0.8),
				c + Vector2(r * 0.55, -r * 1.55), c + Vector2(r * 0.5, -r * 0.7)]), shade)
		"seahorse":
			for i in 4:
				canvas.draw_circle(c + Vector2(r * (0.55 + i * 0.12), -r * (0.9 - i * 0.42)), r * 0.24, Color(1, 0.45, 0.2))
		"whale":
			for i in 3:
				var tip := c + Vector2((i - 1) * r * 0.45, -r * (1.55 + 0.12 * sin(time * 6.0 + i)))
				canvas.draw_line(c + Vector2(0, -r * 0.9), tip, Color(0.6, 0.85, 1.0), r * 0.1)
				canvas.draw_circle(tip, r * 0.12, Color(0.6, 0.85, 1.0))
		"crab":
			for side in [-1.0, 1.0]:
				canvas.draw_line(c + Vector2(side * r * 0.35, -r * 0.6), c + Vector2(side * r * 0.45, -r * 1.2), color, r * 0.12)
				for leg in 2:
					canvas.draw_line(c + Vector2(side * r * 0.7, r * (0.4 + leg * 0.3)),
						c + Vector2(side * r * 1.25, r * (0.75 + leg * 0.3)), shade, r * 0.14)
	canvas.draw_circle(c, r, color)
	if id in ["penguin", "whale", "dolphin"]:
		canvas.draw_circle(c + Vector2(0, r * 0.32), r * 0.62, Color(0.95, 0.97, 1.0))
	# 얼굴
	var eye_y := -r * 0.22
	for side in [-1.0, 1.0]:
		var eye := c + Vector2(side * r * 0.36, eye_y)
		if pose == "head":  # > <
			canvas.draw_polyline(PackedVector2Array([eye + Vector2(side * r * 0.14, -r * 0.13),
				eye - Vector2(side * r * 0.08, 0), eye + Vector2(side * r * 0.14, r * 0.13)]), DARK, r * 0.08)
		elif pose == "happy" or pose == "trophy":  # ^ ^
			canvas.draw_arc(eye + Vector2(0, r * 0.08), r * 0.15, PI, TAU, 12, DARK, r * 0.08)
		else:
			canvas.draw_circle(eye, r * 0.19, Color.WHITE)
			canvas.draw_circle(eye + Vector2(0, r * 0.02), r * 0.11, DARK)
			canvas.draw_circle(eye + Vector2(r * 0.04, -r * 0.04), r * 0.04, Color.WHITE)
	var mouth := c + Vector2(0, r * 0.22)
	match id:
		"penguin":
			canvas.draw_colored_polygon(PackedVector2Array([mouth + Vector2(-r * 0.22, -r * 0.1),
				mouth + Vector2(r * 0.22, -r * 0.1), mouth + Vector2(0, r * 0.18)]), Color(1, 0.65, 0.15))
		"seal":
			canvas.draw_circle(mouth - Vector2(0, r * 0.08), r * 0.13, DARK)
			for side in [-1.0, 1.0]:
				for i in 3:
					canvas.draw_line(mouth + Vector2(side * r * 0.18, i * r * 0.08),
						mouth + Vector2(side * r * 0.75, i * r * 0.16 - r * 0.1), DARK, r * 0.03)
		_:
			if pose == "head":
				canvas.draw_circle(mouth + Vector2(0, r * 0.1), r * 0.14, DARK)
			else:
				canvas.draw_arc(mouth - Vector2(0, r * 0.06), r * 0.24, 0.2, PI - 0.2, 16, DARK, r * 0.08)
	for side in [-1.0, 1.0]:  # 볼터치
		canvas.draw_circle(c + Vector2(side * r * 0.62, r * 0.12), r * 0.13, Color(1, 0.45, 0.5, 0.55))
	# 손(지느러미, 집게)
	for side in [-1.0, 1.0]:
		var hand := c + Vector2(side * r * 1.08, r * 0.3)
		match pose:
			"happy":
				hand = c + Vector2(side * r * 1.15, -r * (0.55 + 0.2 * sin(time * 14.0)))
			"head":
				hand = c + Vector2(side * r * 0.66, -r * 0.82)
			"trophy":
				hand = c + Vector2(side * r * 0.55, -r * 1.2)
		canvas.draw_circle(hand, r * (0.3 if id == "crab" else 0.24), shade)
		if id == "crab":
			canvas.draw_line(hand, hand + Vector2(side * r * 0.1, -r * 0.36), color.lightened(0.3), r * 0.09)
	if pose == "trophy":
		_trophy(canvas, c + Vector2(0, -r * 1.6), r)


static func _trophy(canvas: CanvasItem, at: Vector2, r: float) -> void:
	var gold := Color(1.0, 0.82, 0.25)
	canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(-r * 0.55, -r * 0.45), at + Vector2(r * 0.55, -r * 0.45),
		at + Vector2(r * 0.28, r * 0.2), at + Vector2(-r * 0.28, r * 0.2)]), gold)
	for side in [-1.0, 1.0]:
		canvas.draw_arc(at + Vector2(side * r * 0.55, -r * 0.2), r * 0.22, 0, TAU, 20, gold, r * 0.08)
	canvas.draw_rect(Rect2(at + Vector2(-r * 0.09, r * 0.2), Vector2(r * 0.18, r * 0.25)), gold)
	canvas.draw_rect(Rect2(at + Vector2(-r * 0.35, r * 0.42), Vector2(r * 0.7, r * 0.16)), gold.darkened(0.2))
	canvas.draw_circle(at + Vector2(-r * 0.2, -r * 0.28), r * 0.08, Color(1, 1, 0.85))
