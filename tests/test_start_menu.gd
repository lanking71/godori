extends SceneTree
## 처음 메뉴: 고르기, 기억하기, 버튼 자리, 고른 값이 게임으로 가는지.
## 실행: godot --headless --path . -s res://tests/test_start_menu.gd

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


func _run() -> void:
	var tmp := ProjectSettings.globalize_path("user://").path_join("start_menu_%d" % OS.get_process_id())
	SettingsStore.configure(tmp.path_join("settings"), tmp.path_join("user"))
	SharedMat.override_dir = tmp.path_join("shared")
	SettingsStore.set_values("display", {"test_mode": true, "control_screen": -1, "main_orientation": 1})
	await _check_menu()
	await process_frame
	check(Node.get_orphan_node_ids().is_empty(), "끌 때 남는 노드가 없어요")
	SharedMat.override_dir = ""
	SettingsStore.reset()
	SettingsStore._remove_dir(tmp)
	print("처음 메뉴 검사 통과 %d개, 실패 %d개" % [passed, failed])
	quit(int(failed > 0))


func _open():
	var main = load("res://scenes/main.tscn").instantiate()
	main.get_node("MatWindow/InputSource/GolfTrackerClient").set_process(false)
	root.add_child(main)
	await process_frame
	await process_frame
	return main


func _check_menu() -> void:
	var main = await _open()
	var menu: SutdaMenu = main.start_menu
	check(main.get_window().title == "섯다", "창 이름은 섯다")
	check(menu.visible and not main.input_source.accepting, "켜면 처음 메뉴부터. 공은 안 받아요")
	check(menu.count == 2 and menu.holes == 9 and menu.level == 0 and menu.mulligans == 2, "처음 값 (멀리건 2번)")
	check(menu.count_choice.buttons.size() == 4 and menu.mulligan_picker.buttons.size() == 4, "1~4명, 멀리건 X·1·2·3")
	check(menu.mulligan_picker.buttons[1].size.x > 50, "켜자마자 멀리건 동그라미가 보여요")
	menu.count_choice.buttons[2].pressed.emit()
	menu.hole_choice.buttons[1].pressed.emit()
	menu.level_choice.buttons[2].pressed.emit()
	check(main.deck.level == 2, "난이도를 누르면 매트 패 크기가 바로 바뀌어요")
	menu.mulligan_picker.buttons[0].pressed.emit()
	check(menu.card_view == 0 and menu.view_choice.buttons.size() == 2, "패 보기: 처음 값은 몇 초만 보기")
	menu.view_choice.buttons[1].pressed.emit()
	for id in ["seal", "crab", "whale", "turtle"]:
		check(menu.start_button.disabled == (menu.picked.size() < 3), "다 골라야 시작")
		menu.toggle(id)
	check(menu.picked == ["seal", "crab", "whale"], "인원만큼만")
	for step in [[true, false], [false, false], [false, true]]:
		_check_places(main, step[0], step[1])
	menu.start_button.pressed.emit()
	check(not menu.visible and main.game.players.size() == 3 and main.game.players[2]["name"] == Characters.name_of("whale"), "고른 친구가 게임으로")
	check(main.tournament.holes_total == 18 and main.deck.level == 2 and main.game.mulligans.total == 0 and main.deck.keep_open, "고른 값이 게임으로")
	check(not main.mulligan_button.visible, "멀리건 X 면 멀리건 버튼이 없어요")
	for portrait in [true, false]:
		main._apply_layout(portrait)
		main._open_rules()
		check(main.rules.is_open and main.rules.text_fits(), "규칙 창 글이 안 잘려요 (세로 %s)" % portrait)
		main._close_guide()
		check(main.effects.seats.visible != portrait, "세로 %s 배치" % portrait)
	for chances in 4:
		main._choice.mulligans = chances
		main._open_rules()
		check(main.rules.text_fits(), "멀리건 %d 규칙 글" % chances)
		main._close_guide()
	main.show_start_menu()
	check(menu.count == 3 and menu.holes == 18 and menu.level == 2 and menu.mulligans == 0 and menu.card_view == 1 and menu.picked.is_empty(), "값은 기억하고 캐릭터는 새로")
	main.queue_free()
	await process_frame


func _check_places(main, touch: bool, portrait: bool) -> void:
	var menu: SutdaMenu = main.start_menu
	main._control_on = touch
	var screen := Vector2(1080, 1920) if portrait else Vector2(1920, 1080)
	main._portrait = portrait
	main._screen = screen
	main._place_buttons()
	var parts: Array = [menu.count_choice, menu.hole_choice, menu.level_choice, menu._mull_card, menu.view_choice, menu.start_button] + menu.character_buttons
	var boxes: Array = parts.map(func(part): return Rect2(menu.panel.position + part.position * menu.panel.scale, part.size * menu.panel.scale))
	for button in [main.rules_button, main.guide_button, main.settings_button]:
		boxes.append(button.get_rect())
	var name := "터치" if touch else ("세로" if portrait else "정면")
	for a in boxes.size():
		check(Rect2(Vector2.ZERO, screen).encloses(boxes[a]), "%s 화면 안 %d" % [name, a])
		for b in a:
			check(not boxes[a].intersects(boxes[b]), "%s 안 겹쳐요 %d, %d" % [name, a, b])
	var right: Control = menu.view_choice if touch else menu._mull_card  # 터치 창은 멀리건 오른쪽에 패 보기
	check(menu.start_button.position.x == menu._mull_card.position.x and is_equal_approx(menu.start_button.get_rect().end.x, right.get_rect().end.x), "시작과 멀리건 줄의 양쪽 끝이 같아요")
	check(menu._mull_card.position.y > menu.character_buttons[-1].get_rect().end.y, "멀리건은 캐릭터 아래")
	main._control_on = false
	main._portrait = false
	main._screen = Vector2(1920, 1080)
