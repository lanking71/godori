class_name Deck
extends Node2D
## 카드 20장을 섞어서 매트 오른쪽에 4줄 × 5칸으로 깔아 주는 담당이에요.
## 공은 매트 왼쪽 시작 구역에서 출발해서 오른쪽으로 굴러가니까, 패는 오른쪽에 놓아요.
## 카드 자리와 크기는 매트 위 실제 mm 로 정하고, MatMapping 으로 화면 픽셀로 바꿔요.
## 섞인 순서는 Godot 만 알고, 화면에는 모두 뒷면으로 보여요.

const CARD_SCENE := preload("res://scenes/card.tscn")

## 카드 자리를 다시 맞춘 뒤 하는 방송 (홀컵에 닿는지 다시 확인해요)
signal layout_changed
## 패 돌리기 연출: 한 장이 날아가기 시작할 때마다 (효과음 "슉-탁" 을 내려고)
signal card_dealt(index: int)
## 패 돌리기 연출: 모든 패가 제자리에 앞면으로 놓였을 때 (이제 2초 동안 보여줘요)
signal all_cards_shown
## 패 돌리기 연출: 2초가 지나서 패를 엎기 시작할 때
signal cards_hiding
## 패 돌리기 연출이 다 끝났을 때 (이제 공을 쳐도 돼요)
signal deal_finished

## 몇 줄로 깔지
@export var rows: int = 4
## 한 줄에 몇 장씩 깔지
@export var columns: int = 5
## 카드 한 장의 가장 큰 크기 (mm, 가로 × 세로). 매트가 가로로 길어서 카드도 눕혀요.
## 매트가 작으면 매트 안에 들어가도록 자동으로 줄여요.
@export var max_card_mm: Vector2 = Vector2(420, 300)
## 공이 패 가장자리 밖으로 이만큼(mm)까지 벗어나도 그 패로 쳐줘요 (공 반지름 + 조금)
@export var hit_margin_mm := 40.0
## 카드 사이 간격 (카드 세로 길이에 대한 비율). 가로 간격 0.4, 세로 간격 0.33
@export var gap_ratio: Vector2 = Vector2(0.4, 1.0 / 3.0)
## 매트 위·아래 가장자리에 남길 여백 (매트 세로 길이에 대한 비율)
@export var edge_margin_ratio: float = 0.05
## 시작 구역 동그라미와 카드 사이에 비워 둘 거리 (mm). 공이 굴러갈 자리예요.
@export var start_clearance_mm: float = 300.0
## 사람이 직접 고르는 카드 크기 배율 (1.0 = 자리 크기 그대로, 0.5 = 절반). + / - 키로 바꿔요.
## 카드 자리(가운데 위치)는 그대로이고 카드만 작아져요.
@export_range(0.2, 1.0, 0.05) var size_factor: float = 0.5
## 카드를 몇 도 돌려서 놓을지. 90 = 카드 윗부분이 오른쪽(공이 가는 쪽)을 봐요.
@export var card_rotation_deg: float = 90.0
## 카드 사이 간격 배율 (1.0 = 넓게, 0.5 = 많이 좁게). [ / ] 키로 바꿔요.
## 카드 묶음 가운데를 기준으로 카드들이 서로 가까워져요.
@export_range(0.4, 1.0, 0.05) var spread_factor: float = 0.75
## 홀컵과 카드 사이에 비워 둘 거리 (mm)
@export var hole_clearance_mm: float = 20.0
## 매트 오른쪽 끝에서 카드 묶음까지 띄울 거리 (매트 가로 길이에 대한 비율)
@export var right_margin_ratio: float = 0.03

## 지금 쓰는 카드 크기와 간격 (mm). fit_to_mat() 이 계산해요.
var card_mm: Vector2 = Vector2(420, 300)
## 카드 한 칸의 자리 크기 (mm, 100% 크기). 카드는 이 자리 가운데에 size_factor 만큼 작게 놓여요.
var slot_mm: Vector2 = Vector2(420, 300)
var gap_mm: Vector2 = Vector2(120, 100)

