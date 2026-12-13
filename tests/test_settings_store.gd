extends SceneTree
## 설정 저장 상자(SettingsStore)의 자동 테스트예요.
## 저장 위치(exe 옆 settings), 예전 설정 옮기기, 깨진 파일, 백업/되돌리기를 확인해요.
## 진짜 설정은 건드리지 않고, 임시 폴더에서만 시험해요.
## 실행: godot --headless -s res://tests/test_settings_store.gd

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
	_tmp = ProjectSettings.globalize_path("user://").path_join("_test_settings_%d" % Time.get_ticks_msec())
	DirAccess.make_dir_recursive_absolute(_tmp)
	_test_editor_mode_uses_user_dir()
	_test_basic_and_persist()
	_test_migration()
	_test_not_unwritable_fallback()
	_test_corrupt_file()
	_test_corrupt_with_bak()
	_test_weird_value()
	_test_backup_and_prune()
	_test_restore()
	_test_labels()
	SettingsStore._remove_dir(_tmp)
	SettingsStore.reset()
	print("통과 %d개, 실패 %d개" % [passed, failed])
	if failed == 0:
		print("모두 통과!")
	quit(1 if failed > 0 else 0)


## 새 시험용 폴더 이름 (settings 폴더, 예전 user 폴더)
func _fresh(tag: String) -> Array:
	var base := _tmp.path_join(tag)
	var settings := base.path_join("exe").path_join("settings")
	var user := base.path_join("user")
	DirAccess.make_dir_recursive_absolute(user)
	return [settings, user]


func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _read(path: String) -> String:
	return FileAccess.get_file_as_string(path)


## 에디터(에서 도는 이 테스트)는 user:// 를 써요
func _test_editor_mode_uses_user_dir() -> void:
	SettingsStore.reset()
	_report(SettingsStore.mode() == SettingsStore.MODE_USER, "에디터에서는 user 폴더를 써요 (%s)" % SettingsStore.mode())
	_report(SettingsStore.location() == ProjectSettings.globalize_path("user://").rstrip("/"), "위치가 user:// (%s)" % SettingsStore.location())


func _test_basic_and_persist() -> void:
	var d := _fresh("basic")
	SettingsStore.configure(d[0], d[1])
	_report(SettingsStore.mode() == SettingsStore.MODE_EXE, "exe 방식")
	_report(SettingsStore.location() == d[0], "저장 위치가 exe 옆 settings")
	_report(SettingsStore.get_value("deck", "size", 0.5) == 0.5, "없으면 기본값")
	SettingsStore.set_values("deck", {"size": 0.7, "level": 2})
	SettingsStore.set_values("mat", {"corners": [Vector2(1, 2), Vector2(3, 4)]})
	_report(FileAccess.file_exists(d[0].path_join("settings.cfg")), "settings/settings.cfg 가 생겼어요")
	_report(not FileAccess.file_exists(d[1].path_join("settings.cfg")), "예전 user 폴더에는 안 써요")
	# exe 를 새것으로 바꾼 것처럼: 프로그램 상태만 지우고 같은 settings 폴더로 다시 시작
	SettingsStore.configure(d[0], d[1])
	_report(is_equal_approx(float(SettingsStore.get_value("deck", "size", 0.5)), 0.7), "다시 시작해도 값이 남아 있어요")
	_report(int(SettingsStore.get_value("deck", "level", 0)) == 2, "다른 값도 남아 있어요")
	var corners = SettingsStore.get_value("mat", "corners", null)
	_report(corners is Array and corners.size() == 2 and corners[1] == Vector2(3, 4), "매트 모서리(Vector2 목록)도 그대로")
	# 읽어주세요.txt
	var readme: String = d[0].path_join("읽어주세요.txt")
	_report(FileAccess.file_exists(readme), "읽어주세요.txt 가 있어요")
	var text: String = _read(readme)
	_report(text.contains("지우지 마세요") and text.contains("exe") and text.contains("1.") and text.contains("3."), "읽어주세요에 쉬운 안내가 있어요")
	# 읽어주세요를 고쳐 둔 것은 덮어쓰지 않아요
	_write(readme, "내가 고침")
	SettingsStore.configure(d[0], d[1])
	_report(_read(readme) == "내가 고침", "이미 있는 읽어주세요는 덮어쓰지 않아요")


