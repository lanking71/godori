extends SceneTree
## 모니터 나누기(assign_screens) 시험. 실행: godot --headless -s tests/test_display_settings.gd

var passed := 0
var failed := 0


func check(name: String, got, want) -> void:
	if got == want:
		passed += 1
	else:
		failed += 1
		print("실패: %s  받은 값 %s  원한 값 %s" % [name, got, want])


func _initialize() -> void:
	var a := Rect2i(0, 0, 1920, 1080)      # 주 모니터 (터치)
	var b := Rect2i(1920, 0, 1920, 1080)   # 프로젝터
	var c := Rect2i(3840, 0, 1080, 1920)   # 세로 모니터
	var none := Rect2i()
	# 자리·크기가 똑같으면 그 모니터
	check("그대로", DisplaySettings.assign_screens([[1, b], [2, c], [0, a]], [a, b, c]), [1, 2, 0])
	# 재부팅해서 번호가 바뀌어도 자리로 다시 찾아요
	check("번호 바뀜", DisplaySettings.assign_screens([[1, b], [2, c], [0, a]], [c, a, b]), [2, 0, 1])
	# 두 창이 같은 모니터를 원하면 겹치지 않게 나눠요
	check("겹침 막기", DisplaySettings.assign_screens([[1, none], [1, none], [1, none]], [a, b, c]), [1, 0, 2])
	# 터치 모니터를 뺐으면: 터치 메뉴는 남는 모니터가 없어서 -1
	check("모니터 2개", DisplaySettings.assign_screens([[1, b], [0, c], [2, a]], [c, b]), [1, 0, -1])
	# 모니터가 1개뿐이면 매트와 진행이 같이 써요
	check("모니터 1개", DisplaySettings.assign_screens([[1, b], [0, a]], [a]), [0, 0])
	# 크기가 같은 모니터가 둘이면 자리로만 찾아요 (자리가 바뀌면 저장된 번호)
	check("같은 크기 둘", DisplaySettings.assign_screens([[1, Rect2i(5000, 0, 1920, 1080)], [2, c]], [a, b, c]), [1, 2])
	# fixed_for: 터치 메뉴를 매트와 같은 모니터로 고르면 자동(남는 모니터)으로
	var d := DisplaySettings.new()
	d.mat_screen = 1
	d.main_screen = 0
	d.control_screen = 1
	check("터치=매트면 자동", d.fixed_for(3).control_screen, 2)
	d.control_screen = DisplaySettings.CONTROL_AUTO
	check("자동 모니터 2개면 안 띄움", d.fixed_for(2).control_screen, DisplaySettings.CONTROL_OFF)
	d.mat_screen = 2
	d.main_screen = 1
	check("없는 매트 모니터가 진행과 안 겹치게", d.fixed_for(2).mat_screen, 0)
	print("통과 %d개, 실패 %d개" % [passed, failed])
	if failed == 0:
		print("모두 통과!")
	quit(1 if failed > 0 else 0)
