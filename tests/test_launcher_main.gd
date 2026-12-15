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
	check(main.home_menu_button == null, "쪽지 없으면 처음 메뉴 🏠 버튼이 없어요")
	check(main.home_end_button == null, "쪽지 없으면 축하 화면 🏠 버튼이 없어요")
	check(main.launcher_idle == null, "쪽지 없으면 3분 세기가 없어요")
	main._place_restart_button(true)
	check(main.restart_button.text == "↻  다시 하기", "쪽지 없으면 버튼 글자가 그대로예요")
	main.free()
	await process_frame

	# 2) 쪽지 있음
	LauncherLink.reset_for_test()
	LauncherLink.force_for_test(1)
	main = _make_main()
	await process_frame
	check(main.home_menu_button != null and main.home_menu_button.get_parent() == main.start_menu, "처음 메뉴에 🏠 버튼이 붙어요")
	if main.home_menu_button != null:
		check(main.home_menu_button.size.y >= 100, "처음 메뉴 🏠 높이 100 이상")
		check(main.home_menu_button.position.x < 100 and main.home_menu_button.position.y < 100, "왼쪽 위에 있어요")
		var panel: Control = main.start_menu.get_node("Panel")
		var settings: Control = main.settings_button
		check(not Rect2(main.home_menu_button.position, main.home_menu_button.size).intersects(
				Rect2(panel.position + settings.position, settings.size)), "설정 버튼과 안 겹쳐요")
	check(main.home_end_button != null and not main.home_end_button.visible, "축하 화면 버튼은 평소엔 숨어 있어요")
	check(main.launcher_idle != null, "3분 세기가 붙어요")
	# 3분 세기는 처음 메뉴가 보일 때만
	if main.launcher_idle != null:
		check(main.start_menu.visible and bool(main.launcher_idle.menu_showing.call()), "처음 메뉴가 보이면 세요")
		main.start_menu.visible = false
		check(not bool(main.launcher_idle.menu_showing.call()), "게임 중(메뉴가 꺼지면)에는 안 세요")
		main.start_menu.visible = true
	# 축하 화면: 두 버튼
	main.restart_button.visible = true
	main._place_restart_button(true)
	check(main.restart_button.text == "↻  같은 게임 또 하기", "축하 화면 글자: " + main.restart_button.text)
	check(main.home_end_button.visible, "축하 화면에서 🏠 버튼이 보여요")
	check(main.home_end_button.size.y >= 100, "축하 화면 🏠 높이 100 이상")
	main._place_restart_button(false)
	check(not main.home_end_button.visible, "축하 화면이 아니면 다시 숨어요")
	main.free()
	await process_frame
	LauncherLink.reset_for_test()
	print("통과 %d개, 실패 %d개" % [passed, failed])
	if failed == 0:
		print("모두 통과!")
	quit(1 if failed > 0 else 0)