## mm → 매트 화면 픽셀 번역기 (main 이 넣어줘요)
var mapping: MatMapping = MatMapping.new()
## 카드 가운데에서 옆 카드 가운데까지의 거리 (mm). fit_to_mat() 이 계산해요.
var pitch_mm := Vector2.ZERO
## 카드 묶음 가운데 (mm)
var _block_center := Vector2.ZERO
## 지금 실제로 쓰는 배율 (다 안 들어가면 level_boosts 보다 작아요)
var applied_boost := 1.0
## 커진 패 사이에 최소한 남길 틈 (mm)
const MIN_CARD_GAP_MM := 30.0
## 커진 패와 출발 원 사이에 최소한 남길 거리 (mm)
const MIN_START_GAP_MM := 100.0
## 홀컵 가장자리와 패 영역 사이에 두는 여유 (mm)
const HOLE_ZONE_GAP_MM := 40.0
## 아마 패 사이 틈 (mm, 가로 × 세로). 설정 파일 [deck] ama_gap_x_mm / ama_gap_y_mm 로 바꿔요.
var ama_gap_mm := Vector2(15, 32)
## 지금 깔려 있는 카드들
var cards: Array[Card] = []

## 패 돌리기: 섞는 소리를 조금 들려준 뒤 첫 패를 돌려요 (초)
@export var deal_delay: float = 0.5
## 패 돌리기: 다음 패를 돌리기까지 걸리는 시간 (초). 작을수록 "쫘악" 빨라요.
@export var deal_interval: float = 0.09
## 패 돌리기: 한 장이 더미에서 제자리까지 날아가는 시간 (초)
@export var deal_fly_time: float = 0.4
## 패를 다 놓은 뒤 앞면을 보여주는 시간 (초)
@export var show_seconds: float = 2.0
## 패를 엎을 때 옆 패와의 시간 차이 (초). 물결처럼 차르르 엎어져요.
@export var hide_wave: float = 0.03
## 지금 패를 돌리는 중인지 (이때는 공이 멈춰도 패를 고르지 않아요)
var is_dealing := false
## 패 돌리기 번호. 도중에 새로 섞으면(R, 다시 하기) 번호가 바뀌어서 예전 연출은 멈춰요.
var _deal_id := 0


## 카드를 모두 치우고, 새로 섞어서 다시 깔아요.
func deal() -> void:
	_deal_id += 1  # 돌리던 연출이 있으면 멈추게 해요
	is_dealing = false
	for old_card in cards:
		old_card.queue_free()
	cards.clear()

	var card_list := CardData.all_cards()
	card_list.shuffle()  # 여기서 섞어요!

	for i in range(min(card_list.size(), rows * columns)):
		var info: Dictionary = card_list[i]
		var card: Card = CARD_SCENE.instantiate()
		card.month = info["month"]
		card.is_special = info["is_special"]
		card.card_name = info["card_name"]
		card.image_path = info["image_path"]
		add_child(card)
		cards.append(card)
	relayout()


## 사람이 화투패를 돌리듯이 한 장씩 "쫘악" 매트에 놓아요.
## 1) 패 더미에서 한 장씩 휙 날아가요 (날면서 앞면으로 뒤집혀요)
## 2) 다 놓이면 show_seconds(2초) 동안 앞면을 보여줘요
## 3) 그다음 물결처럼 차르르 엎어요 → deal_finished 방송
func deal_animated() -> void:
	deal()
	is_dealing = true
	var my_id := _deal_id
	var pile := mapping.mm_to_pixel(pile_mm())
	var targets: Array[Vector2] = []
	for i in range(cards.size()):
		var card := cards[i]
		targets.append(card.position)
		# 처음엔 모두 패 더미에 뒷면으로 쌓여 있어요 (먼저 돌릴 패가 맨 위)
		card.position = pile + Vector2(0, -i * 0.6)
		card.z_index = 50 - i
	if not await _wait(deal_delay, my_id):
		return
	for i in range(cards.size()):
		cards[i].fly_in(pile, targets[i], card_rotation_deg, deal_fly_time)
		card_dealt.emit(i)
		if not await _wait(deal_interval, my_id):
			return
	if not await _wait(deal_fly_time, my_id):
		return
	all_cards_shown.emit()
	if not await _wait(show_seconds, my_id):
		return
	cards_hiding.emit()
	for i in range(cards.size()):
		get_tree().create_timer(i * hide_wave).timeout.connect(cards[i].flip_down)
	if not await _wait(cards.size() * hide_wave + Card.HALF_FLIP_TIME * 2.0 + 0.05, my_id):
		return
	is_dealing = false
	relayout()  # 돌리는 동안 크기를 바꿨을 수도 있으니 제자리에 다시 맞춰요
	deal_finished.emit()


