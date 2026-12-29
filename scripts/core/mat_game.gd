class_name MatGame
extends Node2D
## 게임 규칙의 "약속(틀)" 이에요. 새 게임은 이 파일을 고치지 말고,
## scripts/game/ 에 `extends MatGame` 파일을 만들어 아래 함수들을 채워요.
##
## 이 노드는 매트 창(프로젝터) 안에 들어가요. 여기서 그린 것은 매트 바닥에 비쳐요.
## 위치는 매트 mm 로 계산하고, 화면 픽셀로는 mapping 이 바꿔 줘요.
## 매트에는 글자를 쓰지 않아요. 글자는 돌려주는 값으로 2번 모니터에 보여 줘요.

## 매트 mm ↔ 화면 픽셀 번역기 (main 이 넣어 줘요)
var mapping: MatMapping


## 게임 이름 (모니터 위쪽 큰 글씨)
func title() -> String:
	return "새 게임"


## 영어 제목을 비워 두면 가운데에 제목 하나만 보여요.
func title_en() -> String:
	return ""


## 크게 보여 줄 목표의 매트 영역(mm)입니다. 비워 두면 기존 무대를 써요.
func stage_area() -> Rect2:
	return Rect2()


## 위치는 view.at(mm), 길이는 mm에 view.mm_scale()을 곱해서 그려요.
func draw_target(_canvas: CanvasItem, _view: StageView) -> void:
	pass


## 처음 메뉴에 보여 줄 값. 쓸 수 있는 칸은 StartMenu 설명을 봐요. 비워 두면 메뉴 없이 바로 시작해요.
func start_menu() -> Dictionary:
	return {}


## [게임 시작]을 눌렀어요. choice = {"players": ["penguin", "seal"], "count": 2, "holes": 9, "level": 0, "mulligans": 3}
## 값을 기억해 두고 reset() 을 불러요.
func begin(_choice: Dictionary) -> void:
	reset()


## [규칙 보기] 창의 글. 한 줄에 규칙 하나. choice 는 begin() 과 같은 값이에요. 숫자는 게임 상수와 choice 에서 읽어요.
func rules_lines(_choice: Dictionary) -> Array[String]:
	return []


## 규칙 창 왼쪽 그림 (선택). 받은 네모 안에만 그려요. 안 쓰면 빈 Callable()
func rules_picture() -> Callable:
	return Callable()


## 경기가 끝났으면 우승 화면에 보낼 값 (ResultCards.show_champion 설명). 아직이면 빈 값
func champion() -> Dictionary:
	return {}


## 처음부터 다시 (R 키, "다시 하기" 버튼). 고른 인원, 홀, 난이도는 그대로예요.
func reset() -> void:
	queue_redraw()


## 매트 맞추기나 매트 크기가 바뀌어서 다시 그려야 할 때
func relayout() -> void:
	queue_redraw()


## 공이 멈췄어요. point = 매트 화면 픽셀, mm = 매트 위 실제 자리.
## 돌려주는 값: {"text": 모니터에 보여 줄 글, "hit": 맞혔는지, "nearest": 빗나갔을 때 확인용 글(선택)}
## 맞힌 곳의 중심을 "hit_mm": Vector2로 보내면 그곳에서 빛 고리가 퍼져요.
## 생략하면 공이 멈춘 자리를 쓰고, 점수 판정은 항상 원래 mm로 해요.
func ball_stopped(_point: Vector2, _mm: Vector2) -> Dictionary:
	return {"text": "", "hit": false}


## 공이 매트 밖으로 나갔어요.
func ball_lost() -> Dictionary:
	return {"text": "공이 매트 밖으로 나갔어요", "hit": false}


## 멀리건 = 방금 친 공을 없던 일로 하고 다시 치기. 사람마다, 홀마다 고른 수만큼이고 새 홀에는 다시 가득 차요.
## 세는 일은 Mulligans 가 해 줘요. 빗나간 공(ball_stopped, ball_lost)은 게임이 저절로 하나 줄이고 다시 치게 해요.
## 다 썼으면 그 공은 0점이에요. 맞힌 공이 마음에 안 들 때만 버튼으로 써요.
## 안 쓰는 게임은 아래 네 함수를 그대로 두고, start_menu()에 "mulligan": false 를 넣어요.
## 한 홀에 몇 번인지 (0~3)
func mulligan_total() -> int:
	return 0


## 지금 차례인 사람에게 남은 수
func mulligan_left() -> int:
	return 0


## 무를 공이 있는지. 공이 구르는 중과 매트 맞추기 중에는 main이 따로 막아요.
func can_mulligan() -> bool:
	return false


## 방금 센 공을 치기 전으로 되돌리고 남은 수를 하나 줄여요. 되돌렸으면 true
func use_mulligan() -> bool:
	return false


## 처음 메뉴에서 고른 멀리건 수. 처음에는 3번이에요.
static func saved_mulligans() -> int:
	return clampi(int(SettingsStore.get_value("game", "mulligans", 3)), 0, 3)


## 터치 창이 없을 때 가로 정면 화면에 버튼을 보여 줄지. 처음 메뉴와 우승 화면은 main 이 알아서 보여 줘요.
## 게임이 따로 만든 고르기 화면이 열려 있을 때만 true 를 돌려줘요. 경기 중에는 false 여야 해요.
func wants_front_buttons() -> bool:
	return false


## 모니터 "차례 카드" 에 보여 줄 값 (비워 두면 기본 "연습" 카드). 쓸 수 있는 칸은 TurnHeader 설명을 봐요.
##   {"name": "토끼", "face": "캐릭터 이름표", "color": 선수색, "sub": "3번 홀 / 9홀", "hint": "남은 기회 2번",
##    "cell_count": 3, "cells": ["3", "5"], "sum": "합 8", "rows": [{"name", "color", "text", "chips"}], "active": 0}
func show_turn() -> Dictionary:
	return {}
