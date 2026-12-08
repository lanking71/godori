class_name Announcer
extends Node
## 음성 안내 (말로 알려주기) 담당이에요. 예: "1번 님 차례예요", "빈 곳이에요, 기회는 2회 남았습니다"
##
## Windows 에 들어 있는 음성(Microsoft Heami 같은 한국어 목소리)으로 읽어요.
## 한국어 목소리가 없으면 Windows 설정 → 시간 및 언어 → 언어 및 지역 → 한국어 → 언어 옵션 → "음성" 을 설치해요.
## V 키로 켜고 꺼요. (저장돼요)
##
## 말은 차례대로 하나씩 읽어요. say_now() 는 읽던 말을 끊고 바로 읽어요.

## 켜졌는지
var enabled := true

var _queue: Array[String] = []
var _pid := -1


func _ready() -> void:
	enabled = bool(SettingsStore.get_value("sound", "voice", true))


## V 키: 켜기 / 끄기. 켜졌으면 true 를 돌려줘요.
func toggle() -> bool:
	enabled = not enabled
	SettingsStore.set_values("sound", {"voice": enabled})
	if not enabled:
		stop()
	return enabled


## 차례를 기다렸다가 읽어요.
func say(text: String) -> void:
	if not enabled or text.strip_edges() == "":
		return
	_queue.append(text)


## 읽던 말과 기다리던 말을 지우고 바로 읽어요.
func say_now(text: String) -> void:
	stop()
	say(text)


func stop() -> void:
	_queue.clear()
	if _pid > 0 and OS.is_process_running(_pid):
		OS.kill(_pid)
	_pid = -1
	if DisplayServer.tts_is_speaking():
		DisplayServer.tts_stop()


func _process(_delta: float) -> void:
	if _queue.is_empty():
		return
	if _pid > 0 and OS.is_process_running(_pid):
		return  # 아직 읽는 중
	_speak(_queue.pop_front())


func _speak(text: String) -> void:
	if OS.get_name() == "Windows":
		# PowerShell 로 Windows 음성 엔진을 불러요. 한국어 목소리가 있으면 그걸 골라요.
		var safe := text.replace("'", "''")
		var script := ("Add-Type -AssemblyName System.Speech;"
			+ "$s = New-Object System.Speech.Synthesis.SpeechSynthesizer;"
			+ "foreach ($v in $s.GetInstalledVoices()) {"
			+ " if ($v.VoiceInfo.Culture.Name -eq 'ko-KR') { $s.SelectVoice($v.VoiceInfo.Name); break } };"
			+ "$s.Rate = 1; $s.Speak('%s')" % safe)
		_pid = OS.create_process("powershell", ["-NoProfile", "-NonInteractive", "-WindowStyle", "Hidden",
			"-Command", script])
		return
	# 다른 컴퓨터: Godot 음성 (프로젝트 설정에서 음성이 켜져 있을 때만 돼요)
	var voices := DisplayServer.tts_get_voices_for_language("ko")
	if not voices.is_empty():
		DisplayServer.tts_speak(text, voices[0])