## seconds 초 기다려요. 그 사이에 새로 섞었으면 false (연출을 그만둬요)
func _wait(seconds: float, my_id: int) -> bool:
	await get_tree().create_timer(seconds).timeout
	return my_id == _deal_id and is_inside_tree()


## 패 더미 자리 (mm): 카드 묶음 왼쪽, 매트 세로 가운데. 딜러가 여기서 패를 돌려요.
func pile_mm() -> Vector2:
	var left := INF
	for i in range(rows * columns):
		left = minf(left, card_center_mm(i).x)
	return Vector2(left - slot_mm.x * 0.9, mapping.mat_mm.y / 2.0)


## 매트 크기에 맞춰 카드 크기와 간격을 정해요.
## 1) 카드 4줄이 매트 위아래 안에 들어가게
## 2) 카드 묶음이 시작 구역 동그라미를 가리지 않게
## 3) 너무 커지지 않게 (max_card_mm) 4) 마지막에 size_factor 를 곱하고, 난이도 배율(level_boosts)만큼 더 키워요.
##    키운 패는 서로 안 겹치게 간격을 벌리고, 다 안 들어가면 들어가는 만큼만 키워요.
func fit_to_mat() -> void:
	var mat := mapping.mat_mm
	var aspect := max_card_mm.x / max_card_mm.y
	# 세로: 카드 rows 장 + 간격 (rows - 1)개가 여백 안에 들어가야 해요.
	var usable_h := mat.y * (1.0 - 2.0 * edge_margin_ratio)
	var height := usable_h / (rows + (rows - 1) * gap_ratio.y)
	height = minf(height, max_card_mm.y)
	# 가로: 시작 구역 오른쪽 끝 + 비워 둘 거리 ~ 오른쪽 여백 사이에 들어가야 해요.
	var zone := mapping.start_circle()
	# 출발 원을 오른쪽 멀리 옮겨도 패가 아주 작아지지는 않게, 매트의 35% 까지만 피해요
	var zone_right := minf(zone.x + zone.z, mat.x * 0.35)
	var usable_w := mat.x * (1.0 - right_margin_ratio) - zone_right - start_clearance_mm
	var width_per_height := columns * aspect + (columns - 1) * gap_ratio.x
	if usable_w > 0.0:
		height = minf(height, usable_w / width_per_height)
	# 자리(칸)는 100% 크기로 정하고, 카드만 size_factor 만큼 작게 해요.
	# 그래서 패를 줄여도 매트 위에 넓게 퍼진 자리는 그대로예요.
	slot_mm = Vector2(height * aspect, height)
	gap_mm = Vector2(height * gap_ratio.x, height * gap_ratio.y)
	if level == 0:
		_fill_region()
		return
	_apply_boost(zone)
	if not mapping.holes.is_empty():
		_fit_into(play_region())


