class_name Fx
extends RefCounted
## 모니터 연출 세기 (F2 에서 골라요). 설정 [show] fx 에 저장돼요.
## "끄기"여도 소리는 그대로 나고, 그림 연출만 줄어요.

const SECTION := "show"
const MODES := ["normal", "fancy", "off"]
const MODE_NAMES := ["보통", "화려하게", "끄기"]


static func level() -> String:
	var value := str(SettingsStore.get_value(SECTION, "fx", "normal"))
	return value if value in MODES else "normal"


static func set_level(mode: String) -> void:
	if mode in MODES:
		SettingsStore.set_values(SECTION, {"fx": mode})


static func on() -> bool:
	return level() != "off"


## 가루·폭죽 개수와 흔들림에 곱해요 (보통 1, 화려하게 2.2, 끄기 0)
static func amount() -> float:
	return {"normal": 1.0, "fancy": 2.2}.get(level(), 0.0)
