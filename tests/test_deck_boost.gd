extends SceneTree
## 난이도별 패 크기 배율(아마 1.3배) 자동 테스트예요. 저장은 하지 않아요.
## 실행: godot --headless -s res://tests/test_deck_boost.gd

var passed := 0
var failed := 0


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  실패: ", label)


func make(level: int, factor: float, mat := Vector2(4420, 1920), holes: Array = []) -> Deck:
	var deck := Deck.new()
	var mapping := MatMapping.new(Vector2(1920, 1080))
	mapping.mat_mm = mat
	mapping.holes = holes
	mapping.set_corners(mapping.default_corners())
	deck.mapping = mapping
	deck.level = level
	deck.size_factor = factor
	deck.deal()
	return deck


func rect(deck: Deck, i: int) -> Rect2:
	return Rect2(deck.card_center_mm(i) - deck.card_mm / 2.0, deck.card_mm)


## 겹침 없음, 매트 안, 출발 원 안 가림
func check_clean(deck: Deck, label: String) -> void:
	var mat := Rect2(Vector2.ZERO, deck.mapping.mat_mm)
	var zone := deck.mapping.start_circle()
	var overlap := 0
	var outside := 0
	for i in range(20):
		var r := rect(deck, i)
		if not mat.encloses(r) or r.position.x < zone.x + zone.z:
			outside += 1
		for j in range(i + 1, 20):
			if r.intersects(rect(deck, j)):
				overlap += 1
	check(overlap == 0, "%s: 안 겹침 (%d)" % [label, overlap])
	check(outside == 0, "%s: 매트 안, 출발 원 밖 (%d)" % [label, outside])
	var c: Card = deck.cards[0]
	check(is_equal_approx(c.scale.x, c.scale.y), label + ": 패 비율 그대로")


## 화면에 그려진 i 번째 패의 네모 (픽셀). 패는 90도 눕혀 있어요.
func drawn(deck: Deck, i: int) -> Rect2:
	var size := Vector2(Card.CARD_SIZE.y, Card.CARD_SIZE.x) * deck.cards[i].base_scale.x
	return Rect2(deck.cards[i].position - size / 2.0, size)


## 모든 패가 출발 원 반대쪽 절반 안에, 그 가운데에 있는지
func check_half(deck: Deck, label: String, split := 0.5) -> void:
	var mat := deck.mapping.mat_mm
	var all := rect(deck, 0).merge(rect(deck, 19))
	var start_left := deck.mapping.start_circle().x < mat.x * split
	var half := Rect2(mat.x * split if start_left else 0.0, 0, mat.x * (1.0 - split) if start_left else mat.x * split, mat.y)
	check(half.encloses(all), "%s: 절반 안 %s" % [label, str(all)])
	check(all.get_center().distance_to(half.get_center()) < 0.5, label + ": 절반의 위아래·좌우 가운데")
	check_clean(deck, label)


## 그려진 패와 판정이 같은지: 패 안쪽 끝, 배치를 바꾼 뒤, 기울여 맞춘 화면, 가져간 자리, 살짝 걸침
func _test_judging() -> void:
	var tilted := PackedVector2Array([Vector2(405, 204), Vector2(1609, 230), Vector2(1590, 780), Vector2(420, 759)])
	for level in [0, 1, 2]:
		var deck := make(level, [0.8, 0.4, 0.25][level])
		for step in ["처음", "배치 바꾼 뒤", "기울여 맞춘 뒤"]:
			if step == "배치 바꾼 뒤":
				deck.split_percent = 40.0
				deck.relayout()
			elif step == "기울여 맞춘 뒤":
				deck.mapping.set_corners(tilted)
				deck.relayout()
			var wrong := 0
			for i in range(20):
				var card: Card = deck.cards[i]
				for spot in [Vector2.ZERO, Vector2(-69, -109), Vector2(69, 109), Vector2(69, -109), Vector2(-69, 109)]:
					if deck.card_at(card.to_global(spot)) != card:
						wrong += 1
			check(wrong == 0, "난이도 %d %s: 그려진 패 위는 그 패 (%d)" % [level, step, wrong])
		deck.free()

	var ama := make(0, 0.8)
	var card: Card = ama.cards[7]
	var center := ama.mapping.pixel_to_mm(card.global_position)
	var half := ama.card_mm / 2.0
	var at := func(mm: Vector2): return ama.mapping.mm_to_pixel(mm)
	var edge_block := ama.mapping.pixel_to_mm(ama.cards[0].global_position).x - half.x
	var row1_y := ama.mapping.pixel_to_mm(ama.cards[0].global_position).y
	check(ama.card_at(at.call(Vector2(edge_block - 35.0, row1_y))) == ama.cards[0], "아마: 바깥에서 35mm 걸치면 인정")
	check(ama.card_at(at.call(Vector2(edge_block - 60.0, row1_y))) == null, "아마: 60mm 밖은 빈 곳")
	card.is_removed = true
	check(ama.card_at(at.call(center)) == null, "가져간 자리 가운데는 빈 곳")
	check(ama.card_at(at.call(center + Vector2(half.x + 10.0, 0))) == ama.cards[8], "가져간 패 옆 틈은 옆 패")
	var info := ama.nearest_info(at.call(center))
	check(info["state"] == "가져간 자리" and info["row"] == 2 and info["column"] == 3 and info["distance_mm"] < 1.0, "낙장 안내: 가져간 자리 " + str(info))
	info = ama.nearest_info(at.call(Vector2(edge_block - 60.0, row1_y)))
	check(absf(info["distance_mm"] - 60.0) < 1.0 and info["row"] == 1 and info["column"] == 1, "낙장 안내: 거리 " + str(info))
	ama.free()

	# 틈에서 가까운 쪽이 이미 뒤집힌 패여도: 아마는 옆의 엎어진 패, 프로는 그대로
	for level in [0, 1]:
		var deck := make(level, [0.8, 1.0][level])
		var taken: Card = deck.cards[7]
		taken.is_face_up = true
		var mm := deck.mapping.pixel_to_mm(taken.global_position)
		var near_taken := deck.mapping.mm_to_pixel(mm + Vector2(deck.card_mm.x / 2.0 + 4.0, 0))
		if level == 0:
			check(deck.card_at(near_taken) == deck.cards[8], "아마: 뒤집힌 패 옆 틈은 엎어진 옆 패")
			check(deck.card_at(taken.global_position) == taken, "아마: 뒤집힌 패 위는 그대로")
			var above := deck.mapping.mm_to_pixel(mm - Vector2(0, deck.card_mm.y / 2.0 + 4.0))
			check(deck.card_at(above) == deck.cards[2], "아마: 위아래 틈도 같아요")
			for i in [2, 6, 8, 12, 1, 3, 11, 13]:
				deck.cards[i].is_face_up = true
			check(deck.card_at(near_taken).is_face_up, "아마: 거리 안에 남은 패가 없으면 낙장")
		else:
			check(deck.card_at(near_taken) == taken, "프로: 가까운 패 그대로")
		deck.free()


