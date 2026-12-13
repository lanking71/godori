extends SceneTree
## 캐릭터 명단(Characters)과 캐릭터 고르기(CharacterPicker) 자동 테스트
## 실행: godot --headless -s res://tests/test_character_picker.gd

var passed := 0
var failed := 0


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  실패: %s" % label)


func _initialize() -> void:
	_test.call_deferred()


func _test() -> void:
	# 명단: 남 4 + 여 4, 이름표 겹침 없음, 그림 파일 있음
	check(Characters.all().size() == 8, "캐릭터는 8명")
	check(Characters.males().size() == 4 and Characters.females().size() == 4, "남 4 / 여 4")
	check(Characters.name_of("bear_f") == "곰순이", "곰순이 이름")
	var ids := {}
	for c in Characters.all():
		ids[c["id"]] = true
		check(ResourceLoader.exists(c["image"]), "그림 있음: " + c["id"])
	check(ids.size() == 8, "이름표(id)는 겹치지 않아요")

	var picker := CharacterPicker.new()
	root.add_child(picker)
	await process_frame
	# 3명: 지난번도 3명이면 "지난번 그대로" 가능
	picker.open(3, ["bear_m", "tiger_f", "dog_m"])
	check(picker.has_usable_last(), "인원이 같으면 지난번 그대로 가능")
	picker.open(2, ["bear_m", "tiger_f", "dog_m"])
	check(not picker.has_usable_last(), "인원이 다르면 지난번 그대로 없음")
	picker.open(2, ["bear_m", "bear_m"])
	check(not picker.has_usable_last(), "같은 캐릭터가 겹친 기록은 쓰지 않아요")
	picker.open(1, ["없는아이"])
	check(not picker.has_usable_last(), "없는 캐릭터 기록은 쓰지 않아요")

	# 고르기 / 중복 막기 / 되돌리기
	picker.open(2, [])
	picker.pick("bear_m")
	await create_timer(0.5).timeout
	check(picker._picks == ["bear_m"], "1번 자리에 곰돌이")
	picker.pick("bear_m")
	await create_timer(0.5).timeout
	check(picker._picks.size() == 1, "이미 고른 캐릭터는 또 못 골라요")
	check(picker._cards["bear_m"].disabled, "고른 카드는 못 눌러요")
	picker.undo()
	check(picker._picks.is_empty() and not picker._cards["bear_m"].disabled, "되돌리기")
	picker.pick("tiger_f")
	await create_timer(0.5).timeout
	picker.pick("dog_m")
	await create_timer(0.5).timeout
	check(picker.is_complete() and picker._picks == ["tiger_f", "dog_m"], "2명 다 고르면 완료")
	var sent: Array = []
	picker.finished.connect(func(list, _used): sent.append_array(list))
	picker.start()
	check(sent == ["tiger_f", "dog_m"], "시작! → 고른 목록을 넘겨 줘요")

	print("통과 %d개, 실패 %d개" % [passed, failed])
	print("모두 통과!" if failed == 0 else "고칠 것이 있어요")
	quit(1 if failed > 0 else 0)
