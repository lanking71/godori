extends SceneTree
## 게임 규칙(GameManager) 자동 테스트: 빗나감 기회 3번 규칙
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
	check(game.tries_left() == 3, "처음 기회 3번")
	var r := game.on_miss()
	check(r["left"] == 2 and not r["forfeit"], "1번 빗나감 → 2번 남음")
	game.give_card(card(1, true))
	check(game.current_index == 0 and game.tries_left() == 2, "패를 가져가도 기회는 그대로 (한 사람 합쳐서 3번)")
	game.on_miss()
	r = game.on_miss()
	check(r["forfeit"], "3번째 빗나감 → 차례 끝")
	check(game.current_index == 1, "다음 사람 차례")
	check(game.tries_left() == 3, "다음 사람은 기회 3번")
	game.give_card(card(3, true))
	game.give_card(card(8, true))
	check(game.is_finished, "모두 끝나면 판 끝")
	check(game.last_result["winners"] == [1], "패 2장 가진 사람이 이김")
	check(game.last_result["results"][0]["score"] < 0, "패 1장은 족보 없음")

	# 아무도 2장을 못 가지면 다시 하기
	game.start_round()
	for i in range(6):
		game.on_miss()
	check(game.is_finished and game.last_result["redeal"], "아무도 2장을 못 가지면 다시 해요")
	game.free()

	print("통과 %d개, 실패 %d개" % [passed, failed])
	if failed == 0:
		print("모두 통과!")
	quit(1 if failed > 0 else 0)
