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


func holes_around() -> Array:
	var list := []
	for at in [Vector2(1900, 150), Vector2(3000, 200), Vector2(4000, 150), Vector2(1900, 1770),
			Vector2(3000, 1720), Vector2(4000, 1770), Vector2(4250, 960)]:
		list.append({"id": list.size() + 11, "x_mm": at.x, "y_mm": at.y})
	return list


func _initialize() -> void:
	# 아마: 영역을 꽉 채우고 틈은 설정값, 패 비율 그대로
	for holes in [[], holes_around()]:
		var label := "아마 홀 %d개" % holes.size()
		var ama := make(0, 0.8, Vector2(4420, 1920), holes)
		var region := ama.play_region()
		var all := rect(ama, 0).merge(rect(ama, 19))
		check(region.grow(0.5).encloses(all), label + ": 패 영역 안")
		check(absf(all.size.y - region.size.y) < 1.0 or absf(all.size.x - region.size.x) < 1.0, label + ": 꽉 채움")
		check(absf(all.get_center().y - region.get_center().y) < 0.5, label + ": 위아래 가운데")
		var gap_x := drawn(ama, 1).position.x - drawn(ama, 0).end.x
		var gap_y := drawn(ama, 5).position.y - drawn(ama, 0).end.y
		var px := ama.mapping.mm_size_to_pixel(all.get_center(), Vector2(100, 100)) / 100.0
		check(absf(gap_x / px.x - 15.0) < 1.0 and absf(gap_y / px.y - 32.0) < 1.0,
			"%s: 화면 틈 가로 %.1f 세로 %.1f mm" % [label, gap_x / px.x, gap_y / px.y])
		check(ama.touched_holes().is_empty(), label + ": 홀컵에 안 닿음")
		check_clean(ama, label)
		# 틈에 멈추면 가까운 패
		var a := drawn(ama, 6)
		var between := Vector2(a.end.x + gap_x * 0.3, a.get_center().y)
		check(ama.card_at(between) == ama.cards[6], label + ": 틈은 가까운 패")
		check(ama.card_at(Vector2(a.end.x + gap_x * 0.7, a.get_center().y)) == ama.cards[7], label + ": 틈은 가까운 패 (오른쪽)")
		check(ama.card_at(Vector2(a.get_center().x, a.end.y + gap_y * 0.3)) == ama.cards[6], label + ": 위아래 틈")
		ama.cards[6].is_removed = true
		check(ama.card_at(a.get_center()) == null, label + ": 가져간 자리는 빈 곳")
		check(ama.card_at(between) == null or ama.card_at(between) == ama.cards[7], label + ": 가져간 패는 안 골라요")
		var small := make(0, 0.6, Vector2(4420, 1920), holes)
		check(small.card_mm.x < ama.card_mm.x, label + ": - 키로 작아짐")
		ama.free()
		small.free()

	# 홀컵이 바뀌면(다른 현장) 패 영역도 따라가요
	var narrow := make(0, 0.8, Vector2(4420, 1920), [{"id": 1, "x_mm": 3000.0, "y_mm": 400.0},
		{"id": 2, "x_mm": 3000.0, "y_mm": 1500.0}, {"id": 3, "x_mm": 3800.0, "y_mm": 1000.0}])
	var box := narrow.play_region()
	check(box.position.y > 450.0 and box.end.y < 1450.0 and box.end.x < 3750.0, "홀 안쪽 영역 %s" % str(box))
	check(narrow.touched_holes().is_empty(), "좁은 현장에서도 안 닿음")

	# 프로·투어: 크기와 간격은 그대로, 홀 안쪽 위아래 가운데
	for setup in [[1, 0.4, "프로"], [2, 0.25, "투어프로"]]:
		var deck := make(setup[0], setup[1])
		check(deck.card_mm.is_equal_approx(deck.slot_mm * setup[1]), setup[2] + ": 크기 그대로")
		check(deck.pitch_mm.is_equal_approx((deck.slot_mm + deck.gap_mm) * deck.spread_factor), setup[2] + ": 간격 그대로")
		check_clean(deck, setup[2])
		deck.free()

	for level in [1, 2]:
		var factor: float = [0.4, 0.25][level - 1]
		var plain := make(level, factor)
		var holed := make(level, factor, Vector2(4420, 1920), holes_around())
		check(holed.card_mm.is_equal_approx(plain.card_mm) and holed.pitch_mm.is_equal_approx(plain.pitch_mm), "홀이 있어도 크기·간격 그대로")
		var all := rect(holed, 0).merge(rect(holed, 19))
		check(holed.play_region().grow(0.5).encloses(all), "패 영역 안")
		check(absf(all.get_center().y - holed.play_region().get_center().y) < 0.5, "위아래 가운데")
		check(holed.touched_holes().is_empty(), "홀컵에 안 닿음")
		plain.free()
		holed.free()

	narrow.free()
	_test_baseline()
	print("통과 %d개, 실패 %d개" % [passed, failed])
	if failed == 0:
		print("모두 통과!")
	quit(1 if failed > 0 else 0)


