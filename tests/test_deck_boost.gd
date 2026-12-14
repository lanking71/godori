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


func _initialize() -> void:
	# 아마: 배율 1.0 일 때보다 딱 1.3배, 다른 난이도는 그대로
	var ama := make(0, 0.8)
	var plain := make(0, 0.8)
	plain.level_boosts[0] = 1.0
	plain.relayout()
	check(is_equal_approx(ama.applied_boost, 1.3), "아마 1.3배 (%f)" % ama.applied_boost)
	check(ama.card_mm.is_equal_approx(plain.card_mm * 1.3), "패 크기 1.3배")
	check(absf(ama.cards[0].scale.x / plain.cards[0].scale.x - 1.3) < 0.001, "화면에서도 1.3배")
	check(ama.boost_note() == "", "다 들어가면 안내 없음")
	check_clean(ama, "아마")
	for setup in [[1, 0.4, "프로"], [2, 0.25, "투어프로"]]:
		var deck := make(setup[0], setup[1])
		check(deck.card_mm.is_equal_approx(deck.slot_mm * setup[1]), setup[2] + ": 크기 그대로")
		check(deck.pitch_mm.is_equal_approx((deck.slot_mm + deck.gap_mm) * deck.spread_factor), setup[2] + ": 간격 그대로")
		check_clean(deck, setup[2])
		deck.free()

	# 간격을 아주 좁게 해도 안 겹침
	ama.spread_factor = 0.4
	ama.relayout()
	check_clean(ama, "간격 40%")

	# 다 안 들어가면 들어가는 만큼만 키우고 알려 줘요
	var big := make(0, 1.0)
	big.level_boosts[0] = 2.0
	big.relayout()
	check(big.applied_boost > 1.0 and big.applied_boost < 2.0, "들어가는 만큼만 (%f)" % big.applied_boost)
	check(big.boost_note() != "", "안내 글이 있음")
	check_clean(big, "2배 요청")

	# 홀컵: 원래 안 닿던 홀컵에 닿을 만큼은 안 키워요
	var bottom := rect(plain, 17)
	var hole := {"id": 7, "x_mm": bottom.get_center().x, "y_mm": bottom.end.y + MatMapping.HOLE_RADIUS_MM + 45.0}
	var near_hole := make(0, 0.8, Vector2(4420, 1920), [hole])
	check(near_hole.applied_boost < 1.3, "홀컵 때문에 덜 키움 (%f)" % near_hole.applied_boost)
	check(near_hole.touched_holes().is_empty(), "홀컵에 안 닿음")

	for deck in [ama, plain, big, near_hole]:
		deck.free()
	print("통과 %d개, 실패 %d개" % [passed, failed])
	if failed == 0:
		print("모두 통과!")
	quit(1 if failed > 0 else 0)
