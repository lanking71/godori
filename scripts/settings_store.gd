class_name SettingsStore
extends RefCounted
## 게임 설정을 한 곳에 저장하는 상자예요. (매트 맞추기, 화면 설정, 카드 크기, 소리, 지난번 캐릭터 …)
## 모든 설정은 여기를 통해서만 읽고 써요. 쓰는 법:
##   SettingsStore.get_value("deck", "card_size", 0.5)
##   SettingsStore.set_values("deck", {"card_size": 0.6})
##
## 저장 위치
##   - exe 로 실행할 때  : exe 와 같은 폴더의 settings/   (exe 를 새것으로 바꿔도 설정이 남아요!)
##   - Godot 에디터에서  : user://  (개발용)
##   - settings/ 에 쓸 수 없으면(권한 문제) user:// 에 대신 저장하고 안내를 띄워요.
## 처음 실행했는데 settings/ 가 비어 있고 예전 user:// 설정이 있으면 자동으로 복사해 와요.
##
## 설정 파일이 깨졌으면 게임이 멈추지 않고, 깨진 파일은 settings/broken/ 에 옮긴 뒤
## (직전 복사본이 있으면 그걸로, 없으면 기본값으로) 시작해요. 안내는 take_notices() 로 받아요.
##
## 백업: backup() → settings/backup/날짜_시간/ (최근 10개만 남겨요), restore(이름) 으로 되돌려요.
##
## SQLite 플러그인(godot-sqlite)이 깔려 있으면 settings.db, 없으면 settings.cfg (글자 파일)에 저장해요.

const FOLDER_NAME := "settings"
const CFG_NAME := "settings.cfg"
const DB_NAME := "settings.db"
const README_NAME := "읽어주세요.txt"
const BACKUP_FOLDER := "backup"
const BROKEN_FOLDER := "broken"
const MAX_BACKUPS := 10
## 되돌리기 직전에 자동으로 만드는 백업 이름 뒤에 붙는 글씨
const AUTO_SUFFIX := "_복원전"
## 예전에 따로 저장하던 파일들 (칸 이름 → 파일 이름)
const OLD_FILES := {
	"display": "display.cfg",
	"deck": "deck.cfg",
	"mat": "mat_calibration.cfg",
}
## 백업·옮기기 대상 파일 (있는 것만 복사해요)
const DATA_FILES := ["settings.cfg", "settings.db", "display.cfg", "deck.cfg", "mat_calibration.cfg"]

## 저장 방식 이름 (설정 화면에 보여 줘요)
const MODE_EXE := "exe"
const MODE_USER := "user"
const MODE_FALLBACK := "fallback"

static var _db: Object = null
static var _dir := ""   ## 지금 쓰는 저장 폴더 (끝에 / 없는 절대 경로). 비어 있으면 아직 안 정했어요.
static var _mode := ""
static var _user_dir := ""
static var _notices: Array[String] = []


# ================== 저장 위치 정하기 ==================

## 저장 폴더가 아직 안 정해졌으면 정해요. (처음 한 번만)
static func _ensure() -> void:
	if _dir != "":
		return
	var user_dir := ProjectSettings.globalize_path("user://")
	if OS.has_feature("editor"):
		# Godot 에디터(또는 에디터로 돌리는 테스트): 예전처럼 user:// 에 저장해요
		_use_user_dir(user_dir)
	else:
		configure(OS.get_executable_path().get_base_dir().path_join(FOLDER_NAME), user_dir)
	print("[SettingsStore] 설정 저장 위치(%s): %s  (저장된 값 %d개)" % [_mode, _dir, _count_values()])


## 저장된 값이 몇 개인지 (시작할 때 한 줄 알림에 써요)
static func _count_values() -> int:
	var cfg := ConfigFile.new()
	var total := 0
	for file_name in DATA_FILES:
		if file_name.ends_with(".cfg") and FileAccess.file_exists(_dir.path_join(file_name)) and cfg.load(_dir.path_join(file_name)) == OK:
			for section in cfg.get_sections():
				total += cfg.get_section_keys(section).size()
	return total