## 패를 놓을 수 있는 네모 (mm).
## 왼쪽 = 출발 원 + 공이 굴러갈 자리. 위·아래·오른쪽은 매트 여백인데, 홀컵이 있으면 홀컵 안쪽까지예요.
## 홀 번호나 개수는 안 보고 위치만 봐요: 위쪽 홀, 아래쪽 홀, 가운데 높이의 홀(오른쪽 경계).
func play_region() -> Rect2:
	var mat := mapping.mat_mm
	var zone := mapping.start_circle()
	var left := minf(zone.x + zone.z, mat.x * 0.35) + start_clearance_mm
	var full := Rect2(left, mat.y * edge_margin_ratio,
		mat.x * (1.0 - right_margin_ratio) - left, mat.y * (1.0 - 2.0 * edge_margin_ratio))
	var reach := MatMapping.HOLE_RADIUS_MM + HOLE_ZONE_GAP_MM
	var top := full.position.y
	var bottom := full.end.y
	var middle_right := INF  # 가운데 높이에 있는 오른쪽 홀의 안쪽
	var rightmost := -INF
	for hole in mapping.holes:
		var at := Vector2(float(hole["x_mm"]), float(hole["y_mm"]))
		if at.x < left:
			continue  # 출발 쪽 홀은 패 자리와 상관없어요
		rightmost = maxf(rightmost, at.x)
		if at.y < mat.y * 0.3:
			top = maxf(top, at.y + reach)
		elif at.y > mat.y * 0.7:
			bottom = minf(bottom, at.y - reach)
		elif at.x > mat.x * 0.6:
			middle_right = minf(middle_right, at.x - reach)
	var right := full.end.x
	if middle_right < INF:
		right = minf(right, middle_right)
	elif rightmost > mat.x * 0.6:
		right = minf(right, rightmost - reach)  # 가운데 홀이 없으면 맨 오른쪽 홀의 안쪽
	var region := Rect2(left, top, right - left, bottom - top)
	# 홀 위치가 이상해서 자리가 너무 좁으면 홀을 무시해요 (닿는 홀은 화면에 안내가 나와요)
	return region if region.size.x >= 800.0 and region.size.y >= 500.0 else full


## 아마: 틈을 좁게 두고 패 영역을 꽉 채워요. 화면에서 패 비율은 그대로예요.
func _fill_region() -> void:
	var region := play_region()
	# 화면에 그려지는 패 모양(긴 변이 가로)이 매트 mm 로는 가로/세로 몇 대 몇인지
	var px := mapping.mm_size_to_pixel(region.get_center(), Vector2(100, 100))
	var aspect := (Card.CARD_SIZE.y / Card.CARD_SIZE.x) * px.y / px.x
	var gap := ama_gap_mm
	var width := minf((region.size.x - (columns - 1) * gap.x) / columns,
		(region.size.y - (rows - 1) * gap.y) / rows * aspect)
	# - 키나 F2 배율을 기본값(80% × 1.3)보다 줄이면 그만큼 작아져요. 키워도 꽉 찬 것보다 커지지는 않아요.
	var want: float = size_factor * level_boosts[0] / (0.8 * 1.3)
	width *= minf(want, 1.0)
	applied_boost = level_boosts[0]
	card_mm = Vector2(width, width / aspect)
	slot_mm = card_mm
	gap_mm = gap
	pitch_mm = card_mm + gap
	var block := Vector2(columns - 1, rows - 1) * pitch_mm + card_mm
	_block_center = Vector2(region.end.x - block.x / 2.0, region.get_center().y)


## 프로·투어: 패 크기와 간격은 그대로 두고, 묶음을 패 영역 위아래 가운데에 놓아요. 넘치면 같이 줄여요.
func _fit_into(region: Rect2) -> void:
	var block := Vector2(columns - 1, rows - 1) * pitch_mm + card_mm
	var shrink := minf(1.0, minf(region.size.x / block.x, region.size.y / block.y))
	card_mm *= shrink
	pitch_mm *= shrink
	block *= shrink
	_block_center.x = clampf(_block_center.x, region.position.x + block.x / 2.0, region.end.x - block.x / 2.0)
	_block_center.y = region.get_center().y


## 난이도 배율만큼 패를 키우고, 패 사이 거리와 묶음 위치를 정해요.
func _apply_boost(zone: Vector3) -> void:
	var want: float = level_boosts[level]
	var base := _layout_for(minf(want, 1.0))
	var best := base
	applied_boost = minf(want, 1.0)
	if want > 1.0:
		var full := _layout_for(want)
		var old_holes := _holes_in(base)
		if _fits(full, zone, old_holes):
			best = full
			applied_boost = want
		else:
			# 들어가는 가장 큰 배율을 반씩 좁혀 가며 찾아요
			var low := 1.0
			var high := want
			for i in range(20):
				var mid := (low + high) / 2.0
				var trial := _layout_for(mid)
				if _fits(trial, zone, old_holes):
					low = mid
					best = trial
				else:
					high = mid
			applied_boost = low
	card_mm = best["card"]
	pitch_mm = best["pitch"]
	_block_center = best["center"]


