extends SceneTree
## 게임 규칙(GameManager) 자동 테스트: 멀리건 규칙 (빗나가면 저절로 1번, 첫 패만 돌려놓기)
## 실행: godot --headless -s res://tests/test_game_manager.gd

var passed := 0
var failed := 0


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  실패: %s" % label)


func card(month: int, special := false) -> Card:
	var c := Card.new()
	c.month = month
	c.is_special = special
	return c


func _initialize() -> void:
	var game := GameManager.new()
	game.player_count = 2
	game.start_round()
	check(game.mulligan_left() == 2, "처음 값은 멀리건 2번")
	var r := game.on_miss()
	check(r["left"] == 1 and not r["forfeit"], "빗나가면 저절로 1번 쓰고 다시 쳐요")
	game.give_card(card(1, true))
	check(game.current_index == 0 and game.mulligan_left() == 1, "패를 가져가도 멀리건은 그대로예요")
	game.on_miss()
	check(not game.can_undo(), "다음 공을 친 뒤에는 첫 패를 못 돌려놓아요")
	r = game.on_miss()
	check(r["forfeit"], "멀리건이 없을 때 빗나가면 이번 홀 끝")
	check(game.current_index == 1, "다음 사람 차례")
	check(game.mulligan_left() == 2, "다음 사람은 멀리건 2번 그대로")
	# 멀리건 버튼: 첫 번째 패를 돌려놓아요
	var first := card(5)
	game.give_card(first)
	check(game.can_undo() and game.undo_card() == first, "첫 패를 돌려놓아요")
	check(game.players[1]["cards"].is_empty() and game.players[1]["slots"] == 0 and game.mulligan_left() == 1, "패가 빠지고 멀리건도 1 줄어요")
	check(not game.can_undo() and game.undo_card() == null, "두 번 연속은 안 돼요")
	game.give_card(card(3, true))
	game.give_card(card(8, true))
	check(not game.can_undo(), "두 번째 패는 못 돌려놓아요")
	check(game.is_finished, "모두 끝나면 판 끝")
	check(game.last_result["winners"] == [1], "패 2장 가진 사람이 이김")
	check(game.last_result["results"][0]["score"] < 0, "패 1장은 족보 없음")

	# 새 홀이면 멀리건이 다시 차요. 아무도 2장을 못 가지면 다시 하기
	game.start_round()
	check(game.mulligan_left() == 2 and game.mulligans.left(1) == 2, "새 홀에는 모두 다시 2번")
	for i in range(6):
		game.on_miss()
	check(game.is_finished and game.last_result["redeal"], "아무도 2장을 못 가지면 다시 해요")
	for chances in [0, 1, 3]:
		game.chances = chances
		game.start_round()
		for i in chances:
			check(not game.on_miss()["forfeit"], "멀리건 %d: %d번째는 다시 쳐요" % [chances, i + 1])
		check(game.on_miss()["forfeit"], "멀리건 %d번을 다 쓰면 끝" % chances)
	game.free()

	print("통과 %d개, 실패 %d개" % [passed, failed])
	if failed == 0:
		print("모두 통과!")
	quit(1 if failed > 0 else 0)
