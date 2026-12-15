extends SceneTree
## 런처 연결(LauncherLink, LauncherIdle)과 launcher/game.json 견본 시험이에요.
## 실행: godot --headless -s res://tests/test_launcher_link.gd

## game.json 에 꼭 있어야 하는 칸 (tools/check_game_json.py 의 REQUIRED 와 같아요)
const REQUIRED := ["id", "name", "exe", "category", "players"]

var passed := 0
var failed := 0
var _order: Array[String] = []


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  실패: ", label)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_no_flag()
	_test_with_flag()
	_test_idle_advance()
	_test_quit_order()
	_test_game_json()
	LauncherLink.reset_for_test()
	print("통과 %d개, 실패 %d개" % [passed, failed])
	if failed == 0:
		print("모두 통과!")
	quit(1 if failed > 0 else 0)


## 쪽지가 없을 때: 버튼도 감시자도 없어요
func _test_no_flag() -> void:
	LauncherLink.force_for_test(0)
	check(not LauncherLink.from_launcher(), "쪽지 없음")
	var parent := Control.new()
	check(LauncherLink.add_home_button(parent, Rect2(0, 0, 400, 120)) == null, "쪽지 없으면 버튼이 null")
	check(parent.get_child_count() == 0, "쪽지 없으면 아무것도 안 붙어요")
	var host := Node.new()
	check(LauncherLink.watch_idle(host, func() -> bool: return true) == null, "쪽지 없으면 시간을 안 세요 (null)")
	check(host.get_child_count() == 0, "쪽지 없으면 감시자가 안 붙어요")
	parent.free()
	host.free()


## 쪽지가 있을 때: 큰 버튼이 parent 에 붙어요
func _test_with_flag() -> void:
	LauncherLink.force_for_test(1)
	check(LauncherLink.from_launcher(), "쪽지 있음")
	var parent := Control.new()
	var button := LauncherLink.add_home_button(parent, Rect2(10, 20, 400, 120))
	check(button != null and button.get_parent() == parent, "버튼이 parent 에 붙어요")
	if button != null:
		check(button.text.contains("다른 게임 고르기"), "버튼 글자: " + button.text)
		check(button.get_theme_font_size("font_size") >= 40, "글자 크기 40 이상")
		check(button.size.y >= 100, "높이 100 이상")
	var host := Node.new()
	var idle := LauncherLink.watch_idle(host, func() -> bool: return true, 5.0)
	check(idle != null and idle.get_parent() == host and is_equal_approx(idle.seconds, 5.0), "감시자가 붙어요")
	check(is_equal_approx(LauncherLink.IDLE_SECONDS, 180.0), "기본은 180초")
	parent.free()
	host.free()


## 시간 세기: 179초는 아직, 180초에 한 번만, 안 보이거나 만지면 0 부터
func _test_idle_advance() -> void:
	var idle := LauncherIdle.new()
	check(not idle.advance(179.0, true, false), "179초는 false")
	check(idle.advance(1.0, true, false), "180초에 true")
	check(not idle.advance(1.0, true, false), "그다음은 다시 true 가 안 나와요 (한 번만)")
	check(not idle.advance(500.0, true, false), "계속 지나도 한 번만")

	idle = LauncherIdle.new()
	check(not idle.advance(170.0, true, false), "170초")
	check(not idle.advance(100.0, false, false), "메뉴가 안 보이면 false 이고 0 으로 돌아가요")
	check(not idle.advance(179.0, true, false), "돌아간 뒤 179초는 false")
	check(idle.advance(1.0, true, false), "다시 180초에 true")

	idle = LauncherIdle.new()
	check(not idle.advance(170.0, true, false), "170초")
	check(not idle.advance(100.0, true, true), "만지면 false 이고 0 으로 돌아가요")
	check(not idle.advance(179.0, true, false), "만진 뒤 179초는 false")
	check(idle.advance(1.0, true, false), "만진 뒤 180초에 true")

	check(LauncherIdle.is_touch_event(InputEventKey.new()), "키는 만진 것")
	check(LauncherIdle.is_touch_event(InputEventMouseMotion.new()), "마우스 움직임은 만진 것")
	check(LauncherIdle.is_touch_event(InputEventMouseButton.new()), "마우스 클릭은 만진 것")
	check(LauncherIdle.is_touch_event(InputEventScreenTouch.new()), "터치는 만진 것")
	check(not LauncherIdle.is_touch_event(InputEventAction.new()), "다른 이벤트는 아니에요")
	idle.free()


## 끄는 순서: 등록한 순서대로 (하나가 안 돼도 계속) → 마지막에 끄기. 두 번 눌러도 한 번만
func _test_quit_order() -> void:
	LauncherLink.reset_for_test()
	_order.clear()
	LauncherLink.on_before_quit(func(): _order.append("설정 저장"))
	LauncherLink.on_before_quit(Callable())  # 일부러 실패하는 일 (이미 사라진 것)
	LauncherLink.on_before_quit(func(): _order.append("볼트래커 끊기"))
	LauncherLink.quit_action = func(_tree): _order.append("끄기")
	LauncherLink.quit_to_launcher(self)
	check(_order == ["설정 저장", "볼트래커 끊기", "끄기"], "등록 순서대로 하고 마지막에 끄기: " + str(_order))
	LauncherLink.quit_to_launcher(self)
	check(_order.size() == 3, "두 번 불러도 한 번만: " + str(_order))
	LauncherLink.reset_for_test()


## launcher/game.json 견본에 꼭 필요한 칸이 다 있나 (check_game_json.py 규칙)
func _test_game_json() -> void:
	var path := ProjectSettings.globalize_path("res://launcher/game.json")
	check(FileAccess.file_exists(path), "launcher/game.json 이 있어요")
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(data is Dictionary, "game.json 이 { } 모양")
	if not (data is Dictionary):
		return
	for key in REQUIRED:
		check(data.has(key) and not (data[key] is String and data[key] == "") and not (data[key] is Array and data[key].is_empty()),
				"'%s' 칸이 있어요" % key)
	for key in ["version", "added", "cover", "preview"]:
		check(data.has(key), "'%s' 칸도 있어요" % key)
	var players = data.get("players")
	check(players is Array and players.size() == 2 and int(players[0]) >= 1 and int(players[1]) >= int(players[0]), "players 는 [최소, 최대]")
	check(str(data.get("id", "")).to_lower() == str(data.get("id", "")) and not str(data.get("id", "")).contains(" "), "id 는 소문자, 띄어쓰기 없음")
	check(FileAccess.file_exists(ProjectSettings.globalize_path("res://launcher/cover.png")), "cover.png 가 있어요")
	check(FileAccess.file_exists(ProjectSettings.globalize_path("res://launcher/preview.png")), "preview.png 가 있어요")
