extends SceneTree

var failures := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		print("실패: ", message)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var tmp := ProjectSettings.globalize_path("user://").path_join("seats_%d" % Time.get_ticks_usec())
	SettingsStore.configure(tmp.path_join("settings"), tmp.path_join("user"))
	var host := Node.new()
	root.add_child(host)
	var show := ShowEffects.new()
	show.setup_nodes(host)
	var old := Rect2(40, 690, 1840, 90)
	show.apply_layout(Vector2(1920, 1080), Transform2D.IDENTITY, old)
	show.turn_start({"name": "연습"})
	check(show.header.visible and show.live.get_rect() == old, "기존 가로 화면")
	_check_seats(show)
	_check_strips(show)
	show.banner.show_text("커다란 글자", Color.WHITE, "설명", 180, true, true)
	check(show.banner._box.position == Vector2(960, 540), "기본은 가운데")
	show.banner.set_area(Rect2(430, 100, 1060, 116))
	show.banner.show_text("아주 긴 설명이 있는 결과입니다", Color.WHITE, "다음 차례", 180, true, true)
	check(show.banner._box.position == Vector2(960, 158), "지정한 자리")
	check(not show.banner._rays.visible and not show.banner._dim.visible, "무대 위에만 표시")
	show.particles.firework(Vector2.ZERO, 5)
	show.champion({"tie": true, "winners": [{"name": "가", "win": 2}, {"name": "나", "win": 2}]})
	show.cards._process(1.0)
	check(not show.cards.particles.busy(), "동점에는 폭죽과 꽃가루가 없어요")
	check(not show.particles.busy(), "직전 폭죽도 지워요")
	show.champion({"winners": [{"name": "가"}, {"name": "나"}]})
	show.cards._process(1.0)
	check(show.cards.particles.busy(), "공동 우승은 축하해요")
	host.free()
	SettingsStore.reset()
	SettingsStore._remove_dir(tmp)
	print("자리와 결과 시험 실패 %d개" % failures)
	quit(int(failures > 0))


func _check_seats(show: ShowEffects) -> void:
	var players := []
	for i in 4:
		players.append({"name": str(i), "cells": [["1"], ["2", "3", "4"]]})
		var info := {"seats": players, "active": i, "holes": 9, "hole": 2}
		show.turn_start(info)
		var board := show.seats
		check(board.visible and not show.header.visible, "가로 %d명" % players.size())
		check(show.live.get_rect() == Rect2(636, 122, 648, 812), "두 카드 사이 무대")
		check(board.first_hole() == 0 and board.results(0, 2).is_empty(), "빈 홀")
		check(board.results(0, 1).size() == 3, "세 칸")
		for active in players.size():
			info.active = active
			show.header.update_info(info)
			for p in 4:
				var x := 40 if p % 2 == 0 else 1308
				var y := 122 if p < 2 else 466
				check(board.player_rect(p) == Rect2(x, y, 572, 314), "몇 명이든 네 자리 %d" % p)
				check(not board.player_rect(p).intersects(board.center()), "카드와 목표가 안 겹쳐요")
				check(board.is_active(p) == (p == active), "현재 차례 한 명")
			check(board.turn_text() == "현재 %d 차례" % active, "왼쪽 아래 이름")
		info.holes = 18
		info.hole = 8
		check(board.first_hole() == 0, "전반")
		info.hole = 9
		check(board.first_hole() == 9, "후반")
		players[0].cells.resize(10)
		players[0].cells[9] = ["후반 첫 칸"]
		check(board.results(0, board.first_hole()) == ["후반 첫 칸"], "10번 홀 점수")
		players[0].cells.resize(2)
		show.apply_layout(Vector2(1080, 1920), Transform2D.IDENTITY, Rect2(40, 1060, 1000, 400))
		check(not board.visible and show.header.visible, "세로 카드")
		show.apply_layout(Vector2(1920, 1080), Transform2D.IDENTITY, Rect2(40, 690, 1840, 90))
		show.header.update_info({"name": "연습"})
		check(not board.visible and show.header.visible, "기존 화면 복원")


func _check_strips(show: ShowEffects) -> void:
	var board := show.seats
	var info := {"seats": [{"name": "가"}], "active": 0, "holes": 9}
	show.turn_start(info)
	check(board.strip_rect(false) == Rect2(40, 810, 572, 124) and board.strip_rect(true) == Rect2(1308, 810, 572, 124), "아래 두 칸")
	check(board.turn_score() == "" and board.mulligan_total() == 0, "안 보내면 점수와 멀리건이 없어요")
	info.merge({"turn_score": 7, "mulligan_total": 2, "mulligan_left": 1})
	show.header.update_info(info)
	check(board.turn_score() == "7" and board.mulligan_total() == 2 and board.mulligan_left() == 1, "보낸 값 그대로")
	info.merge({"mulligan_total": 9, "mulligan_left": 9}, true)
	check(board.mulligan_total() == 3 and board.mulligan_left() == 3, "동그라미는 세 개까지")
	info.active = -1
	check(board.active() == -1 and board.turn_text() == "", "경기가 끝나면 차례가 없어요")
	info.active = 3
	check(board.active() == -1, "빈 자리는 차례가 될 수 없어요")
	var font := ThemeDB.fallback_font
	var size := SeatBoard.fit_text(font, "아주아주 긴 이름을 가진 선수", 200, 44)
	check(font.get_string_size("아주아주 긴 이름을 가진 선수", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= 200, "긴 이름 줄이기")
	show.header.update_info({"name": "연습"})
