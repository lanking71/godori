class_name GameVersion
extends RefCounted
## 게임 버전. 로그 첫 줄과 F2 에서 "지금 어떤 exe 인지" 확인할 때 써요. 고쳐서 새로 내보낼 때 올려요.

const VERSION := "1.1.2"


## "1.1.0 (exe 2026-12-14 18:40)". 에디터에서 켜면 "1.1.0 (에디터)"
static func text() -> String:
	if OS.has_feature("editor"):
		return VERSION + " (에디터)"
	var made := FileAccess.get_modified_time(OS.get_executable_path())
	made += int(Time.get_time_zone_from_system()["bias"]) * 60
	return "%s (exe %s)" % [VERSION, Time.get_datetime_string_from_unix_time(made, true).left(16)]
