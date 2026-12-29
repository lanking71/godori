extends SceneTree
## 섯다 장면(main.tscn)에 런처 연결이 잘 붙었나 시험해요.
## 쪽지 없이는 🏠 버튼이 없고, 있으면 보여요. 3분 세기는 처음 메뉴가 보일 때만이에요.
## 실행: godot --headless -s res://tests/test_launcher_main.gd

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


func _make_main() -> Node:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	return main


func _run() -> void:
	# 1) 쪽지 없음: 예전과 똑같아요
	LauncherLink.force_for_test(0)
	var main := _make_main()
	await process_frame
	check(main.start_menu.home_button == null, "쪽지 없으면 처음 메뉴 🏠 버튼이 없어요")
	check(main.home_button == null, "쪽지 없으면 축하 화면 🏠 버튼이 없어요")
	check(main.launcher_idle == null, "쪽지 없으면 3분 세기가 없어요")
	main.free()
	await process_frame

	# 2) 쪽지 있음
	LauncherLink.reset_for_test()
	LauncherLink.force_for_test(1)
	main = _make_main()
	await process_frame
	var menu_home: Button = main.start_menu.home_button
	check(menu_home != null and menu_home.is_visible_in_tree(), "처음 메뉴에 🏠 버튼이 보여요")
	if menu_home != null:
		check(menu_home.size.y >= 100, "처음 메뉴 🏠 높이 100 이상: %s" % menu_home.size)
		for button in [main.rules_button, main.guide_button, main.settings_button]:
			check(not menu_home.get_global_rect().intersects(button.get_global_rect()), "🏠 와 %s 가 안 겹쳐요" % button.text)
	check(main.home_button != null and not main.home_button.visible, "축하 화면 버튼은 평소엔 숨어 있어요")
	check(main.launcher_idle != null, "3분 세기가 붙어요")
	# 3분 세기는 처음 메뉴가 보일 때만
	if main.launcher_idle != null:
		check(main.start_menu.visible and bool(main.launcher_idle.menu_showing.call()), "처음 메뉴가 보이면 세요")
		main.start_menu.visible = false
		check(not bool(main.launcher_idle.menu_showing.call()), "게임 중(메뉴가 꺼지면)에는 안 세요")
		main.start_menu.visible = true
	# 우승 화면에서만 🏠 버튼
	main.start_menu.hide()
	main._match_over = true
	main._place_buttons()
	check(main.home_button.visible and main.home_button.size.y >= 100, "우승 화면에서 🏠 버튼이 보여요")
	main._match_over = false
	main._place_buttons()
	check(not main.home_button.visible, "경기 중에는 숨어요")
	main.free()
	await process_frame
	LauncherLink.reset_for_test()
	print("통과 %d개, 실패 %d개" % [passed, failed])
	if failed == 0:
		print("모두 통과!")
	quit(1 if failed > 0 else 0)