## 저장 폴더를 직접 정해요. exe 로 실행한 것처럼 settings 폴더를 쓰고, 예전 user_dir 설정을 옮겨 와요.
## 자동 테스트와 exe 시작 때 써요. settings_dir 에 쓸 수 없으면 user_dir 로 대신해요.
static func configure(settings_dir: String, user_dir: String) -> void:
	reset()
	_user_dir = _clean(user_dir)
	var dir := _clean(settings_dir)
	if _prepare_dir(dir):
		_dir = dir
		_mode = MODE_EXE
		_migrate_old_settings()
		_write_readme()
	else:
		add_notice("settings 폴더(%s)에 쓸 수 없어서 임시로 다른 곳에 저장해요.\n설정이 exe 를 바꾸면 사라질 수 있어요. 폴더 권한을 확인해 주세요." % dir)
		_use_user_dir(user_dir)
		_mode = MODE_FALLBACK


## 에디터처럼 user:// 폴더를 그대로 써요.
static func _use_user_dir(user_dir: String) -> void:
	_user_dir = _clean(user_dir)
	_dir = _user_dir
	_mode = MODE_USER
	DirAccess.make_dir_recursive_absolute(_dir)


## 저장 위치 정보를 지우고 처음 상태로 (자동 테스트용). 안내 목록도 비워요.
static func reset() -> void:
	_close_db()
	_dir = ""
	_mode = ""
	_user_dir = ""
	_notices.clear()


static func _clean(path: String) -> String:
	var cleaned := path.replace("\\", "/")
	while cleaned.length() > 1 and cleaned.ends_with("/"):
		cleaned = cleaned.left(-1)
	return cleaned


