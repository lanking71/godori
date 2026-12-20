class_name SharedMat
extends RefCounted
## 매트 맞춤(C 로 맞춘 값)을 런처 안의 모든 게임이 같이 쓰게 해 주는 공용 파일 도우미예요.
##
## 프로젝터와 매트는 하나뿐이라서 C 값도 하나만 있으면 돼요.
## 공용 파일: 런처 폴더의 settings\mat_shared.cfg
##   D:\putting_games\settings\mat_shared.cfg
##   D:\putting_games\games\seotda\seotda_putting.exe   ← 게임 exe 에서 보면 ..\..\settings\
##
## ⚠ 이 파일만은 SettingsStore 말고 ConfigFile 로 직접 열어요.
##    이유: SettingsStore 는 "게임 하나의 settings 폴더" 전용이에요. 이 파일은 여러 게임이 같이 쓰니까
##    게임 설정과 따로 두고, 쓰다가 꺼져도 안 깨지게 .tmp 에 먼저 쓰고 이름을 바꿔요.

const FILE_NAME := "mat_shared.cfg"
const SECTION := "mat"
## 화면 설정(어느 모니터에 어떤 창, 2번 방향, 자동 정렬)을 같이 쓰는 칸
const SCREENS_SECTION := "screens"
const VERSION := 1

## 시험용: 비어 있지 않으면 이 폴더를 settings 폴더로 써요. (테스트가 임시 폴더를 넣어요)
static var override_dir := ""
## 시험용: 비어 있지 않으면 OS 의 exe 폴더 대신 이 폴더를 exe 폴더로 봐요.
static var exe_dir_override := ""


## 공용 파일 경로. 런처 묶음 안(exe 폴더의 ..\..\ 에 games 폴더가 있을 때)에서만 써요.
## 에디터에서 실행하거나 묶음 밖이면 "" (그러면 예전처럼 게임 자기 settings 만 써요)
static func path() -> String:
	if override_dir != "":
		return override_dir.path_join(FILE_NAME)
	var exe_dir := exe_dir_override
	if exe_dir == "":
		if OS.has_feature("editor"):
			return ""
		exe_dir = OS.get_executable_path().get_base_dir()
	return path_for(exe_dir)


## exe 폴더를 알 때의 공용 파일 경로. 묶음 밖이면 "".
static func path_for(exe_dir: String) -> String:
	var root := exe_dir.path_join("..").path_join("..").simplify_path()
	if not DirAccess.dir_exists_absolute(root.path_join("games")):
		return ""
	return root.path_join("settings").path_join(FILE_NAME)


## 공용 값 읽기. 없거나 깨졌으면 빈 Dictionary.
## 돌려주는 키: corners, picture, mat_rotate_180, mat_full_window, saved_by, saved_at,
##              start_circle (파일에 있을 때만)
static func load_values() -> Dictionary:
	var file := path()
	if file == "" or not FileAccess.file_exists(file):
		return {}
	var cfg := ConfigFile.new()
	if cfg.load(file) != OK:
		return {}
	# 화면 설정([screens])만 있고 매트 맞춤은 아직 없는 파일일 수도 있어요
	if not cfg.has_section_key(SECTION, "corners") or not cfg.has_section_key(SECTION, "picture"):
		return {}
	var corners = cfg.get_value(SECTION, "corners")
	if not (corners is PackedVector2Array) or corners.size() != 4:
		return {}
	for point in corners:
		if not (is_finite(point.x) and is_finite(point.y)):
			return {}
	var picture = cfg.get_value(SECTION, "picture")
	if not (picture is Vector2) or picture.x <= 0.0 or picture.y <= 0.0:
		return {}
	var values := {
		"corners": corners,
		"picture": picture,
		"mat_rotate_180": bool(cfg.get_value(SECTION, "mat_rotate_180", false)),
		"mat_full_window": bool(cfg.get_value(SECTION, "mat_full_window", false)),
		"saved_by": str(cfg.get_value(SECTION, "saved_by", "")),
		"saved_at": str(cfg.get_value(SECTION, "saved_at", "")),
	}
	var circle = cfg.get_value(SECTION, "start_circle") if cfg.has_section_key(SECTION, "start_circle") else null
	if circle is Vector3 and circle.z > 0.0:
		values["start_circle"] = circle
	return values


## 공용 값 쓰기. 먼저 .tmp 에 쓰고 이름 바꾸기 (중간에 꺼져도 안 깨지게), 쓰기 전 .bak 복사.
## values 에 없는 항목은 파일에 있던 값을 그대로 둬요. (예: 출발 원을 안 옮긴 게임이 다른 게임의 출발 원을 지우지 않게)
## 쓸 수 없으면 false (게임은 멈추지 않고 자기 settings 만 써요).
static func save_values(values: Dictionary, game_id: String) -> bool:
	return save_section(SECTION, values, game_id)