## boost 배율일 때의 {"card": 패 크기, "pitch": 패 사이 거리, "center": 묶음 가운데} (mm)
func _layout_for(boost: float) -> Dictionary:
	var mat := mapping.mat_mm
	var card := slot_mm * size_factor * boost
	# 평소 간격 (간격 배율 [ / ] 적용). 패가 그보다 커지면 겹치지 않게 벌려요.
	var step := (slot_mm + gap_mm) * spread_factor
	var pitch := Vector2(maxf(step.x, card.x + MIN_CARD_GAP_MM), maxf(step.y, card.y + MIN_CARD_GAP_MM))
	var block := Vector2(columns, rows) * slot_mm + Vector2(columns - 1, rows - 1) * gap_mm
	var center := Vector2(mat.x * (1.0 - right_margin_ratio) - block.x / 2.0, mat.y / 2.0)
	# 넓어진 묶음이 매트 오른쪽·위·아래 여백을 넘으면 안쪽으로 밀어요
	var half := (Vector2(columns - 1, rows - 1) * pitch + card) / 2.0
	center.x = minf(center.x, mat.x * (1.0 - right_margin_ratio) - half.x)
	center.y = clampf(center.y, minf(mat.y * edge_margin_ratio + half.y, mat.y / 2.0),
		maxf(mat.y * (1.0 - edge_margin_ratio) - half.y, mat.y / 2.0))
	return {"card": card, "pitch": pitch, "center": center}


## 이 배치의 i 번째 패 네모 (mm)
func _rect_in(layout: Dictionary, i: int) -> Rect2:
	var offset := Vector2(i % columns, i / columns) - Vector2(columns - 1, rows - 1) / 2.0
	var center: Vector2 = layout["center"] + offset * layout["pitch"]
	return Rect2(center - layout["card"] / 2.0, layout["card"])


## 매트 안에 있고, 출발 원과 떨어져 있고, 새로 닿는 홀컵이 없으면 true
func _fits(layout: Dictionary, zone: Vector3, allowed_holes: Array) -> bool:
	var mat := mapping.mat_mm
	var all := _rect_in(layout, 0).merge(_rect_in(layout, rows * columns - 1))
	if all.position.y < mat.y * edge_margin_ratio - 0.5 or all.end.y > mat.y * (1.0 - edge_margin_ratio) + 0.5:
		return false
	if all.end.x > mat.x * (1.0 - right_margin_ratio) + 0.5 or all.position.x < 0.0:
		return false
	if all.position.x < zone.x + zone.z + MIN_START_GAP_MM:
		return false
	for id in _holes_in(layout):
		if id not in allowed_holes:
			return false
	return true


## 이 배치에서 패가 닿는 홀컵 id 목록
func _holes_in(layout: Dictionary) -> Array:
	var result: Array = []
	var reach := MatMapping.HOLE_RADIUS_MM + hole_clearance_mm
	for hole in mapping.holes:
		var hole_mm := Vector2(float(hole["x_mm"]), float(hole["y_mm"]))
		for i in range(rows * columns):
			if _rect_in(layout, i).grow(reach).has_point(hole_mm):
				result.append(hole.get("id"))
				break
	return result


## 난이도 배율만큼 다 못 키웠을 때 알려 줄 글 (다 키웠으면 빈 글씨)
func boost_note() -> String:
	if level == 0:
		return "패가 이미 자리를 꽉 채웠어요" if size_factor * level_boosts[0] > 0.8 * 1.3 + 0.03 else ""
	if applied_boost >= level_boosts[level] - 0.005:
		return ""
	return "패가 다 안 들어가서 %.2f배까지만 키웠어요 (설정 %.2f배)" % [applied_boost, level_boosts[level]]