func _holes(list: Array) -> Array:
	var holes := []
	for item in list:
		holes.append({"id": item[0], "x_mm": float(item[1]), "y_mm": float(item[2])})
	return holes


func _block(deck: Deck) -> Rect2:
	return rect(deck, 0).merge(rect(deck, 19))


## 모든 패가 기준선의 안쪽(inside 점 쪽)에 있고, 홀을 안 가리는지
func _check_line(deck: Deck, a: Vector2, b: Vector2, inside: Vector2, label: String) -> float:
	var normal := (b - a).normalized().orthogonal()
	if (inside - a).dot(normal) < 0:
		normal = -normal
	var block := _block(deck)
	var nearest := INF
	for corner in [block.position, block.end, Vector2(block.position.x, block.end.y), Vector2(block.end.x, block.position.y)]:
		nearest = minf(nearest, (corner - a).dot(normal))
	check(nearest >= -0.5, "%s: 선을 안 넘음 (%.1f)" % [label, nearest])
	check(nearest < 100.0, "%s: 선에 붙어 있음 (%.1f)" % [label, nearest])
	check(deck.touched_holes().is_empty(), label + ": 홀 안 가림")
	check(Rect2(Vector2.ZERO, deck.mapping.mat_mm).encloses(block), label + ": 매트 안")
	return nearest


func _test_baseline() -> void:
	for level in [0, 1]:
		var factor: float = [0.8, 0.4][level]
		# 아래쪽 기준선 (1번·9번이 패 양옆 바깥): 선에 딱 붙어요
		var flush := make(level, factor, Vector2(4420, 1920), _holes([[1, 700, 1600], [9, 4380, 1600], [4, 2000, 150], [5, 3500, 150]]))
		var gap := _check_line(flush, Vector2(700, 1600), Vector2(4380, 1600), Vector2(2000, 150), "딱 붙음 %d" % level)
		check(gap < 1.0, "선에 딱 맞음 (%.1f)" % gap)
		# 1번·9번이 패 자리 안쪽 폭에 있으면 홀 크기만큼만 띄워요
		var near := make(level, factor, Vector2(4420, 1920), _holes([[1, 1800, 1650], [9, 3900, 1650], [4, 2000, 150]]))
		_check_line(near, Vector2(1800, 1650), Vector2(3900, 1650), Vector2(2000, 150), "홀 위 %d" % level)
		# 위쪽이 기준선이면 (다른 홀이 아래) 위 끝을 맞춰요
		var top := make(level, factor, Vector2(4420, 1920), _holes([[1, 700, 400], [9, 4380, 400], [4, 2000, 1800]]))
		_check_line(top, Vector2(700, 400), Vector2(4380, 400), Vector2(2000, 1800), "위쪽 선 %d" % level)
		# 비스듬한 선
		var slope := make(level, factor, Vector2(4420, 1920), _holes([[1, 700, 1500], [9, 4380, 1800], [4, 2000, 150]]))
		_check_line(slope, Vector2(700, 1500), Vector2(4380, 1800), Vector2(2000, 150), "비스듬 %d" % level)
		for deck in [flush, near, top, slope]:
			deck.free()

	var missing := make(0, 0.8, Vector2(4420, 1920), _holes([[1, 2000, 1700], [2, 3000, 200]]))
	check(missing.baseline_note.contains("없어서"), "9번이 없으면 기준선 없이 " + missing.baseline_note)
	var report := missing.layout_report()
	check(report.contains("1번 홀: x=2000, y=1700") and report.contains("패 묶음"), "보고서")
	missing.free()