## 칸(section) 하나를 써요. [mat] = 매트 맞춤, [screens] = 화면 설정.
## 다른 칸은 그대로 둬요. (화면 설정을 저장해도 C 모서리가 지워지지 않게)
static func save_section(section: String, values: Dictionary, game_id: String) -> bool:
	var file := path()
	if file == "":
		return false
	var cfg := ConfigFile.new()
	if FileAccess.file_exists(file):
		cfg.load(file)  # 깨졌으면 빈 채로 두고 새로 써요 (.bak 에 예전 파일이 남아요)
	for key in values:
		cfg.set_value(section, key, values[key])
	cfg.set_value(section, "version", VERSION)
	cfg.set_value(section, "saved_by", game_id)
	cfg.set_value(section, "saved_at", Time.get_datetime_string_from_system(false, true).left(16))
	DirAccess.make_dir_recursive_absolute(file.get_base_dir())
	var tmp := file + ".tmp"
	if cfg.save(tmp) != OK:
		return false
	if FileAccess.file_exists(file):
		DirAccess.copy_absolute(file, file + ".bak")
	if DirAccess.rename_absolute(tmp, file) != OK:
		DirAccess.remove_absolute(file)
		if DirAccess.rename_absolute(tmp, file) != OK:
			return false
	return true


## 칸(section) 하나를 통째로 읽어요. 없거나 깨졌으면 빈 Dictionary.
## (화면 설정 [screens] 칸에 써요. 매트 맞춤 [mat] 은 값을 검사하는 load_values() 를 써요)
static func load_section(section: String) -> Dictionary:
	var file := path()
	if file == "" or not FileAccess.file_exists(file):
		return {}
	var cfg := ConfigFile.new()
	if cfg.load(file) != OK or not cfg.has_section(section):
		return {}
	var result := {}
	for key in cfg.get_section_keys(section):
		result[key] = cfg.get_value(section, key)
	return result


## "seotda 12-18 18:50" 처럼 누가 언제 저장했는지 짧게
static func _who_when(values: Dictionary) -> String:
	var when := str(values.get("saved_at", ""))
	if when.length() >= 16:
		when = when.substr(5)  # "2026-12-18 18:50" → "12-18 18:50"
	return "%s 에서 %s 저장" % [values.get("saved_by", "?"), when]


## F2 에 보여 줄 화면 설정 한 줄: "화면 설정도 같이 사용 중 (seotda 에서 12-20 10:30 저장)"
static func describe_screens(use_shared := true) -> String:
	if path() == "" or not use_shared:
		return ""
	var values := load_section(SCREENS_SECTION)
	if values.is_empty():
		return "화면 설정도 같이 사용 (아직 저장된 값 없음)"
	return "화면 설정도 같이 사용 중 (%s)" % _who_when(values)


## 궤적 로그에 남길 한 줄 (현장에서 공용 파일을 썼는지 바로 보려고)
static func status_line(use_shared := true) -> String:
	var file := path()
	if file == "":
		return "[MAT] 공용=아니오 (런처 묶음 밖)"
	if not use_shared:
		return "[MAT] 공용=끔 (이 게임만 따로) 파일=%s" % file
	var mat := load_values()
	var screens := load_section(SCREENS_SECTION)
	var text := "[MAT] 공용=예 파일=%s" % file
	if mat.is_empty():
		text += " 매트맞춤=없음"
	else:
		text += " 매트맞춤=(%s) 돌림=%s 그림전체=%s 모서리=%s" % [_who_when(mat),
			"예" if mat["mat_rotate_180"] else "아니오", "예" if mat["mat_full_window"] else "아니오", str(mat["corners"])]
	if screens.is_empty():
		text += " 화면설정=없음"
	else:
		text += " 화면설정=(%s) 매트=%s 진행=%s 터치=%s 방향=%s" % [_who_when(screens),
			screens.get("mat_screen", "?"), screens.get("main_screen", "?"), screens.get("control_screen", "?"), screens.get("main_orientation", "?")]
	return text


## F2 에 보여 줄 한 줄: "공용 매트 맞춤 사용 중 (seotda 에서 12-18 18:50 저장)"
## use_shared 는 F2 의 "매트 맞춤 모든 게임 같이 쓰기" 체크예요.
static func describe(use_shared := true) -> String:
	if path() == "":
		return "런처 묶음 밖이라 공용 파일 없음 (에디터)"
	if not use_shared:
		return "이 게임만 따로 맞춤 사용 중"
	var values := load_values()
	if values.is_empty():
		var screens_text := describe_screens(use_shared)
		return "공용 매트 맞춤 사용 중 (아직 저장된 값 없음)" + ("" if screens_text == "" else "\n" + screens_text)
	var text := "공용 매트 맞춤 사용 중 (%s)" % _who_when(values)
	var screens := describe_screens(use_shared)
	return text if screens == "" else text + "\n" + screens


## 이 게임의 id (launcher/game.json 의 id). 파일을 못 찾으면 프로젝트 이름.
static func game_id() -> String:
	var candidates: Array[String] = ["res://launcher/game.json"]
	var exe_dir := OS.get_executable_path().get_base_dir()
	candidates.append(exe_dir.path_join("launcher").path_join("game.json"))
	candidates.append(exe_dir.path_join("game.json"))
	for file in candidates:
		if FileAccess.file_exists(file):
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(file))
			if parsed is Dictionary and str(parsed.get("id", "")) != "":
				return str(parsed["id"])
	return str(ProjectSettings.get_setting("application/config/name", "game"))
