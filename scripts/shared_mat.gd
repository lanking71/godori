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
	var corners = cfg.get_value(SECTION, "corners", null)
	if not (corners is PackedVector2Array) or corners.size() != 4:
		return {}
	for point in corners:
		if not (is_finite(point.x) and is_finite(point.y)):
			return {}
	var picture = cfg.get_value(SECTION, "picture", null)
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
	var circle = cfg.get_value(SECTION, "start_circle", null)
	if circle is Vector3 and circle.z > 0.0:
		values["start_circle"] = circle
	return values


## 공용 값 쓰기. 먼저 .tmp 에 쓰고 이름 바꾸기 (중간에 꺼져도 안 깨지게), 쓰기 전 .bak 복사.
## values 에 없는 항목은 파일에 있던 값을 그대로 둬요. (예: 출발 원을 안 옮긴 게임이 다른 게임의 출발 원을 지우지 않게)
## 쓸 수 없으면 false (게임은 멈추지 않고 자기 settings 만 써요).
static func save_values(values: Dictionary, game_id: String) -> bool:
	var file := path()
	if file == "":
		return false
	var cfg := ConfigFile.new()
	if FileAccess.file_exists(file):
		cfg.load(file)  # 깨졌으면 빈 채로 두고 새로 써요 (.bak 에 예전 파일이 남아요)
	for key in values:
		cfg.set_value(SECTION, key, values[key])
	cfg.set_value(SECTION, "version", VERSION)
	cfg.set_value(SECTION, "saved_by", game_id)
	cfg.set_value(SECTION, "saved_at", Time.get_datetime_string_from_system(false, true).left(16))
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


## F2 에 보여 줄 한 줄: "공용 매트 맞춤 사용 중 (seotda 에서 12-18 18:50 저장)"
## use_shared 는 F2 의 "매트 맞춤 모든 게임 같이 쓰기" 체크예요.
static func describe(use_shared := true) -> String:
	if path() == "":
		return "런처 묶음 밖이라 공용 파일 없음 (에디터)"
	if not use_shared:
		return "이 게임만 따로 맞춤 사용 중"
	var values := load_values()
	if values.is_empty():
		return "공용 매트 맞춤 사용 중 (아직 저장된 값 없음)"
	var when := str(values["saved_at"])
	if when.length() >= 16:
		when = when.substr(5)  # "2026-12-18 18:50" → "12-18 18:50"
	return "공용 매트 맞춤 사용 중 (%s 에서 %s 저장)" % [values["saved_by"], when]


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
