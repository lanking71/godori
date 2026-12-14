extends RefCounted
## 테스트용: 진짜 볼트래커처럼 STATUS(초당 30번)·points(10mm 넘게 움직인 점만)·stop(마지막 자리)을 만들어
## 게임에 넣고, 게임이 "여기서 멈췄다" 고 정한 mm 자리를 돌려줘요.


## legs = [[끝 자리, 처음 속도 mm/s, 끝 속도 mm/s], ...]. 끝 자리 대신 ["gap", 자리, 초] = 그동안 공이 안 보임
static func path(start: Vector2, legs: Array) -> Array:
	var frames := []  # [자리 또는 null]
	var at := start
	for leg in legs:
		if leg[0] is String:
			for i in int(leg[2] * 30.0):
				frames.append(null)
			at = leg[1]
			continue
		var to: Vector2 = leg[0]
		var length := at.distance_to(to)
		var gone := 0.0
		while gone < length:
			var speed := lerpf(leg[1], leg[2], gone / length)
			gone = minf(length, gone + maxf(speed, 30.0) / 30.0)
			frames.append(at.lerp(to, gone / length))
		at = to
	for i in 30:
		frames.append(at)  # 1초 동안 가만히
	return frames


static func play(client: GolfTrackerClient, source: InputSource, start: Vector2, legs: Array) -> Vector2:
	var got := [Vector2(-1, -1)]
	var seen := func(_p, mm, _a): got[0] = mm
	source.stop_seen.connect(seen)
	client.handle_line(JSON.stringify({"cmd": "STATUS", "state": "ARMED", "x": start.x, "y": start.y, "t": null}))
	var points := [[start.x, start.y, 0.0]]
	var last := start
	var t := 0.0
	for p in path(start, legs):
		t += 1.0 / 30.0
		client.handle_line(JSON.stringify({"cmd": "STATUS", "state": "TRACKING",
			"x": null if p == null else p.x, "y": null if p == null else p.y, "t": t}))
		if p != null:
			if p.distance_to(Vector2(points[-1][0], points[-1][1])) >= 10.0:
				points.append([p.x, p.y, t])
			last = p
	client.handle_line(JSON.stringify({"cmd": "RESULT", "reason": "STOP", "stop": [last.x, last.y],
		"fields": ["x", "y", "t"], "points": points}))
	source.stop_seen.disconnect(seen)
	return got[0]


## 현장에서 생길 만한 퍼팅들: [이름, legs, 진짜 멈춘 자리]
static func cases() -> Array:
	var v := func(x, y): return Vector2(x, y)
	return [
		["곧게 굴러 멈춤", [[v.call(2900, 960), 2000, 0]], v.call(2900, 960)],
		["지나갔다가 경사에서 천천히 되돌아옴", [[v.call(3100, 960), 2000, 0], [v.call(2900, 960), 0, 350]], v.call(2900, 960)],
		["끝에서 옆으로 천천히 흘러내림", [[v.call(2900, 900), 2000, 100], [v.call(2910, 1100), 100, 300]], v.call(2910, 1100)],
		["홀컵에 맞고 꺾여서 멈춤", [[v.call(3000, 900), 1800, 700], [v.call(2850, 1150), 500, 0]], v.call(2850, 1150)],
		["구르는 중 0.3초 안 보임", [[v.call(2000, 960), 2000, 1200], ["gap", v.call(2300, 960), 0.3], [v.call(2900, 960), 900, 0]], v.call(2900, 960)],
		["마지막에 안 보이다가 멈춘 채 나타남", [[v.call(2400, 960), 2000, 800], ["gap", v.call(2650, 960), 0.45]], v.call(2650, 960)],
	]
