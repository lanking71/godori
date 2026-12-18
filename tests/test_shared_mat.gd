extends SceneTree
## 매트 맞춤 공용 파일(SharedMat + MatMapping 불러오기 순서)의 자동 테스트예요.
## 진짜 설정은 건드리지 않고, 임시 폴더에서만 시험해요.
## 실행: godot --headless -s res://tests/test_shared_mat.gd

var passed := 0
var failed := 0
var _tmp := ""

const CORNERS := [Vector2(100, 50), Vector2(1800, 60), Vector2(1790, 1000), Vector2(110, 990)]


func _report(ok: bool, text: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  실패: ", text)


func _init() -> void:
	_tmp = ProjectSettings.globalize_path("user://").path_join("_test_shared_%d" % Time.get_ticks_msec())
	DirAccess.make_dir_recursive_absolute(_tmp)
	_test_save_and_load()
	_test_scaling()
	_test_create_from_own()
	_test_shared_wins()
	_test_use_shared_off()
	_test_broken_file()
	_test_outside_bundle()
	_test_save_keeps_old_circle()
	SharedMat.override_dir = ""
	SharedMat.exe_dir_override = ""
	SettingsStore.reset()
	SettingsStore._remove_dir(_tmp)
	print("통과 %d개, 실패 %d개" % [passed, failed])
	if failed == 0:
		print("모두 통과!")
	quit(1 if failed > 0 else 0)


## 시험 하나마다 새 폴더: 게임 자기 settings 와 공용 settings 를 따로 만들어요.
func _fresh(tag: String) -> String:
	var base := _tmp.path_join(tag)
	var shared_dir := base.path_join("shared")
	DirAccess.make_dir_recursive_absolute(shared_dir)
	SettingsStore.configure(base.path_join("game").path_join("settings"), base.path_join("user"))
	SharedMat.override_dir = shared_dir
	SharedMat.exe_dir_override = ""
	return shared_dir.path_join(SharedMat.FILE_NAME)


func _corners(scale := 1.0) -> PackedVector2Array:
	var result := PackedVector2Array()
	for point in CORNERS:
		result.append(point * scale)
	return result


func _same(a: PackedVector2Array, b: PackedVector2Array) -> bool:
	if a.size() != b.size():
		return false
	for i in range(a.size()):
		if a[i].distance_to(b[i]) > 0.05:
			return false
	return true


func _values(picture := Vector2(1920, 1080), scale := 1.0) -> Dictionary:
	return {
		"corners": _corners(scale), "picture": picture, "start_circle": Vector3(500, 900, 200),
		"mat_rotate_180": true, "mat_full_window": true,
	}


## 임시 폴더에 저장 → 읽기 값이 같음
func _test_save_and_load() -> void:
	var file := _fresh("basic")
	_report(SharedMat.load_values().is_empty(), "파일이 없으면 빈 값")
	_report(SharedMat.save_values(_values(), "seotda"), "저장 성공")
	_report(FileAccess.file_exists(file), "공용 파일이 생겼어요")
	_report(not FileAccess.file_exists(file + ".tmp"), ".tmp 는 남지 않아요")
	var v := SharedMat.load_values()
	_report(_same(v["corners"], _corners()), "corners 같음")
	_report(v["start_circle"] == Vector3(500, 900, 200), "start_circle 같음")
	_report(v["mat_rotate_180"] == true, "rotate 같음")
	_report(v["mat_full_window"] == true, "full_window 같음")
	_report(v["saved_by"] == "seotda", "저장한 게임 이름")
	_report(SharedMat.describe().contains("seotda"), "describe 에 게임 이름 (%s)" % SharedMat.describe())
	_report(SharedMat.save_values(_values(), "bowling"), "두 번째 저장")
	_report(FileAccess.file_exists(file + ".bak"), "쓰기 전 .bak 복사")


## picture 1280×720 으로 저장 → 1920×1080 에서 읽으면 모서리가 1.5배
func _test_scaling() -> void:
	_fresh("scale")
	SharedMat.save_values(_values(Vector2(1280, 720)), "seotda")
	var m := MatMapping.new(Vector2(1920, 1080))
	_report(m.load_saved(), "공용에서 불러옴")
	_report(_same(m.corners, _corners(1.5)), "모서리가 1.5배 (%s)" % [m.corners])
	_report(m.shared_applied, "shared_applied 켜짐")
	_report(m.rotate_180 and m.full_window, "돌림·그림 전체도 따라와요")
	_report(m.start_circle() == Vector3(500, 900, 200), "출발 원도 따라와요")
	# 이 게임 settings 에도 복사돼요
	var own = SettingsStore.get_value("mat", "corners", null)
	_report(own is PackedVector2Array and _same(own, _corners(1.5)), "자기 settings 에도 복사")


## 공용 없음 + 자기 값 있음 → 공용 파일이 생김
func _test_create_from_own() -> void:
	var file := _fresh("create")
	SettingsStore.set_values("mat", {"corners": _corners(), "start_circle": Vector3(400, 800, 150)})
	SettingsStore.set_values("display", {"mat_rotate_180": true})
	var m := MatMapping.new(Vector2(1920, 1080))
	_report(m.load_saved(), "자기 값을 불러옴")
	_report(FileAccess.file_exists(file), "공용 파일이 새로 생겼어요")
	var v := SharedMat.load_values()
	_report(not v.is_empty() and _same(v["corners"], _corners()), "공용에 자기 모서리가 들어감")
	_report(not v.is_empty() and v["mat_rotate_180"] == true, "돌림 값도 들어감")
	_report(not m.shared_applied, "자기 값을 쓴 거라 shared_applied 는 꺼짐")
	# 맞춘 게 아무것도 없으면 공용 파일을 만들지 않아요
	var empty_file := _fresh("create_none")
	var m2 := MatMapping.new(Vector2(1920, 1080))
	_report(not m2.load_saved() and not FileAccess.file_exists(empty_file), "아무 값도 없으면 기본 자리, 파일도 안 만듦")


## 공용 있음 + 자기 값 다름 → 공용 값을 씀
func _test_shared_wins() -> void:
	_fresh("wins")
	SharedMat.save_values(_values(), "seotda")
	SettingsStore.set_values("mat", {"corners": _corners(0.5)})
	var m := MatMapping.new(Vector2(1920, 1080))
	m.load_saved()
	_report(_same(m.corners, _corners()), "공용 값을 썼어요")


## use_shared 꺼짐 → 공용 파일 무시
func _test_use_shared_off() -> void:
	var file := _fresh("off")
	SharedMat.save_values(_values(), "seotda")
	SettingsStore.set_values("mat", {"use_shared": false, "corners": _corners(0.5)})
	var m := MatMapping.new(Vector2(1920, 1080))
	m.load_saved()
	_report(_same(m.corners, _corners(0.5)), "꺼져 있으면 자기 값")
	_report(not m.shared_applied, "shared_applied 꺼짐")
	m.save()  # 저장해도 공용 파일은 그대로
	var v := SharedMat.load_values()
	_report(_same(v["corners"], _corners()), "꺼져 있으면 공용 파일에 쓰지 않아요")
	_report(file != "", "경로 확인")
	_report(SharedMat.describe(false) == "이 게임만 따로 맞춤 사용 중", "describe(꺼짐)")


## 깨진 공용 파일 → 멈추지 않고 자기 값 사용
func _test_broken_file() -> void:
	var file := _fresh("broken")
	var f := FileAccess.open(file, FileAccess.WRITE)
	f.store_string("[mat\nthis is { not valid ]]]")
	f.close()
	SettingsStore.set_values("mat", {"corners": _corners(0.5)})
	_report(SharedMat.load_values().is_empty(), "깨진 파일은 빈 값")
	var m := MatMapping.new(Vector2(1920, 1080))
	_report(m.load_saved(), "깨져도 멈추지 않고 불러옴")
	_report(_same(m.corners, _corners(0.5)), "자기 값을 썼어요")
	# 모서리가 3개뿐인 파일도 깨진 걸로 봐요
	var cfg := ConfigFile.new()
	cfg.set_value("mat", "corners", PackedVector2Array([Vector2.ZERO, Vector2.ONE, Vector2(2, 2)]))
	cfg.set_value("mat", "picture", Vector2(1920, 1080))
	cfg.save(file)
	_report(SharedMat.load_values().is_empty(), "모서리가 모자라면 빈 값")


## 묶음 밖(games 폴더 없음) → path() 가 ""
func _test_outside_bundle() -> void:
	SharedMat.override_dir = ""
	var root := _tmp.path_join("bundle")
	var exe_dir := root.path_join("games").path_join("seotda")
	DirAccess.make_dir_recursive_absolute(exe_dir)
	SharedMat.exe_dir_override = exe_dir
	_report(SharedMat.path() == root.path_join("settings").path_join(SharedMat.FILE_NAME),
		"묶음 안: ..\\..\\settings\\mat_shared.cfg (%s)" % SharedMat.path())
	var loose := _tmp.path_join("loose").path_join("some").path_join("game")
	DirAccess.make_dir_recursive_absolute(loose)
	SharedMat.exe_dir_override = loose
	_report(SharedMat.path() == "", "games 폴더가 없으면 path() 는 빈 글자")
	_report(SharedMat.describe().contains("묶음 밖"), "describe(묶음 밖)")
	SharedMat.exe_dir_override = ""  # 에디터에서 도는 테스트라 이때도 빈 글자예요
	_report(SharedMat.path() == "", "에디터에서는 path() 가 빈 글자")
	_report(not SharedMat.save_values(_values(), "x"), "묶음 밖에서는 저장하지 않아요")


## 출발 원을 안 옮긴 게임이 저장해도 다른 게임이 옮겨 둔 출발 원은 남아요
func _test_save_keeps_old_circle() -> void:
	_fresh("keep")
	SharedMat.save_values(_values(), "seotda")
	var m := MatMapping.new(Vector2(1920, 1080))
	m.set_corners(_corners(0.9))
	m.save()
	var v := SharedMat.load_values()
	_report(_same(v["corners"], MatMapping.rounded_corners(_corners(0.9))), "새 모서리가 저장돼요")
	_report(v.get("start_circle", Vector3.ZERO) == Vector3(500, 900, 200), "예전 출발 원이 남아요")
