class_name DisplaySettings
extends RefCounted
## 어느 모니터에 어떤 창을 띄울지 기억하는 상자예요. (user://display.cfg 에 저장)
##   mat_screen  : 1번 화면(매트 / 프로젝터)을 띄울 모니터 번호 (0 = 첫 번째)
##   main_screen : 2번 화면(진행 / 모니터)을 띄울 모니터 번호
##   test_mode   : true 면 두 창 모두 작은 창 (시뮬레이터와 같이 시험할 때)

const SAVE_PATH := "user://display.cfg"

var mat_screen := 1
var main_screen := 0
var test_mode := false


## 저장된 값을 불러와요. 없으면 기본값: 진행 = 첫 번째 모니터, 매트 = 두 번째 모니터
func load_saved() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	mat_screen = int(cfg.get_value("display", "mat_screen", mat_screen))
	main_screen = int(cfg.get_value("display", "main_screen", main_screen))
	test_mode = bool(cfg.get_value("display", "test_mode", test_mode))


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)  # 다른 값이 있으면 지우지 않게 먼저 읽어요
	cfg.set_value("display", "mat_screen", mat_screen)
	cfg.set_value("display", "main_screen", main_screen)
	cfg.set_value("display", "test_mode", test_mode)
	cfg.save(SAVE_PATH)


## 모니터 개수에 맞게 번호를 고쳐요. (모니터를 뺐을 때 없는 번호를 고르지 않게)
func fixed_for(screen_count: int) -> DisplaySettings:
	var result := DisplaySettings.new()
	result.test_mode = test_mode
	result.main_screen = main_screen if main_screen < screen_count else 0
	result.mat_screen = mat_screen if mat_screen < screen_count else (1 if screen_count > 1 else 0)
	return result


## 두 창이 각각 다른 모니터에 전체화면으로 뜨는지
func uses_two_screens(screen_count: int) -> bool:
	var fixed := fixed_for(screen_count)
	return not test_mode and screen_count > 1 and fixed.mat_screen != fixed.main_screen


## 모니터 설명 글자 (예: "2번 모니터 · 1920×1080")
static func screen_label(index: int) -> String:
	var size := DisplayServer.screen_get_size(index)
	var text := "%d번 모니터 · %d×%d" % [index + 1, size.x, size.y]
	if index == DisplayServer.get_primary_screen():
		text += " (주 모니터)"
	return text
