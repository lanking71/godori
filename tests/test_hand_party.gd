extends SceneTree
## 족보 축하 알갱이(HandParty) 자동 테스트: 높은 족보일수록 많이, "끄기"면 없음, 끝나면 다 치워짐
## 실행: godot --headless -s res://tests/test_hand_party.gd

var passed := 0
var failed := 0


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  실패: %s" % label)


func _initialize() -> void:
	_run.call_deferred()


## 연출 하나를 끝까지 틀고, 나온 알갱이 묶음의 개수를 세요.
func _count(tier: int, hand_name: String) -> int:
	var fx := HandFx.new()
	root.add_child(fx)
	fx.fit_screen(Vector2(1920, 1080), Vector2(960, 540))
	var seen := {}
	var clock := [0.0]
	var ended := [false]
	var named_at := [-1.0]
	fx.finished.connect(func(): ended[0] = true)
	fx.named.connect(func(): named_at[0] = clock[0])
	fx.play(tier, hand_name, [{"image": "", "name": "3월"}, {"image": "", "name": "8월"}], "펭귄", "penguin")
	while fx.playing and clock[0] < 10.0:
		await process_frame
		clock[0] += root.get_process_delta_time()
		for node in fx.find_children("*", "HandParty", true, false):
			for part in node.get_children():
				seen[part.get_instance_id()] = part.amount
	check(ended[0], "%s 연출이 끝나요" % hand_name)
	check(named_at[0] >= 0.0 and named_at[0] < 1.2, "%s 이름을 1초쯤에 말해요 (%.2f초)" % [hand_name, named_at[0]])
	await process_frame
	check(fx.find_children("*", "CPUParticles2D", true, false).is_empty(), "%s 뒤에 알갱이가 안 남아요" % hand_name)
	fx.queue_free()
	await process_frame
	var sum := 0
	for amount in seen.values():
		sum += amount
	return sum


func _run() -> void:
	var folder := ProjectSettings.globalize_path("user://test_hand_party_%d" % Time.get_ticks_usec())
	SettingsStore.configure(folder + "/s", folder + "/u")
	Engine.time_scale = 4.0
	var counts := [await _count(HandEvaluator.Tier.KKEUT, "다섯 끗"), await _count(HandEvaluator.Tier.GOOD, "갑오"),
		await _count(HandEvaluator.Tier.DDAENG, "육땡"), await _count(HandEvaluator.Tier.GWANG, "삼팔광땡")]
	check(counts[0] > 0 and counts[0] < counts[1] and counts[1] < counts[2] and counts[2] < counts[3], "높은 족보일수록 많이: %s" % [counts])
	Fx.set_level("fancy")
	check(await _count(HandEvaluator.Tier.GOOD, "갑오") > counts[1], "화려하게면 더 많이")
	Fx.set_level("off")
	check(await _count(HandEvaluator.Tier.GWANG, "삼팔광땡") == 0, "끄기면 알갱이가 없어요")
	Engine.time_scale = 1.0
	if failed == 0:
		print("모두 통과! (%d개)" % passed)
	else:
		print("%d개 실패" % failed)
	quit(1 if failed > 0 else 0)
