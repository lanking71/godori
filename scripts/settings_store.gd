class_name SettingsStore
extends RefCounted
## 게임 설정을 한 곳에 저장하는 상자예요.
##
## - SQLite 플러그인(godot-sqlite)이 깔려 있으면 → user://settings.db (SQLite 데이터베이스)
## - 플러그인이 없으면 → user://settings.cfg (글자 파일)
##
## 어느 쪽이든 쓰는 방법은 같아요:
##   SettingsStore.get_value("deck", "card_size", 0.5)
##   SettingsStore.set_values("deck", {"card_size": 0.6})
##
## 예전 파일(display.cfg, deck.cfg, mat_calibration.cfg)에 있던 값도 처음 한 번 읽어 와요.

const DB_PATH := "user://settings.db"
const CFG_PATH := "user://settings.cfg"
## 예전에 따로 저장하던 파일들 (칸 이름 → 파일)
const OLD_FILES := {
	"display": "user://display.cfg",
	"deck": "user://deck.cfg",
	"mat": "user://mat_calibration.cfg",
}

static var _db: Object = null


## 지금 SQLite 로 저장하고 있는지 (설정 화면에 보여 주려고)
static func uses_sqlite() -> bool:
	return ClassDB.class_exists("SQLite")


## 저장 위치 (설정 화면/설명서에 보여 주려고)
static func location() -> String:
	return ProjectSettings.globalize_path(DB_PATH if uses_sqlite() else CFG_PATH)


static func get_value(section: String, key: String, default: Variant = null) -> Variant:
	var value: Variant = _read(section, key)
	if value == null:
		value = _read_old(section, key)
	return default if value == null else value


static func set_values(section: String, values: Dictionary) -> void:
	if uses_sqlite():
		var db := _open_db()
		if db != null:
			for key in values:
				db.call("query_with_bindings",
					"INSERT OR REPLACE INTO settings (section, key, value) VALUES (?, ?, ?);",
					[section, str(key), var_to_str(values[key])])
			return
	var cfg := ConfigFile.new()
	cfg.load(CFG_PATH)  # 다른 값이 지워지지 않게 먼저 읽어요
	for key in values:
		cfg.set_value(section, str(key), values[key])
	cfg.save(CFG_PATH)


static func _read(section: String, key: String) -> Variant:
	if uses_sqlite():
		var db := _open_db()
		if db != null:
			db.call("query_with_bindings",
				"SELECT value FROM settings WHERE section = ? AND key = ?;", [section, key])
			var rows: Array = db.get("query_result")
			if rows.is_empty():
				return null
			return str_to_var(str(rows[0]["value"]))
	var cfg := ConfigFile.new()
	if cfg.load(CFG_PATH) != OK or not cfg.has_section_key(section, key):
		return null
	return cfg.get_value(section, key)


## 예전 파일에 있던 값 (업데이트 전에 맞춰 둔 값을 잃지 않게)
static func _read_old(section: String, key: String) -> Variant:
	if not OLD_FILES.has(section):
		return null
	var cfg := ConfigFile.new()
	if cfg.load(OLD_FILES[section]) != OK or not cfg.has_section_key(section, key):
		return null
	return cfg.get_value(section, key)


## SQLite 데이터베이스를 열어요 (처음 한 번만). 표가 없으면 만들어요.
static func _open_db() -> Object:
	if _db != null:
		return _db
	var db: Object = ClassDB.instantiate("SQLite")
	if db == null:
		return null
	db.set("path", ProjectSettings.globalize_path(DB_PATH))
	db.set("verbosity_level", 0)
	if not db.call("open_db"):
		push_warning("SQLite 를 열지 못했어요. 파일로 저장할게요.")
		return null
	db.call("query", "CREATE TABLE IF NOT EXISTS settings ("
		+ "section TEXT NOT NULL, key TEXT NOT NULL, value TEXT, "
		+ "PRIMARY KEY (section, key));")
	_db = db
	return _db