## 처음 실행: settings/ 가 비어 있고 예전 user 설정이 있으면 복사해 와요
func _test_migration() -> void:
	var d := _fresh("migrate")
	_write(d[1].path_join("settings.cfg"), "[mat]\ncorners=[Vector2(10, 20)]\n[deck]\nsize_pro=0.9\n")
	_write(d[1].path_join("display.cfg"), "[display]\nmain_screen=1\n")
	SettingsStore.configure(d[0], d[1])
	_report(FileAccess.file_exists(d[0].path_join("settings.cfg")), "예전 settings.cfg 를 복사해 왔어요")
	_report(FileAccess.file_exists(d[0].path_join("display.cfg")), "예전 display.cfg 도 복사해 왔어요")
	_report(is_equal_approx(float(SettingsStore.get_value("deck", "size_pro", 0.5)), 0.9), "옮겨 온 설정을 읽어요")
	_report(int(SettingsStore.get_value("display", "main_screen", 0)) == 1, "옛 파일(display.cfg) 값도 읽어요")
	_report(FileAccess.file_exists(d[1].path_join("settings.cfg")), "예전 파일은 지우지 않고 남겨 둬요")
	var notices := SettingsStore.take_notices()
	_report(notices.size() == 1 and "옮겨" in notices[0], "옮겼다는 안내: " + str(notices))
	# 이미 settings/ 에 설정이 있으면 예전 것으로 덮어쓰지 않아요
	SettingsStore.set_values("deck", {"size_pro": 0.55})
	_write(d[1].path_join("settings.cfg"), "[deck]\nsize_pro=0.1\n")
	SettingsStore.configure(d[0], d[1])
	_report(is_equal_approx(float(SettingsStore.get_value("deck", "size_pro", 0.5)), 0.55), "settings 에 이미 있으면 덮어쓰지 않아요")
	_report(SettingsStore.take_notices().is_empty(), "두 번째 시작에는 옮김 안내가 없어요")
	# 예전 설정이 없으면 조용히 빈 상태로 시작
	var e := _fresh("migrate_none")
	SettingsStore.configure(e[0], e[1])
	_report(SettingsStore.take_notices().is_empty() and SettingsStore.get_value("deck", "x", 3) == 3, "예전 설정이 없으면 기본값으로 조용히 시작")


## settings 폴더에 쓸 수 없으면 user 폴더로 대신 저장하고 안내해요
func _test_not_unwritable_fallback() -> void:
	var d := _fresh("fallback")
	var blocker := _tmp.path_join("fallback").path_join("blocker.txt")
	_write(blocker, "이건 폴더가 아니라 파일이에요")
	SettingsStore.configure(blocker.path_join("settings"), d[1])  # 파일 아래에는 폴더를 만들 수 없어요
	_report(SettingsStore.mode() == SettingsStore.MODE_FALLBACK, "쓸 수 없으면 fallback (%s)" % SettingsStore.mode())
	_report(SettingsStore.location() == d[1], "user 폴더로 대신해요")
	SettingsStore.set_values("deck", {"size": 0.66})
	_report(FileAccess.file_exists(d[1].path_join("settings.cfg")), "user 폴더에 저장돼요")
	_report(is_equal_approx(float(SettingsStore.get_value("deck", "size", 0.5)), 0.66), "그래도 값은 잘 읽혀요")
	var notices := SettingsStore.take_notices()
	_report(notices.size() == 1 and "쓸 수 없어서" in notices[0], "안내가 나와요: " + str(notices))
	_report("임시" in SettingsStore.describe(), "설정 화면 설명에도 임시라고 나와요")