## i 번째 카드 가운데의 매트 위치 (mm). 0 = 1줄 1칸, 줄은 위→아래, 칸은 왼쪽→오른쪽
func card_center_mm(i: int) -> Vector2:
	var offset := Vector2(i % columns, i / columns) - Vector2(columns - 1, rows - 1) / 2.0
	return _block_center + offset * pitch_mm


## 카드가 닿는 홀컵 id 목록 (홀컵 동그라미 + 여유 거리가 카드 사각형과 겹치면 닿은 거예요)
func touched_holes() -> Array:
	if cards.is_empty():
		return []
	return _holes_in({"card": card_mm, "pitch": pitch_mm, "center": _block_center})


## 난이도: 0 = 아마(패가 커요), 1 = 프로(보통), 2 = 투어프로(아주 작아요)
const LEVEL_NAMES := ["아마", "프로", "투어프로"]
## 난이도마다 패 크기 배율 (자리 크기의 몇 %). + / - 키로 지금 난이도 크기를 바꾸면 저장돼요.
var level_sizes: Array[float] = [0.8, 0.4, 0.25]
var level := 1
## 난이도마다 한 번 더 곱하는 배율 (F2 설정이나 settings 파일의 boost_ama / boost_pro / boost_tour)
var level_boosts: Array[float] = [1.3, 1.0, 1.0]
const BOOST_MIN := 0.5
const BOOST_MAX := 2.0
const BOOST_KEYS := ["boost_ama", "boost_pro", "boost_tour"]
## 난이도마다 "조금 빗나가도 인정" 거리 (mm). 어려울수록 정확히 맞혀야 해요.
const LEVEL_MARGINS := [40.0, 25.0, 10.0]


func _ready() -> void:
	level_sizes[1] = float(SettingsStore.get_value("deck", "size_pro", level_sizes[1]))
	level_sizes[0] = float(SettingsStore.get_value("deck", "size_ama", level_sizes[0]))
	level_sizes[2] = float(SettingsStore.get_value("deck", "size_tour", level_sizes[2]))
	for i in range(level_sizes.size()):
		level_sizes[i] = clampf(level_sizes[i], 0.2, 1.0)
	for i in range(level_boosts.size()):
		level_boosts[i] = clampf(float(SettingsStore.get_value("deck", BOOST_KEYS[i], level_boosts[i])), BOOST_MIN, BOOST_MAX)
	level = clampi(int(SettingsStore.get_value("deck", "level", level)), 0, 2)
	size_factor = level_sizes[level]
	hit_margin_mm = LEVEL_MARGINS[level]
	spread_factor = clampf(float(SettingsStore.get_value("deck", "card_spread", spread_factor)), 0.4, 1.0)
	for axis in 2:
		var key: String = ["ama_gap_x_mm", "ama_gap_y_mm"][axis]
		var value = SettingsStore.get_value("deck", key, null)
		if value == null:
			SettingsStore.set_values("deck", {key: ama_gap_mm[axis]})  # 파일에서 보고 고칠 수 있게
		elif value is float or value is int:
			ama_gap_mm[axis] = clampf(float(value), 0.0, 200.0)


## 카드 크기 배율을 바꾸고(+ / - 키) 저장해요. 바뀐 배율을 돌려줘요.
func change_size(step: float) -> float:
	size_factor = clampf(snappedf(size_factor + step, 0.05), 0.2, 1.0)
	level_sizes[level] = size_factor
	_save()
	relayout()
	return size_factor


## 카드 간격 배율을 바꾸고([ / ] 키) 저장해요. 바뀐 배율을 돌려줘요.
func change_spread(step: float) -> float:
	spread_factor = clampf(snappedf(spread_factor + step, 0.05), 0.4, 1.0)
	_save()
	relayout()
	return spread_factor


## 난이도를 바꿔요. 매트 위 패 크기가 바로 바뀌어요.
func set_level(value: int) -> void:
	level = clampi(value, 0, 2)
	size_factor = level_sizes[level]
	hit_margin_mm = LEVEL_MARGINS[level]
	_save()
	relayout()


## 난이도별 배율을 바꾸고 저장해요. (F2 설정)
func set_boosts(values: Array) -> void:
	for i in range(level_boosts.size()):
		level_boosts[i] = clampf(float(values[i]), BOOST_MIN, BOOST_MAX)
	_save()
	relayout()