## 폴더를 만들고, 실제로 파일을 쓸 수 있는지 확인해요.
static func _prepare_dir(dir: String) -> bool:
	if DirAccess.make_dir_recursive_absolute(dir) != OK and not DirAccess.dir_exists_absolute(dir):
		return false
	var probe := dir.path_join(".write_test")
	var file := FileAccess.open(probe, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string("ok")
	file.close()
	DirAccess.remove_absolute(probe)
	return true


## 지금 저장 폴더 (절대 경로)
static func location() -> String:
	_ensure()
	return _dir


## 저장 방식: "exe" / "user" / "fallback"
static func mode() -> String:
	_ensure()
	return _mode


## 설정 화면에 보여 줄 한 줄 설명
static func describe() -> String:
	_ensure()
	var label := "exe 옆 settings 폴더"
	if _mode == MODE_USER:
		label = "개발용 user 폴더"
	elif _mode == MODE_FALLBACK:
		label = "임시 user 폴더 (settings 폴더에 쓸 수 없어요!)"
	return "설정 저장: %s\n%s" % [label, _dir.replace("/", "\\") if OS.get_name() == "Windows" else _dir]


## 지금 SQLite 로 저장하고 있는지
static func uses_sqlite() -> bool:
	return ClassDB.class_exists("SQLite")


# ================== 안내 문구 ==================

## 사용자에게 알려 줄 안내를 쌓아 둬요. (같은 글씨는 한 번만)
static func add_notice(text: String) -> void:
	if text not in _notices:
		_notices.append(text)
		push_warning("[SettingsStore] " + text.replace("\n", " "))


## 쌓인 안내를 꺼내고 비워요.
static func take_notices() -> Array[String]:
	var result := _notices.duplicate()
	_notices.clear()
	return result


static func peek_notices() -> Array[String]:
	return _notices.duplicate()


# ================== 값 읽고 쓰기 ==================

static func get_value(section: String, key: String, default: Variant = null) -> Variant:
	var value: Variant = _read(section, key)
	if value == null:
		value = _read_old(section, key)
	if value == null:
		return default
	if not _same_kind(value, default):
		# 값이 이상해요 (파일을 잘못 고쳤거나 깨졌어요): 기본값으로 계속해요
		add_notice("설정 '%s / %s' 값이 이상해서 기본값을 썼어요." % [section, key])
		return default
	return value


static func set_values(section: String, values: Dictionary) -> void:
	_ensure()
	if uses_sqlite():
		var db := _open_db()
		if db != null:
			for key in values:
				db.call("query_with_bindings",
					"INSERT OR REPLACE INTO settings (section, key, value) VALUES (?, ?, ?);",
					[section, str(key), var_to_str(values[key])])
			return
	var cfg := _load_cfg()
	for key in values:
		cfg.set_value(section, str(key), values[key])
	_save_cfg(cfg)


## 값 종류가 기본값과 비슷한지. (숫자 / 참거짓은 서로 바꿔 써도 돼요. 기본값이 없으면 뭐든 괜찮아요)
static func _same_kind(value: Variant, default: Variant) -> bool:
	if default == null:
		return true
	var value_type := typeof(value)
	var default_type := typeof(default)
	if value_type == default_type:
		return true
	var number_like := [TYPE_INT, TYPE_FLOAT, TYPE_BOOL]
	return value_type in number_like and default_type in number_like


static func _read(section: String, key: String) -> Variant:
	_ensure()
	if uses_sqlite():
		var db := _open_db()
		if db != null:
			db.call("query_with_bindings",
				"SELECT value FROM settings WHERE section = ? AND key = ?;", [section, key])
			var rows: Array = db.get("query_result")
			if rows.is_empty():
				return null
			return str_to_var(str(rows[0]["value"]))
	var cfg := _load_cfg()
	if not cfg.has_section_key(section, key):
		return null
	return cfg.get_value(section, key)


## 예전 파일에 있던 값 (업데이트 전에 맞춰 둔 값을 잃지 않게)
static func _read_old(section: String, key: String) -> Variant:
	if not OLD_FILES.has(section):
		return null
	_ensure()
	var path := _dir.path_join(OLD_FILES[section])
	if not FileAccess.file_exists(path):
		return null
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK or not cfg.has_section_key(section, key):
		return null
	return cfg.get_value(section, key)


# ================== 설정 파일 읽기/쓰기 (깨짐 대비) ==================

static func _cfg_path() -> String:
	return _dir.path_join(CFG_NAME)


## settings.cfg 를 읽어요. 없으면 빈 설정. 깨졌으면 복구하고(또는 기본값) 안내를 남겨요.
static func _load_cfg() -> ConfigFile:
	_ensure()
	var cfg := ConfigFile.new()
	var path := _cfg_path()
	if not FileAccess.file_exists(path):
		return cfg
	if cfg.load(path) == OK:
		return cfg
	return _recover_broken(path)


## 깨진 설정 파일을 broken 폴더로 옮기고, 직전 복사본(.bak)이 멀쩡하면 그걸로 되살려요.
static func _recover_broken(path: String) -> ConfigFile:
	var broken_dir := _dir.path_join(BROKEN_FOLDER)
	DirAccess.make_dir_recursive_absolute(broken_dir)
	var moved := broken_dir.path_join("settings_%s.cfg" % _stamp())
	DirAccess.copy_absolute(path, moved)
	DirAccess.remove_absolute(path)
	var bak := path + ".bak"
	var cfg := ConfigFile.new()
	if FileAccess.file_exists(bak) and cfg.load(bak) == OK:
		DirAccess.copy_absolute(bak, path)
		add_notice("설정 파일이 깨져서 직전 복사본으로 되살렸어요.\n(깨진 파일은 settings/broken 폴더에 옮겨 뒀어요)")
		return cfg
	add_notice("설정 파일이 깨져서 기본값으로 시작해요.\n(깨진 파일은 settings/broken 폴더에 옮겨 뒀어요. F2 에서 백업을 불러올 수 있어요)")
	return ConfigFile.new()


## 임시 파일에 먼저 쓰고 바꿔치기해요. (쓰다가 전원이 꺼져도 설정 파일이 깨지지 않게)
static func _save_cfg(cfg: ConfigFile) -> bool:
	var path := _cfg_path()
	var tmp := path + ".tmp"
	if cfg.save(tmp) != OK:
		add_notice("설정을 저장하지 못했어요. (폴더에 쓸 수 없거나 디스크가 가득 찼어요)")
		return false
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(path, path + ".bak")  # 직전 상태를 하나 남겨 둬요
	if DirAccess.rename_absolute(tmp, path) != OK:
		DirAccess.remove_absolute(path)
		if DirAccess.rename_absolute(tmp, path) != OK:
			add_notice("설정을 저장하지 못했어요.")
			return false
	return true


## SQLite 데이터베이스를 열어요 (처음 한 번만). 표가 없으면 만들어요.
static func _open_db() -> Object:
	if _db != null:
		return _db
	var db: Object = ClassDB.instantiate("SQLite")
	if db == null:
		return null
	db.set("path", _dir.path_join(DB_NAME))
	db.set("verbosity_level", 0)
	if not db.call("open_db"):
		push_warning("SQLite 를 열지 못했어요. 파일로 저장할게요.")
		return null
	db.call("query", "CREATE TABLE IF NOT EXISTS settings ("
		+ "section TEXT NOT NULL, key TEXT NOT NULL, value TEXT, "
		+ "PRIMARY KEY (section, key));")
	_db = db
	return _db


static func _close_db() -> void:
	if _db != null:
		_db.call("close_db")
		_db = null


# ================== 예전 설정 옮기기 / 읽어주세요 ==================

## settings/ 가 비어 있고 예전 user:// 설정이 있으면 복사해 와요. (현장 설정을 잃지 않게)
static func _migrate_old_settings() -> void:
	if _user_dir == "" or _user_dir == _dir:
		return
	if FileAccess.file_exists(_dir.path_join(CFG_NAME)) or FileAccess.file_exists(_dir.path_join(DB_NAME)):
		return  # 이미 설정이 있어요
	var copied := 0
	for file_name in DATA_FILES:
		var from := _user_dir.path_join(file_name)
		if FileAccess.file_exists(from) and DirAccess.copy_absolute(from, _dir.path_join(file_name)) == OK:
			copied += 1
	if copied > 0:
		add_notice("예전 설정을 settings 폴더로 옮겨 왔어요. (파일 %d개)" % copied)


## settings 폴더에 "읽어주세요.txt" 를 만들어요. (이미 있으면 그대로 둬요)
static func _write_readme() -> void:
	var path := _dir.path_join(README_NAME)
	if FileAccess.file_exists(path):
		return
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return
	file.store_buffer(PackedByteArray([0xEF, 0xBB, 0xBF]))  # 메모장이 한글을 바르게 읽게 (UTF-8 표시)
	file.store_string(readme_text())
	file.close()


static func readme_text() -> String:
	return "\r\n".join([
		"[읽어주세요]  이 settings 폴더는 지우지 마세요!",
		"",
		"이 폴더에는 이 게임의 모든 설정이 들어 있어요.",
		"  - 매트 맞추기 (모서리, 홀컵, 공 위치)",
		"  - 화면(모니터) 설정",
		"  - 카드 크기, 간격",
		"  - 소리 / 음성 켜기, 지난번 캐릭터와 홀 수",
		"",
		"[exe 를 새것으로 바꿀 때]",
		"  1. 게임을 끄세요.",
		"  2. exe 파일(seotda_putting.exe 등)만 새것으로 바꿔 넣으세요.",
		"  3. 이 settings 폴더는 그대로 두세요. (지우거나 옮기지 마세요)",
		"  4. 게임을 켜면 매트 맞추기와 설정이 그대로 남아 있어요.",
		"",
		"폴더를 통째로 지우면 매트 맞추기를 처음부터 다시 해야 해요.",
		"",
		"[이 안의 폴더]",
		"  backup : F2 설정 메뉴의 \"설정 백업\" 으로 만든 복사본이에요. (최근 10개만 남아요)",
		"  broken : 깨진 설정 파일을 옮겨 둔 곳이에요. 필요 없으면 지워도 돼요.",
		"",
	])


# ================== 백업 / 되돌리기 ==================

## 지금 설정을 backup/날짜_시간/ 에 복사해요. 돌려주는 값: 백업 이름 (실패하면 빈 글씨)
## 최근 MAX_BACKUPS 개만 남기고 오래된 것은 지워요.
static func backup(suffix := "") -> String:
	_ensure()
	var sources: Array[String] = []
	for file_name in DATA_FILES:
		if FileAccess.file_exists(_dir.path_join(file_name)):
			sources.append(file_name)
	if sources.is_empty():
		return ""  # 아직 저장된 설정이 없어요
	var base := _stamp() + suffix
	var backup_name := base
	var count := 2
	while DirAccess.dir_exists_absolute(_backup_path(backup_name)):
		backup_name = "%s_%02d" % [base, count]  # 같은 초에 또 만들면 번호를 붙여요 (순서가 맞게 두 자리로)
		count += 1
	var target := _backup_path(backup_name)
	if DirAccess.make_dir_recursive_absolute(target) != OK:
		return ""
	for file_name in sources:
		if DirAccess.copy_absolute(_dir.path_join(file_name), target.path_join(file_name)) != OK:
			_remove_dir(target)
			return ""
	_prune_backups()
	return backup_name


## 백업 이름 목록. 새것부터. (설정 파일이 들어 있는 것만)
static func list_backups() -> Array[String]:
	_ensure()
	var names: Array[String] = []
	var root := _dir.path_join(BACKUP_FOLDER)
	for folder in DirAccess.get_directories_at(root):
		if FileAccess.file_exists(root.path_join(folder).path_join(CFG_NAME)) \
				or FileAccess.file_exists(root.path_join(folder).path_join(DB_NAME)):
			names.append(folder)
	names.sort()
	names.reverse()
	return names


## "2026-12-13_14-05-09_복원전" → "2026-12-13 14:05:09 (되돌리기 전 자동 백업)"
static func backup_label(backup_name: String) -> String:
	var text := backup_name
	var auto := text.contains(AUTO_SUFFIX)
	text = text.replace(AUTO_SUFFIX, "")
	var parts := text.split("_")
	if parts.size() >= 2:
		text = "%s %s" % [parts[0], parts[1].replace("-", ":")]
	return text + (" (되돌리기 전 자동 백업)" if auto else "")


## 백업으로 되돌려요. 되돌리기 전에 지금 설정도 자동으로 백업해요.
## 돌려주는 값: "" = 성공, 그 밖에는 실패 이유
static func restore(backup_name: String) -> String:
	_ensure()
	var source := _backup_path(backup_name)
	if backup_name == "" or backup_name.contains("/") or backup_name.contains("\\") or backup_name.contains(".."):
		return "백업 이름이 이상해요"
	if not DirAccess.dir_exists_absolute(source):
		return "그 백업을 찾을 수 없어요"
	var cfg_file := source.path_join(CFG_NAME)
	if FileAccess.file_exists(cfg_file):
		var check := ConfigFile.new()
		if check.load(cfg_file) != OK:
			return "백업 파일이 깨져 있어요. 다른 백업을 골라 주세요"
	elif not FileAccess.file_exists(source.path_join(DB_NAME)):
		return "백업에 설정 파일이 없어요"
	backup(AUTO_SUFFIX)  # 지금 설정을 먼저 백업 (되돌린 걸 후회해도 다시 돌아올 수 있게)
	_close_db()
	for file_name in DATA_FILES:
		DirAccess.remove_absolute(_dir.path_join(file_name))
	for file_name in DATA_FILES:
		var from := source.path_join(file_name)
		if FileAccess.file_exists(from) and DirAccess.copy_absolute(from, _dir.path_join(file_name)) != OK:
			return "설정 파일을 복사하지 못했어요"
	add_notice("백업(%s)으로 되돌렸어요." % backup_label(backup_name))
	return ""


static func _backup_path(backup_name: String) -> String:
	return _dir.path_join(BACKUP_FOLDER).path_join(backup_name)


## 최근 MAX_BACKUPS 개만 남기고 지워요.
static func _prune_backups() -> void:
	var names := list_backups()
	for i in range(MAX_BACKUPS, names.size()):
		_remove_dir(_backup_path(names[i]))


static func _remove_dir(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for file_name in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file_name))
	for folder in DirAccess.get_directories_at(path):
		_remove_dir(path.path_join(folder))
	DirAccess.remove_absolute(path)


## 지금 시각 "2026-12-13_14-05-09"
static func _stamp() -> String:
	var t := Time.get_datetime_dict_from_system()
	return "%04d-%02d-%02d_%02d-%02d-%02d" % [t["year"], t["month"], t["day"], t["hour"], t["minute"], t["second"]]
