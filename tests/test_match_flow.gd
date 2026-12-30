extends SceneTree
## 처음 메뉴 → 경기 → 멀리건 → 공의 길 → 홀 결과 → 우승까지 진짜 장면으로 끝까지 해 봐요.
## 실행: godot --headless -s res://tests/test_match_flow.gd

var passed := 0
var failed := 0


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  실패: ", label)


func _initialize() -> void:
	_run.call_deferred()


func until(condition: Callable, label: String, seconds := 60.0) -> void:
	var left := seconds
	while not condition.call() and left > 0.0:
		await process_frame
		left -= root.get_process_delta_time()
	check(left > 0.0, "기다림: " + label)


func _closed(main: Node) -> Card:
	for card: Card in main.deck.cards:
		if not card.is_removed and not card.is_face_up:
			return card
	return null


func putt(main: Node, point: Vector2) -> void:
	main.input_source.report_track_started("시험")
	main.input_source.report_ball_moved(point - Vector2(200, 0), "시험")
	main.input_source.report_ball_moved(point, "시험")
	main.input_source.report_ball_path(PackedVector2Array([point - Vector2(200, 0), point]), "시험")
	main.input_source.report_ball_stop(point, "시험")


func _run() -> void:
	Engine.time_scale = 12.0
	Engine.max_fps = 0
	var tmp := ProjectSettings.globalize_path("user://").path_join("flow_%d" % Time.get_ticks_usec())
	SettingsStore.configure(tmp.path_join("settings"), tmp.path_join("user"))
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main.voice_bank.set_enabled(false)
	main.announcer.enabled = false
	check(main.start_menu.visible and main.start_menu.mulligans == 2, "처음 메뉴의 멀리건은 2번에 불이 켜져요")
	check(not main.input_source.accepting, "메뉴에서는 공을 안 받아요")
	main._apply_layout(false)  # 가로 화면으로 시작해요
	var far := Vector2(main.mat_window.mat_size) * Vector2(0.03, 0.5)
	check(main.deck.card_at(far) == null, "빈 곳 자리")

	main._begin_match({"players": ["penguin", "octopus"], "count": 2, "holes": 9, "level": 0, "mulligans": 1})
	check(main.game.players[1]["name"] == "문어" and main.effects.seats.visible, "선수 카드가 나와요")
	await until(func(): return main.input_source.accepting, "패 돌리기")

	# 빗나가면 저절로 멀리건 1번, 매트의 길은 바로 지워요
	putt(main, far)
	check(main.ball_trail.points.is_empty(), "결과가 나오면 매트의 길이 바로 없어져요")
	check(main.game.current_index == 0 and main.game.mulligan_left() == 0, "저절로 1번 쓰고 같은 사람이 다시")
	check(main._shown == 0, "차례 카드도 그대로")
	# 첫 패
	var card := _closed(main)
	putt(main, card.position)
	check(not main.input_source.accepting, "뒤집는 동안은 공을 안 받아요")
	await until(func(): return main.input_source.accepting, "첫 패 공개")
	check(card.is_removed and main.game.players[0]["cards"] == [card], "패를 가져가요")
	check(not main._can_mulligan(), "멀리건을 다 썼으면 버튼이 꺼져요")
	# 멀리건이 없을 때 빗나가면 다음 사람
	putt(main, far)
	await until(func(): return main._shown == 1 and main.input_source.accepting, "다음 사람")
	# 둘째 사람: 첫 패를 멀리건으로 돌려놓기
	card = _closed(main)
	putt(main, card.position)
	await until(func(): return main.input_source.accepting, "둘째 사람 첫 패")
	main._process(0.0)
	check(main._can_mulligan() and not main.mulligan_button.disabled, "첫 패 뒤에는 멀리건 버튼이 켜져요")
	main.input_source.report_track_started("시험")
	check(not main._can_mulligan(), "공이 구르는 동안은 못 써요")
	main.input_source.report_track_cancelled("시험")
	main._use_mulligan()
	check(not card.is_removed and card.visible and main.game.players[1]["cards"].is_empty(), "패가 매트로 돌아와요")
	await until(func(): return not card.is_face_up and not card.is_flipping, "다시 엎기")
	for i in 2:
		await until(func(): return main.input_source.accepting, "%d번째 패 차례" % (i + 1))
		putt(main, _closed(main).position)
	await until(func(): return main.effects.cards.mode == "card", "홀 결과")
	check(main.tournament.total_of(1) == 1 and main.tournament.total_of(0) == 0, "이긴 사람만 +1")
	check(main.tournament.hands[0][0] == "-" and main.tournament.hands[1][0] != "", "족보 이름을 적어요")
	var cell: Dictionary = main._seat_cells(1)[0][0]
	check(cell.won and cell.cards.size() == 2 and not cell.has("hand"), "끝난 홀 칸에는 글자 대신 패 2장")
	cell = main._seat_cells(0)[0][0]
	check(not cell.won and cell.cards.size() == 1, "1장만 가진 사람은 1장")
	check(main._hole_card().players[1].wins == [0], "이긴 홀에 금색 동그라미")
	main._open_rules()
	check(main._guide_open() and main.input_source.blocked, "규칙을 보는 동안 공을 안 받아요")
	main._close_guide()
	check(not main.input_source.blocked, "닫으면 이어서")
	main._finish_hole_card()
	check(main.tournament.hole == 2 and main.game.current_index == 1, "다음 홀은 이긴 사람부터")
	check(main.game.mulligans.left(0) == 1 and main.game.mulligans.left(1) == 1, "새 홀에는 멀리건이 다시 차요")

	main._apply_layout(true)  # 여기부터는 세로 화면으로
	check(main.effects.header.visible and not main.effects.seats.visible, "세로 화면은 차례 카드")
	# 나머지 홀: 모두 패 2장씩. "다시 해요" 가 나와도 끝까지 가야 해요
	var guard := 0
	while not main._match_over and guard < 200:
		guard += 1
		await until(func(): return main.input_source.accepting or main.effects.cards.mode == "card" or main._match_over, "%d홀" % main.tournament.hole)
		if main.effects.cards.mode == "card":
			main._finish_hole_card()
		elif main.input_source.accepting:
			putt(main, _closed(main).position)
			await process_frame
		if failed > 0:
			break
	check(main._match_over and main.effects.cards.mode == "champion", "9홀 뒤 우승 화면")
	main._process(0.0)
	check(main.restart_button.visible and main.quit_button.visible, "우승 화면에는 정면에도 버튼이 보여요")
	main._apply_layout(false)
	main._restart()
	check(main.tournament.hole == 1 and main.tournament.total_of(1) == 0 and not main._match_over, "다시 하기 = 같은 사람, 1홀부터")
	main._quit_match()
	check(not main.start_menu.visible, "그만두기는 한 번으로는 안 돼요")
	main._quit_match()
	check(main.start_menu.visible, "두 번 누르면 처음 메뉴")
	await process_frame  # 창이 하던 일을 마친 다음에 지워요
	main.queue_free()
	await process_frame
	await process_frame
	SettingsStore.reset()
	SettingsStore._remove_dir(tmp)
	print("통과 %d개, 실패 %d개" % [passed, failed])
	if failed == 0:
		print("모두 통과!")
	quit(1 if failed > 0 else 0)
