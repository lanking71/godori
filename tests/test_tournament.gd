extends SceneTree
## 라운드 게임(Tournament) 규칙 자동 테스트: 점수, 동점, 첫 순서, 홀 넘기기
## 실행: godot --headless -s res://tests/test_tournament.gd

var passed := 0
var failed := 0


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  실패: %s" % label)


func _initialize() -> void:
	# 시작: 9홀 / 18홀만 가능
	var t := Tournament.new()
	t.setup(3, 9)
	check(t.holes_total == 9 and t.hole == 1, "9홀로 시작")
	t.setup(2, 18)
	check(t.holes_total == 18 and t.points[0].size() == 18, "18홀로 시작")
	t.setup(2, 12)
	check(t.holes_total == 9, "이상한 홀 수는 9홀")

	# 이긴 사람 +1
	t.setup(3, 9)
	check(t.leaders().is_empty() and t.played_holes() == 0, "시작 전엔 1등이 없어요")
	t.record_hole([1])
	check(t.totals() == [0, 1, 0], "1번 자리 +1점")
	check(t.leaders() == [1], "지금 1등은 1번 자리")
	check(t.first_player() == 1, "다음 홀은 지난 홀 1등부터")

	# 비기면 모두 +1, 첫 순서는 앞 번호
	t.advance()
	check(t.hole == 2, "2홀로 넘어가요")
	t.record_hole([2, 0])
	check(t.totals() == [1, 1, 1], "비기면 비긴 사람 모두 +1")
	check(t.first_player() == 0, "공동 1등이면 앞 순서부터")
	check(t.leaders() == [0, 1, 2], "합계가 같으면 모두 1등")

	# 가져간 패 그림도 홀마다 적어 둬요 (정면 점수 칸에 그려요)
	t.record_hole([0], ["육땡", "갑오"], [["a", "b"], ["c"]])
	check(t.cards[0][1] == ["a", "b"] and t.cards[1][1] == ["c"] and t.cards[2][1] == [], "홀마다 패 그림")
	check(t.cards[0][0] == [] and t.cards[0].size() == 9, "안 적은 홀은 빈칸")

	# 같은 홀을 다시 기록하면 덮어써요 (두 번 더해지지 않아요)
	t.record_hole([2])
	check(t.totals() == [0, 1, 1], "같은 홀 다시 기록 = 덮어쓰기")

	# 끝난 홀 / 안 친 홀
	check(t.played_holes() == 2, "끝난 홀 2개")
	check(t.points[0][5] == Tournament.UNPLAYED, "안 친 홀은 -1")
	check(t.total_of(1, 1, 1) == 1 and t.total_of(1, 2, 9) == 0 and t.total_of(2, 2, 9) == 1, "홀 범위 합계")

	# 마지막 홀과 최종 우승
	t.setup(2, 9)
	for h in range(9):
		t.record_hole([0] if h < 5 else [1])
		if h < 8:
			check(t.advance(), "다음 홀로 %d" % (h + 2))
	check(t.is_last_hole() and not t.advance(), "마지막 홀에서는 더 못 넘어가요")
	check(t.totals() == [5, 4], "합계 5 : 4")
	check(t.final_winners() == [0], "합계가 가장 높은 사람이 우승")

	# 합계가 같으면 공동 우승
	t.setup(3, 9)
	t.record_hole([0])
	t.advance()
	t.record_hole([2])
	t.advance()
	t.record_hole([0, 2])
	check(t.totals() == [2, 0, 2] and t.final_winners() == [0, 2], "합계가 같으면 공동 우승")

	# 1명이 할 때도 돌아가요
	t.setup(1, 9)
	t.record_hole([0])
	check(t.totals() == [1] and t.leaders() == [0], "1명 라운드")

	# 중간에 그만두면: 끝난 홀까지만 센다
	t.setup(2, 18)
	t.record_hole([1])
	t.advance()
	t.record_hole([1])
	t.advance()  # 3홀은 시작만 하고 안 끝냄
	check(t.played_holes() == 2 and t.final_winners() == [1], "그만두면 끝난 홀 점수만")

	# GameManager: 먼저 치는 사람
	var game := GameManager.new()
	game.player_count = 3
	game.start_round(2)
	check(game.current_index == 2, "2번 자리부터 시작")
	game.start_round(9)
	check(game.current_index == 2, "범위를 넘으면 마지막 자리")
	game.start_round()
	check(game.current_index == 0, "기본은 0번부터")

	print("통과 %d개, 실패 %d개" % [passed, failed])
	print("모두 통과!" if failed == 0 else "고칠 것이 있어요")
	quit(1 if failed > 0 else 0)
