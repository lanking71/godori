extends SceneTree
## 화투패 비율 자동 테스트예요. (매트 화면에서 패가 찌그러지지 않는지)
## 실행: godot --headless -s res://tests/test_card_ratio.gd
## 규칙: 패의 scale.x 와 scale.y 는 늘 같아야 해요. (같으면 원래 비율 140:220 이 그대로예요)
##       뒤집는 순간(가로가 납작해지는 연출)만 빼고, 어떤 매트 크기·화면 늘임·난이도·방향에서도요.

var passed := 0
var failed := 0


func _report(ok: bool, text: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  실패: ", text)


func _init() -> void:
	_test_fit_scale()
	_test_deck_layouts()
	await _test_flip_keeps_ratio()
	await _test_gwang_mark()
	print("통과 %d개, 실패 %d개" % [passed, failed])
	if failed == 0:
		print("모두 통과!")
	quit(1 if failed > 0 else 0)


## 光 표시: 1·3·8월 광에만, 작은 패는 패 폭의 1/3, 큰 패는 1/5 크기의 동그라미로
func _test_gwang_mark() -> void:
	var marked: Array = []
	var scene := load("res://scenes/card.tscn")
	for info in CardData.all_cards():
		var card: Card = scene.instantiate()
		card.month = info["month"]
		card.image_path = info["image_path"]
		root.add_child(card)
		await process_frame
		var mark := card.find_child("GwangMark", true, false) as TextureRect
		if mark != null and mark.visible:
			marked.append(str(info["image_path"]).get_file())
			_report(absf(mark.size.x - Card.CARD_SIZE.x / 3.0) < 0.5 and absf(mark.size.x - mark.size.y) < 0.5,
				"작은 패의 光 표시는 패 폭의 1/3 동그라미 %s" % str(mark.size))
			_report(mark.position.x < Card.CARD_SIZE.x * 0.3 and mark.position.y > Card.CARD_SIZE.y * 0.65, "光 표시는 왼쪽 아래")
		card.queue_free()
	marked.sort()
	_report(marked == ["01_1.png", "03_1.png", "08_1.png"], "光 표시가 붙은 패: %s" % str(marked))
	var big: Card = scene.instantiate()
	big.image_path = CardData.IMAGE_DIR + "08_1.png"
	big.gwang_size = Card.GWANG_SIZE_BIG
	root.add_child(big)
	await process_frame
	var big_mark := big.find_child("GwangMark", true, false) as TextureRect
	_report(absf(big_mark.size.x - Card.CARD_SIZE.x * 0.2) < 0.5, "큰 패의 光 표시는 1/5 그대로 %s" % str(big_mark.size))
	big.queue_free()


## fit_scale: 원래 비율을 지키면서 자리 안에 들어가는 가장 큰 배율 하나
func _test_fit_scale() -> void:
	# 눕힌 카드(90도): 긴 변(220)이 화면 가로
	var k := Deck.fit_scale(Vector2(220, 140), true)
	_report(is_equal_approx(k, 1.0), "자리가 카드와 같은 비율이면 배율 1 (%f)" % k)
	# 자리가 세로로 긴 모양(가로 123.6 × 세로 144): 가로에 맞춰야 안 넘쳐요
	k = Deck.fit_scale(Vector2(123.6, 144.0), true)
	_report(is_equal_approx(k, 123.6 / 220.0), "세로로 긴 자리는 가로에 맞춤 (%f)" % k)
	# 자리가 가로로 아주 긴 모양: 세로에 맞춰요
	k = Deck.fit_scale(Vector2(400, 100), true)
	_report(is_equal_approx(k, 100.0 / 140.0), "가로로 긴 자리는 세로에 맞춤 (%f)" % k)
	# 세워 둔 카드(0도): 긴 변이 화면 세로
	k = Deck.fit_scale(Vector2(140, 220), false)
	_report(is_equal_approx(k, 1.0), "세워 둔 카드도 같은 비율이면 배율 1 (%f)" % k)
	# 어떤 자리든 카드는 자리 밖으로 안 나가요
	for slot in [Vector2(100, 300), Vector2(300, 100), Vector2(180, 170), Vector2(60, 60)]:
		for sideways in [true, false]:
			var s := Deck.fit_scale(slot, sideways)
			var shown := Vector2(Card.CARD_SIZE.y, Card.CARD_SIZE.x) * s if sideways else Card.CARD_SIZE * s
			_report(shown.x <= slot.x + 0.001 and shown.y <= slot.y + 0.001,
				"자리 %s 안에 들어감 (옆으로 %s)" % [str(slot), str(sideways)])


## 덱 전체: 매트 크기, 프로젝터 그림 늘임, 난이도, 방향을 바꿔도 모든 패의 scale.x == scale.y
func _test_deck_layouts() -> void:
	var picture := Vector2(1920, 1080)
	var corner_sets := {
		"그림 가운데 (늘이지 않음)": null,
		"그림 꽉 채움 (가로·세로 배율이 달라요)": PackedVector2Array([Vector2(40, 40), Vector2(1880, 40), Vector2(1880, 1040), Vector2(40, 1040)]),
		"그림 전체 (아주 많이 늘임)": PackedVector2Array([Vector2(0, 0), Vector2(1920, 0), Vector2(1920, 1080), Vector2(0, 1080)]),
	}
	for mat_mm in [Vector2(4420, 1920), Vector2(3000, 1000), Vector2(2000, 2000)]:
		for label in corner_sets:
			for rotation in [90.0, 0.0, 270.0]:
				for factor in [0.25, 0.8, 1.0]:
					var deck := Deck.new()
					var mapping := MatMapping.new(picture)
					mapping.mat_mm = mat_mm
					mapping.set_corners(corner_sets[label] if corner_sets[label] != null else mapping.default_corners())
					deck.mapping = mapping
					deck.card_rotation_deg = rotation
					deck.size_factor = factor
					deck.deal()  # 카드 20장을 깔고 relayout 까지 해요
					var worst := 0.0
					for card in deck.cards:
						worst = maxf(worst, absf(card.scale.x / card.scale.y - 1.0))
					_report(deck.cards.size() == 20 and worst < 0.0005,
						"매트 %s · %s · %d도 · 크기 %s → 비율 오차 %f" % [str(mat_mm), label, int(rotation), str(factor), worst])
					# 눕힌 카드는 화면에서 가로:세로가 220:140 이어야 해요
					if rotation == 90.0:
						var c: Card = deck.cards[0]
						var shown_ratio := (Card.CARD_SIZE.y * c.scale.y) / (Card.CARD_SIZE.x * c.scale.x)
						_report(absf(shown_ratio - 220.0 / 140.0) < 0.001, "눕힌 패 화면 비율 %f" % shown_ratio)
					deck.free()


## 뒤집는 도중에 크기가 바뀌어도(+ / - 키, 매트 맞추기) 다 뒤집힌 뒤 비율이 그대로인지
func _test_flip_keeps_ratio() -> void:
	var scene := load("res://scenes/card.tscn")
	var card: Card = scene.instantiate()
	root.add_child(card)
	await process_frame
	card.base_scale = Vector2(0.5, 0.5)
	card.scale = card.base_scale
	card.flip()
	await create_timer(0.05).timeout
	card.base_scale = Vector2(0.8, 0.8)  # 뒤집는 중에 크기가 바뀌었어요
	await create_timer(0.5).timeout
	_report(not card.is_flipping, "뒤집기가 끝남")
	_report(absf(card.scale.x - card.scale.y) < 0.0005 and absf(card.scale.x - 0.8) < 0.0005,
		"뒤집은 뒤 scale = %s (기대: 0.8, 0.8)" % str(card.scale))
	# 엎기도 마찬가지
	card.flip_down()
	await create_timer(0.05).timeout
	card.base_scale = Vector2(0.3, 0.3)
	await create_timer(0.5).timeout
	_report(absf(card.scale.x - card.scale.y) < 0.0005 and absf(card.scale.x - 0.3) < 0.0005,
		"엎은 뒤 scale = %s (기대: 0.3, 0.3)" % str(card.scale))
	# 패 돌리기(fly_in): 날아가는 도중 크기가 바뀌어도
	card.base_scale = Vector2(0.5, 0.5)
	card.fly_in(Vector2.ZERO, Vector2(100, 100), 90.0, 0.4)
	await create_timer(0.1).timeout
	card.base_scale = Vector2(0.7, 0.7)
	await create_timer(0.7).timeout
	_report(absf(card.scale.x - card.scale.y) < 0.0005 and absf(card.scale.x - 0.7) < 0.0005,
		"날아온 뒤 scale = %s (기대: 0.7, 0.7)" % str(card.scale))
	card.queue_free()
