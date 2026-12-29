class_name ButtonSounds
extends Node
## 모든 버튼(터치 창, 모니터, F2 메뉴)에 누르는 소리를 한 번에 붙여요.
## 다른 소리를 쓰려면 버튼에 set_meta("sfx", "이름"), 소리를 빼려면 set_meta("sfx", "").
## 취소 / 닫기 / 그만 이 들어간 버튼은 cancel 소리가 나요.

const WIRED := "sfx_wired"
const CANCEL_WORDS := ["취소", "닫기", "그만"]

var sounds: SoundBoard


## host 아래에 이미 있는 버튼과 앞으로 생길 버튼에 모두 붙여요
func watch(host: Node) -> void:
	host.get_tree().node_added.connect(_wire)
	_scan(host)


func _scan(node: Node) -> void:
	_wire(node)
	for child in node.get_children(true):
		_scan(child)


func _wire(node: Node) -> void:
	if not node is BaseButton or node.has_meta(WIRED):
		return  # 창을 옮기면 또 불려서, 한 번만 붙여요
	node.set_meta(WIRED, true)
	node.pressed.connect(_play.bind(node))
	if node is OptionButton:
		node.item_selected.connect(func(_index): _play(node))


func _play(button: BaseButton) -> void:
	var sound := sound_for(button)
	if sound != "" and sounds != null:
		sounds.play(sound)


static func sound_for(button: BaseButton) -> String:
	if button.has_meta("sfx"):
		return button.get_meta("sfx")
	if button is Button:
		for word in CANCEL_WORDS:
			if button.text.contains(word):
				return "cancel"
	return "select"
