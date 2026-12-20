class_name ShotLog
extends RefCounted
## 볼트래커가 보낸 STATUS / RESULT 줄을 그대로 파일에 남겨요. (현장에서 문제를 확인하는 용도)
## 파일: settings/logs/track_YYYYMMDD.txt  (에디터에서는 user://logs/)
## "#" 로 시작하는 줄은 게임이 덧붙인 설명이에요. (시작 알림, 연결 상태, 버린 점, 고친 멈춤 자리)
## 한 줄 쓸 때마다 바로 저장해서, 게임이 갑자기 꺼져도 남아요.

## 기록 중 ↔ 실패가 바뀌었어요
signal status_changed

var folder := ""  ## 비어 있으면 설정 폴더 안의 logs
## 지금 쓰는 파일의 전체 경로
var path := ""
## 마지막 쓰기가 잘 됐는지, 안 됐으면 까닭
var ok := true
var error := ""
var _file: FileAccess
var _date := ""


## date = "2026-12-14" → .../track_20261214.txt
func path_for(date: String) -> String:
	var dir := folder if folder != "" else SettingsStore.location().path_join("logs")
	return dir.path_join("track_%s.txt" % date.replace("-", ""))


## 파일을 열고 첫 줄(버전, 시작 시각, 전체 경로)을 써요. 게임을 시작할 때 불러요.
func open() -> bool:
	_date = Time.get_date_string_from_system()
	path = path_for(_date)
	if path.begins_with("user://"):
		path = ProjectSettings.globalize_path(path)
	_file = null
	var made := DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	_file = FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if _file == null:
		var why := FileAccess.get_open_error() if made == OK else made
		_set_status(false, "파일을 못 만들어요: %s" % error_string(why))
		return false
	_file.seek_end()
	if not _store("# 섯다 퍼팅 게임 %s · 시작 %s · 로그 파일: %s"
		% [GameVersion.text(), Time.get_datetime_string_from_system(false, true), path]):
		return false
	# 공용 매트 맞춤·화면 설정을 썼는지 한 줄 (현장에서 원인 찾기용)
	return _store(SharedMat.status_line(MatMapping.use_shared()))


func write(line: String) -> void:
	# 날짜가 바뀌었거나, 파일이 지워졌거나, 아직 못 열었으면 다시 열어요
	if _file == null or Time.get_date_string_from_system() != _date or not FileAccess.file_exists(path):
		if not open():
			return  # 못 써도 게임은 계속해요
	_store(line)


## F2 에 보여 줄 글
func status_text() -> String:
	if ok:
		return "궤적 기록: 기록 중 · %s" % path
	return "궤적 기록: 실패 · %s (%s)" % [path, error]


func _store(line: String) -> bool:
	_file.store_line(line)
	_file.flush()  # 바로 디스크에 저장
	var result := _file.get_error()
	if result != OK:
		_set_status(false, "쓰기 실패: %s" % error_string(result))
		_file = null
		return false
	_set_status(true, "")
	return true


func _set_status(value: bool, why: String) -> void:
	var changed := value != ok
	ok = value
	error = why
	if changed:
		status_changed.emit()