func level_name() -> String:
	return LEVEL_NAMES[level]


func _save() -> void:
	SettingsStore.set_values("deck", {"size_pro": level_sizes[1], "size_ama": level_sizes[0],
		"size_tour": level_sizes[2], "level": level, "card_spread": spread_factor,
		"boost_ama": level_boosts[0], "boost_pro": level_boosts[1], "boost_tour": level_boosts[2]})


## 섞지 않고 자리와 크기만 다시 맞춰요. (매트 크기나 좌표 맞추기가 바뀌었을 때)
func relayout() -> void:
	fit_to_mat()
	if is_dealing:
		layout_changed.emit()
		return  # 패를 돌리는 중에는 움직이지 않아요. 다 돌리고 나서 다시 맞춰요.
	for i in range(cards.size()):
		var card := cards[i]
		var center := card_center_mm(i)
		card.position = mapping.mm_to_pixel(center)
		card.rotation_degrees = card_rotation_deg
		# 이 자리가 화면에서 차지하는 크기(픽셀) 안에, 카드의 원래 비율을 지키며 꽉 차게 넣어요.
		# (가로·세로 배율을 따로 정하면 프로젝터 그림이 매트에 맞춰 늘어난 만큼 패가 찌그러져요)
		var slot_px := mapping.mm_size_to_pixel(center, card_mm)
		var k := fit_scale(slot_px, _is_sideways())
		card.base_scale = Vector2(k, k)
		if not card.is_flipping:
			card.scale = card.base_scale
	layout_changed.emit()


## 카드 한 장의 배율 하나(가로·세로 같은 값)를 정해요.
## slot_px = 카드가 화면에서 차지할 자리의 크기 (가로, 세로 픽셀)
## sideways = 카드를 90도 돌려 눕혔는지 (그러면 카드의 긴 변이 화면의 가로가 돼요)
## 카드의 원래 비율(Card.CARD_SIZE 140:220)을 지키면서 자리 안에 들어가는 가장 큰 배율이에요.
static func fit_scale(slot_px: Vector2, sideways: bool) -> float:
	var along := slot_px.x if sideways else slot_px.y   # 카드의 긴 변이 놓이는 쪽 길이
	var across := slot_px.y if sideways else slot_px.x  # 카드의 짧은 변이 놓이는 쪽 길이
	return minf(along / Card.CARD_SIZE.y, across / Card.CARD_SIZE.x)


func _is_sideways() -> bool:
	return absi(roundi(card_rotation_deg / 90.0)) % 2 == 1


## 이 점(화면 좌표) 위에 있는 카드를 찾아줘요. 없으면 null 이에요.
## 마우스 클릭이든 골프공이든 이 함수 하나로 확인해요.
## 패에 딱 안 올라가도 가장자리에서 hit_margin_mm 안이면 가장 가까운 패로 쳐줘요.
func card_at(global_point: Vector2) -> Card:
	if is_dealing:
		return null  # 패를 돌리는 중이에요
	for card in cards:
		if card.contains_point(global_point):
			return card
	var margin_mm := hit_margin_mm
	if level == 0:
		# 아마: 패 사이 틈 어디에 멈춰도 가장 가까운 패. 단, 가져가서 빈 자리 위는 "빈 곳"
		for card in cards:
			if card.is_removed and Rect2(-Card.CARD_SIZE / 2, Card.CARD_SIZE).has_point(card.to_local(global_point)):
				return null
		margin_mm = maxf(margin_mm, maxf(gap_mm.x, gap_mm.y))
	var margin := margin_mm * Card.CARD_SIZE.y / maxf(card_mm.x, card_mm.y)
	var best: Card = null
	var best_dist := INF
	for card in cards:
		if card.contains_point(global_point, margin):
			var dist := card.global_position.distance_to(global_point)
			if dist < best_dist:
				best = card
				best_dist = dist
	return best


## 앞면이 보이는 카드가 몇 장인지 세어요.
func face_up_count() -> int:
	var count := 0
	for card in cards:
		if card.is_face_up:
			count += 1
	return count
