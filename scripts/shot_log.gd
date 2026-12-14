class_name ShotLog
extends RefCounted
## 볼트래커가 보낸 STATUS / RESULT 줄을 그대로 파일에 남겨요. (현장에서 문제를 확인하는 용도)
## 파일: settings/logs/궤적_날짜.txt  (에디터에서는 user://logs/)
## "#" 로 시작하는 줄은 게임이 덧붙인 설명이에요. (버린 점, 고친 멈춤 자리)

var folder := ""  ## 비어 있으면 설정 폴더 안의 logs
var _file: FileAccess
var _date := ""


func path_for(date: String) -> String:
	var dir := folder if folder != "" else SettingsStore.location().path_join("logs")
	return dir.path_join("궤적_%s.txt" % date)


func write(line: String) -> void:
	var today := Time.get_date_string_from_system()
	if _file == null or today != _date:
		_date = today
		var path := path_for(today)
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		_file = FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
		if _file == null:
			return  # 못 써도 게임은 계속해요
		_file.seek_end()
	_file.store_line(line)
	_file.flush()  # 게임이 갑자기 꺼져도 남게