## 설정 파일이 깨졌어요: 멈추지 않고 기본값 + 안내
func _test_corrupt_file() -> void:
	var d := _fresh("corrupt")
	SettingsStore.configure(d[0], d[1])
	_write(d[0].path_join("settings.cfg"), "[deck\nsize=== 이건 깨진 파일 ((((\n\u0000\u0001")
	var value = SettingsStore.get_value("deck", "size", 0.5)
	_report(is_equal_approx(float(value), 0.5), "깨졌으면 기본값으로 (%s)" % str(value))
	var notices := SettingsStore.take_notices()
	_report(notices.size() == 1 and "깨져서" in notices[0], "깨졌다는 안내: " + str(notices))
	_report(DirAccess.get_files_at(d[0].path_join("broken")).size() == 1, "깨진 파일을 broken 폴더로 옮겼어요")
	# 그 뒤로는 평소처럼 저장돼요
	SettingsStore.set_values("deck", {"size": 0.8})
	_report(is_equal_approx(float(SettingsStore.get_value("deck", "size", 0.5)), 0.8), "다시 저장하고 읽을 수 있어요")
	_report(SettingsStore.take_notices().is_empty(), "안내가 반복되지 않아요")
	# 아예 빈 파일
	_write(d[0].path_join("settings.cfg"), "")
	_report(SettingsStore.get_value("deck", "size", 0.5) == 0.5, "빈 파일도 기본값으로 시작")


## 직전 복사본(.bak)이 멀쩡하면 그걸로 되살려요
func _test_corrupt_with_bak() -> void:
	var d := _fresh("corrupt_bak")
	SettingsStore.configure(d[0], d[1])
	SettingsStore.set_values("deck", {"size": 0.61})
	SettingsStore.set_values("deck", {"size": 0.62})  # 두 번째 저장 때 직전 상태가 .bak 로 남아요
	_report(FileAccess.file_exists(d[0].path_join("settings.cfg.bak")), "직전 복사본(.bak)이 있어요")
	_write(d[0].path_join("settings.cfg"), "[[[[ 깨짐")
	var value = SettingsStore.get_value("deck", "size", 0.5)
	_report(is_equal_approx(float(value), 0.61), "직전 복사본으로 되살렸어요 (%s)" % str(value))
	var notices := SettingsStore.take_notices()
	_report(notices.size() == 1 and "되살렸어요" in notices[0], "되살렸다는 안내: " + str(notices))


## 값 종류가 이상하면 기본값 + 안내
func _test_weird_value() -> void:
	var d := _fresh("weird")
	SettingsStore.configure(d[0], d[1])
	SettingsStore.set_values("sound", {"voice": "이상한 글씨", "level": 2, "enabled": 1})
	_report(SettingsStore.get_value("sound", "voice", true) == true, "참/거짓 자리에 글씨가 있으면 기본값")
	_report(SettingsStore.take_notices().size() == 1, "이상한 값 안내")
	_report(SettingsStore.get_value("sound", "level", 0.5) == 2, "숫자끼리는 괜찮아요")
	_report(SettingsStore.get_value("sound", "enabled", false) == 1, "참/거짓과 숫자는 서로 괜찮아요")
	_report(SettingsStore.get_value("sound", "anything", null) == null, "기본값이 null 이면 그대로 null")
	SettingsStore.set_values("mat", {"corners": null})
	_report(SettingsStore.get_value("mat", "corners", null) == null, "null 로 지운 값도 괜찮아요")


