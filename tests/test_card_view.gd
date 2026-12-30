extends SceneTree
## 패 보기(3초만 / 계속), 정면의 큰 패, 손으로 딱! 내리치기 시험.
## 실행: godot --headless --path . -s res://tests/test_card_view.gd

var passed := 0
var failed := 0
var main: Node


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  실패: ", label)


func until(condition: Callable, label: String, seconds := 60.0) -> void:
	while not condition.call() and seconds > 0.0:
		await process_frame
		seconds -= root.get_process_delta_time()
	check(condition.call(), label)


func _initialize() -> void:
	_run.call_deferred()


func putt(point: Vector2) -> void:
	main.input_source.report_track_started("시험")
	main.input_source.report_ball_moved(point, "시험")
	main.input_source.report_ball_stop(point, "시험")


func begin(view: int, level := 0) -> void:
	main._begin_match({"players": ["penguin", "octopus"], "count": 2, "holes": 9, "level": level, "mulligans": 2, "card_view": view})
	await until(func(): return main.input_source.accepting, "패 돌리기")


func _run() -> void:
	Engine.time_scale = 10.0
	var tmp := ProjectSettings.globalize_path("user://").path_join("view_%d" % Time.get_ticks_usec())
	SettingsStore.configure(tmp.path_join("settings"), tmp.path_join("user"))
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main.voice_bank.set_enabled(false)
	main.announcer.enabled = false
	main._apply_layout(false)
	var sounds := []
	main.sounds.played.connect(func(n): sounds.append(n))

	# 3초만 보기: 다 엎고 시작해요
	check(main.deck.show_seconds == 3.0, "처음 값은 3초")
	await begin(0)
	check(main.deck.cards.all(func(c): return not c.shows_front() and not c.is_face_up), "3초만 보기: 모두 엎어요")

	# 정면의 큰 패: 무대 안에 들어가고, 공 자리와 패 자리가 맞아요
	for level in 3:
		for portrait in [false, true]:
			await begin(0, level)
			main._apply_layout(portrait)
			await process_frame
			var view: StageView = main._view()
			var size: Vector2 = main.table.card_size(view)
			var all := Rect2(view.at(main.deck.card_center_mm(0)), Vector2.ZERO)
			for i in main.deck.cards.size():
				var center: Vector2 = view.at(main.deck.card_center_mm(i))
				all = all.merge(Rect2(center - size / 2.0, size))
				var ball: Vector2 = view.at(main.deck.mapping.pixel_to_mm(main.deck.cards[i].position))
				check(ball.distance_to(center) < 1.0, "공과 패의 자리가 같아요 %d" % i)
			check(Rect2(Vector2.ZERO, view.size).encloses(all), "패가 무대 안 (난이도 %d, 세로 %s)" % [level, portrait])
			check(all.size.y > view.size.y * 0.88 or all.size.x > view.size.x * 0.9, "무대를 꽉 채워요 (난이도 %d, 세로 %s)" % [level, portrait])
	main._apply_layout(false)

	# 계속 보기: 앞면이 보여도 공으로 가져갈 수 있어요
	await begin(1)
	check(main.deck.cards.all(func(c): return c.shows_front() and not c.is_face_up), "계속 보기: 모두 앞면")
	sounds.clear()
	var card: Card = main.deck.cards[7]
	putt(card.position)
	Engine.time_scale = 1.0  # 여기는 진짜 시간으로 재요
	var hit := [0.0]
	main.reveal_spot.slapped.connect(func(): hit[0] = Time.get_ticks_usec() / 1e6, CONNECT_ONE_SHOT)
	await until(func(): return "slap" in sounds, "탁! 소리")
	var sound_at := Time.get_ticks_usec() / 1e6
	await until(func(): return hit[0] > 0.0, "손이 닿기")
	check(absf(hit[0] - sound_at - RevealSpot.SOUND_LEAD) < 0.1, "소리 속의 탁! 이 손이 닿는 순간과 맞아요")
	Engine.time_scale = 10.0
	check("slide" not in sounds, "손이 있을 때는 좌악~ 소리가 없어요")
	await until(func(): return main.input_source.accepting, "첫 패 공개")
	check(card.is_removed and main.game.players[0]["cards"] == [card], "앞면인 패도 가져가요")
	check(main.reveal_spot._rig == null and main.reveal_spot._current == null, "손과 큰 패를 치워요")
	main._use_mulligan()
	await until(func(): return not card.is_flipping, "멀리건")
	check(card.shows_front() and not card.is_face_up and card.visible, "돌려놓은 패는 앞면 그대로")
	putt(card.position)
	await until(func(): return main.input_source.accepting, "다시 가져가기")
	check(card.is_removed, "돌려놓은 패를 다시 가져가요")

	# 연출 끄기: 손 없이 예전처럼
	Fx.set_level("off")
	sounds.clear()
	putt(main.deck.cards[8].position)
	await until(func(): return "slide" in sounds, "좌악~ 소리")
	check(main.reveal_spot._rig == null, "연출 끄기면 손이 없어요")

	# 손이 내려오는 중에 다시 하기를 눌러도 남지 않아요
	Fx.set_level("normal")
	await begin(1)
	putt(main.deck.cards[3].position)
	await until(func(): return main.reveal_spot._rig != null, "손이 나와요")
	main._restart()
	await process_frame
	check(main.reveal_spot._rig == null, "다시 하기를 누르면 손도 사라져요")
	check(main.deck.is_dealing, "새로 돌려요")

	# 규칙 글이 고른 것과 같아요
	var choice := {"count": 2, "holes": 9, "mulligans": 2}
	check("3초" in main.rules_lines(choice)[0], "규칙: 3초")
	check("계속" in main.rules_lines(choice.merged({"card_view": 1}))[0], "규칙: 계속 보기")

	main.queue_free()
	await process_frame
	SettingsStore.reset()
	SettingsStore._remove_dir(tmp)
	print("패 보기 검사 통과 %d개, 실패 %d개" % [passed, failed])
	quit(int(failed > 0))
