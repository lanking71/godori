extends SceneTree
## 화면 설정을 모든 게임이 같이 쓰는지(공용 파일 [screens] 칸) 자동 테스트예요.
## 진짜 설정은 건드리지 않고 임시 폴더에서만 시험해요.
## 실행: godot --headless -s res://tests/test_shared_screens.gd

var passed := 0
var failed := 0
var _tmp := ""


func _report(ok: bool, text: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  실패: ", text)


func _init() -> void:
	_tmp = ProjectSettings.globalize_path("user://").path_join("_test_screens_%d" % Time.get_ticks_msec())
	DirAccess.make_dir_recursive_absolute(_tmp)
	_test_game_b_follows_game_a()
	_test_not_shared_keys()
	_test_use_shared_off()
	_test_keeps_mat_corners()
	_test_broken_file()
	_test_outside_bundle()
	_test_status_line()
	SharedMat.override_dir = ""
	SharedMat.exe_dir_override = ""
	SettingsStore.reset()
	SettingsStore._remove_dir(_tmp)
	print("통과 %d개, 실패 %d개" % [passed, failed])
	if failed == 0:
		print("모두 통과!")
	quit(1 if failed > 0 else 0)


## 게임 하나의 settings 폴더를 새로 만들어요. 공용 폴더는 shared_dir 하나를 같이 써요.
func _game(shared_dir: String, name: String) -> void:
	SettingsStore.configure(shared_dir.get_base_dir().path_join(name).path_join("settings"),
		shared_dir.get_base_dir().path_join(name + "_user"))
	SharedMat.override_dir = shared_dir


func _shared(tag: String) -> String:
	var dir := _tmp.path_join(tag).path_join("shared")
	DirAccess.make_dir_recursive_absolute(dir)
	return dir


## 게임 A 에서 저장한 화면 설정을 게임 B 가 켜면 그대로 써요.
func _test_game_b_follows_game_a() -> void:
	var dir := _shared("follow")
	_game(dir, "a")
	var a := DisplaySettings.new()
	a.load_saved()
	a.main_orientation = DisplaySettings.ORIENT_LANDSCAPE
	a.align_trapezoid = true
	a.control_screen = DisplaySettings.CONTROL_OFF
	a.save()
	_game(dir, "b")
	var b := DisplaySettings.new()
	b.load_saved()
	_report(b.main_orientation == DisplaySettings.ORIENT_LANDSCAPE, "B 가 A 의 2번 방향(가로)을 따라가요")
	_report(b.align_trapezoid, "B 가 A 의 자동 정렬(사다리꼴)을 따라가요")
	_report(b.control_screen == DisplaySettings.CONTROL_OFF, "B 가 A 의 3번 화면(끔)을 따라가요")
	var shared := SharedMat.load_section(SharedMat.SCREENS_SECTION)
	_report(shared.has("mat_screen") and shared.has("main_screen_rect"), "공용 [screens] 에 모니터 값이 있어요")


## 시험 모드·안내 글씨는 게임마다 따로예요.
func _test_not_shared_keys() -> void:
	var dir := _shared("private")
	_game(dir, "a")
	var a := DisplaySettings.new()
	a.load_saved()
	a.test_mode = true
	a.show_info = true
	a.save()
	_game(dir, "b")
	var b := DisplaySettings.new()
	b.load_saved()
	_report(not b.test_mode, "시험 모드는 따라가지 않아요")
	_report(not b.show_info, "안내 글씨 켜기는 따라가지 않아요")


## "모든 게임 같이 쓰기" 를 끈 게임은 공용 값을 안 읽고 안 써요.
func _test_use_shared_off() -> void:
	var dir := _shared("off")
	_game(dir, "a")
	var a := DisplaySettings.new()
	a.load_saved()
	a.main_orientation = DisplaySettings.ORIENT_LANDSCAPE
	a.save()
	_game(dir, "b")
	SettingsStore.set_values("mat", {"use_shared": false})
	var b := DisplaySettings.new()
	b.load_saved()
	_report(b.main_orientation == DisplaySettings.ORIENT_PORTRAIT, "끈 게임은 공용 값을 무시해요 (세로 그대로)")
	b.align_trapezoid = true
	b.save()
	_report(not bool(SharedMat.load_section(SharedMat.SCREENS_SECTION).get("align_trapezoid", false)), "끈 게임은 공용 파일에 안 써요")


## 화면 설정을 저장해도 C 모서리([mat] 칸)는 그대로예요.
func _test_keeps_mat_corners() -> void:
	var dir := _shared("keep")
	_game(dir, "a")
	var corners := PackedVector2Array([Vector2(100, 50), Vector2(1800, 60), Vector2(1790, 1000), Vector2(110, 990)])
	SharedMat.save_values({"corners": corners, "picture": Vector2(1920, 1080), "mat_rotate_180": true, "mat_full_window": false}, "seotda")
	var a := DisplaySettings.new()
	a.load_saved()
	a.main_orientation = DisplaySettings.ORIENT_LANDSCAPE
	a.save()
	var mat := SharedMat.load_values()
	_report(not mat.is_empty() and mat["corners"] == corners, "C 모서리가 지워지지 않았어요")
	_report(not mat.is_empty() and mat["mat_rotate_180"] == true, "180도 돌림이 그대로예요")
	_report(str(mat.get("saved_by", "")) == "seotda", "매트 맞춤을 저장한 게임 이름이 그대로예요")


## 공용 파일이 깨졌으면 게임 자기 값으로 켜져요.
func _test_broken_file() -> void:
	var dir := _shared("broken")
	var file := FileAccess.open(dir.path_join(SharedMat.FILE_NAME), FileAccess.WRITE)
	file.store_string("[screens\nmain_orientation = ???")
	file = null
	_game(dir, "a")
	SettingsStore.set_values("display", {"main_orientation": DisplaySettings.ORIENT_PORTRAIT_FLIPPED})
	var a := DisplaySettings.new()
	a.load_saved()
	_report(a.main_orientation == DisplaySettings.ORIENT_PORTRAIT_FLIPPED, "깨진 파일이면 자기 값을 써요")


## 에디터·런처 묶음 밖이면 공용 파일을 안 써요.
func _test_outside_bundle() -> void:
	var dir := _shared("outside")
	_game(dir, "a")
	SharedMat.override_dir = ""
	SharedMat.exe_dir_override = dir  # games 폴더가 없는 곳 = 묶음 밖
	var a := DisplaySettings.new()
	a.load_saved()
	a.main_orientation = DisplaySettings.ORIENT_LANDSCAPE
	a.save()
	_report(SharedMat.path() == "", "묶음 밖이면 공용 경로가 없어요")
	_report(SharedMat.load_section(SharedMat.SCREENS_SECTION).is_empty(), "묶음 밖이면 아무것도 안 써요")
	SharedMat.exe_dir_override = ""


## 궤적 로그에 남기는 한 줄
func _test_status_line() -> void:
	var dir := _shared("status")
	_game(dir, "a")
	_report(SharedMat.status_line(true).contains("매트맞춤=없음"), "아직 아무것도 없을 때 '없음'")
	var a := DisplaySettings.new()
	a.load_saved()
	a.save()
	_report(SharedMat.status_line(true).contains("화면설정=("), "화면 설정을 저장하면 로그 줄에 나와요")
	_report(SharedMat.status_line(false).contains("공용=끔"), "끄면 '공용=끔'")
	_report(SharedMat.describe(true).contains("화면 설정도 같이"), "F2 안내 줄에 화면 설정도 나와요")