func _test_backup_and_prune() -> void:
	var d := _fresh("backup")
	SettingsStore.configure(d[0], d[1])
	_report(SettingsStore.backup() == "", "저장된 설정이 없으면 백업하지 않아요")
	SettingsStore.set_values("deck", {"size": 0.7})
	_write(d[0].path_join("display.cfg"), "[display]\nmain_screen=1\n")
	var first := SettingsStore.backup()
	_report(first != "" and DirAccess.dir_exists_absolute(d[0].path_join("backup").path_join(first)), "백업 폴더가 생겼어요 (%s)" % first)
	_report(FileAccess.file_exists(d[0].path_join("backup").path_join(first).path_join("settings.cfg")), "백업 안에 settings.cfg")
	_report(FileAccess.file_exists(d[0].path_join("backup").path_join(first).path_join("display.cfg")), "백업 안에 display.cfg")
	_report(first.length() == 19 and first[4] == "-" and first[10] == "_", "이름이 날짜_시간 모양 (%s)" % first)
	# 13개 만들면 10개만 남아요 (같은 초에 만들어도 이름이 안 겹쳐요)
	for i in range(12):
		SettingsStore.backup()
	var names := SettingsStore.list_backups()
	_report(names.size() == SettingsStore.MAX_BACKUPS, "최근 10개만 남아요 (%d)" % names.size())
	_report(not (first in names), "제일 오래된 것은 지워졌어요")
	var sorted := names.duplicate()
	sorted.sort()
	sorted.reverse()
	_report(names == sorted, "새것부터 나열돼요")


func _test_restore() -> void:
	var d := _fresh("restore")
	SettingsStore.configure(d[0], d[1])
	SettingsStore.set_values("deck", {"size": 0.5, "extra": 1})
	_write(d[0].path_join("display.cfg"), "[display]\nmain_screen=1\n")
	var saved := SettingsStore.backup()
	SettingsStore.set_values("deck", {"size": 0.9})
	DirAccess.remove_absolute(d[0].path_join("display.cfg"))
	var before := SettingsStore.list_backups().size()
	var err := SettingsStore.restore(saved)
	_report(err == "", "되돌리기 성공 (%s)" % err)
	_report(is_equal_approx(float(SettingsStore.get_value("deck", "size", 0.0)), 0.5), "값이 되돌아왔어요")
	_report(int(SettingsStore.get_value("display", "main_screen", 0)) == 1, "지워진 파일도 되돌아왔어요")
	var names := SettingsStore.list_backups()
	_report(names.size() == before + 1, "되돌리기 직전 설정이 자동 백업돼요 (%d → %d)" % [before, names.size()])
	var auto := ""
	for n in names:
		if n.contains(SettingsStore.AUTO_SUFFIX):
			auto = n
	_report(auto != "", "자동 백업 이름에 '복원전' 이 붙어요")
	var notices := SettingsStore.take_notices()
	_report(notices.size() == 1 and "되돌렸어요" in notices[0], "되돌렸다는 안내")
	# 자동 백업으로 다시 돌아갈 수 있어요
	_report(SettingsStore.restore(auto) == "", "자동 백업으로 다시 되돌리기")
	_report(is_equal_approx(float(SettingsStore.get_value("deck", "size", 0.0)), 0.9), "후회해도 돌아갈 수 있어요")
	# 잘못된 요청
	_report(SettingsStore.restore("") != "", "이름이 없으면 거절")
	_report(SettingsStore.restore("없는백업") != "", "없는 백업이면 거절")
	_report(SettingsStore.restore("../..") != "", "폴더 밖으로 나가는 이름은 거절")
	# 깨진 백업은 거절하고 지금 설정은 그대로
	var broken_name := "2020-01-01_00-00-00"
	_write(d[0].path_join("backup").path_join(broken_name).path_join("settings.cfg"), "[[[깨짐")
	_report(SettingsStore.restore(broken_name) != "", "깨진 백업은 거절")
	_report(is_equal_approx(float(SettingsStore.get_value("deck", "size", 0.0)), 0.9), "거절하면 지금 설정은 그대로")


func _test_labels() -> void:
	_report(SettingsStore.backup_label("2026-12-13_14-05-09") == "2026-12-13 14:05:09", "이름 → 보기 좋은 글씨")
	_report("자동 백업" in SettingsStore.backup_label("2026-12-13_14-05-09_복원전"), "자동 백업 표시")
	_report(SettingsStore.backup_label("2026-12-13_14-05-09_02") == "2026-12-13 14:05:09", "번호 붙은 이름도 보기 좋게")