func _initialize() -> void:
	var holes := [{"id": 1, "x_mm": 3000.0, "y_mm": 900.0}]
	for level in [0, 1, 2]:
		var deck := make(level, [0.8, 0.4, 0.25][level])
		check_half(deck, "난이도 %d" % level)
		var with_hole := make(level, [0.8, 0.4, 0.25][level], Vector2(4420, 1920), holes)
		check(with_hole.card_mm.is_equal_approx(deck.card_mm) and with_hole.card_center_mm(0).is_equal_approx(deck.card_center_mm(0)),
			"난이도 %d: 홀 좌표는 배치에 안 써요" % level)
		deck.free()
		with_hole.free()

	# 아마: 틈은 그대로, 줄어든 영역에 맞춰 크기 자동
	var ama := make(0, 0.8)
	var region := ama.play_region()
	var all := rect(ama, 0).merge(rect(ama, 19))
	check(absf(all.size.x - region.size.x) < 1.0 or absf(all.size.y - region.size.y) < 1.0, "아마: 영역을 꽉 채움")
	var a := drawn(ama, 6)
	var px := ama.mapping.mm_size_to_pixel(all.get_center(), Vector2(100, 100)) / 100.0
	var gap_x := drawn(ama, 1).position.x - drawn(ama, 0).end.x
	var gap_y := drawn(ama, 5).position.y - drawn(ama, 0).end.y
	check(absf(gap_x / px.x - 15.0) < 1.0 and absf(gap_y / px.y - 32.0) < 1.0, "아마: 틈 15 × 32 mm (%.1f %.1f)" % [gap_x / px.x, gap_y / px.y])
	var between := Vector2(a.end.x + gap_x * 0.3, a.get_center().y)
	check(ama.card_at(between) == ama.cards[6], "틈은 가까운 패")
	check(ama.card_at(Vector2(a.end.x + gap_x * 0.7, a.get_center().y)) == ama.cards[7], "틈은 가까운 패 (오른쪽)")
	ama.cards[6].is_removed = true
	check(ama.card_at(a.get_center()) == null, "가져간 자리는 빈 곳")
	var small := make(0, 0.6)
	check(small.card_mm.x < ama.card_mm.x, "- 키로 작아짐")

	# 경계와 여백을 바꾸면 따라가요
	var moved := make(0, 0.8)
	moved.split_percent = 60.0
	moved.zone_margin_mm = 200.0
	moved.relayout()
	check_half(moved, "경계 60%", 0.6)
	check(moved.card_mm.x < ama.card_mm.x, "영역이 줄면 패도 작아짐")
	check(rect(moved, 0).position.x >= 4420 * 0.6 + 199.5, "여백 200")

	# 출발 원이 오른쪽이면 왼쪽 절반에
	var flipped := make(0, 0.8)
	flipped.mapping.set_start_circle(Vector2(4000, 960), 200)
	flipped.relayout()
	check(rect(flipped, 0).merge(rect(flipped, 19)).end.x <= 2210.0, "출발 원 반대쪽 절반")

	# 프로: 크기가 영역보다 크면 같이 줄이고 알려 줘요
	var big := make(1, 1.0)
	big.level_boosts[1] = 2.0
	big.relayout()
	check(big.applied_boost < 2.0 and big.boost_note() != "", "넘치면 줄이고 안내")
	check_half(big, "프로 2배 요청")

	for deck in [ama, small, moved, flipped, big]:
		deck.free()
	_test_judging()
	print("통과 %d개, 실패 %d개" % [passed, failed])
	if failed == 0:
		print("모두 통과!")
	quit(1 if failed > 0 else 0)
