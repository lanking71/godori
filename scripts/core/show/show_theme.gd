class_name ShowTheme
extends RefCounted
## 모니터(2번 화면) 연출의 "테마 한 묶음"이에요. 게임마다 바꾸는 건 이것뿐이에요.
## 배경 색, 강조색, 조명 4색, 선수 4색, 배경 무늬 이름.
## 새 게임은 시작할 때 ShowTheme.current = 내 테마 한 줄로 바꿔요. (docs/MONITOR_DESIGN.md 참고)
## 기본값은 템플릿의 초록 펠트예요.

## 배경 위(밝게) / 아래(어둡게) 색
var top := Color(0.07, 0.27, 0.17)
var bottom := Color(0.02, 0.1, 0.07)
## 강조색 (금색): 테두리, 제목 줄, 우승 글자
var accent := Color(1.0, 0.82, 0.35)
## 네온색: 맥박 뛰는 테두리
var neon := Color(0.45, 1.0, 0.7)
## 가운데 은은한 빛 색
var glow := Color(0.3, 0.75, 0.45)
## 천천히 흔들리는 조명 4개의 색
var lights: Array[Color] = [Color(1.0, 0.62, 0.25), Color(0.35, 0.9, 0.6), Color(0.45, 0.65, 1.0), Color(1.0, 0.45, 0.6)]
## 선수 4명의 색
var players: Array[Color] = [Color(1.0, 0.45, 0.4), Color(0.45, 0.7, 1.0), Color(1.0, 0.85, 0.35), Color(0.6, 0.95, 0.55)]
## 배경 무늬 이름: felt(초록 펠트) bricks(벽돌 벽) lane(원근 레인) billiard(당구장) plain(무늬 없음)
## 다른 무늬는 ThemedBackdrop 을 상속해서 _draw_pattern() 을 덮어써요.
var pattern := "felt"
## 무대 상자의 어두운 정도 (0~1)
var stage_dark := 0.18

## 지금 쓰는 테마
static var current: ShowTheme = ShowTheme.new()


## 처음(초록 펠트) 테마로 되돌려요
static func reset_default() -> void:
	current = ShowTheme.new()


## 선수 번호(0부터)에 맞는 색. 4명보다 많으면 처음부터 다시 돌아요.
func player_color(index: int) -> Color:
	return players[posmod(index, players.size())]


## 조명 번호에 맞는 색
func light_color(index: int) -> Color:
	return lights[posmod(index, lights.size())]
