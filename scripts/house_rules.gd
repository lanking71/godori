class_name HouseRules
extends Resource
## 동네마다 조금씩 다른 섯다 규칙을 모아 두는 설정이에요.
## 인스펙터에서 체크를 켜고 끄면 규칙이 바뀌어요.

## 켜면 18광땡이 13광땡보다 세요. 끄면 둘이 같은 순위예요.
@export var eighteen_beats_thirteen: bool = false
## 암행어사(4월 열끗 + 7월 열끗)가 13·18광땡을 잡을 수 있는지
@export var use_amhaeng_eosa: bool = true
## 땡잡이(3월 광 + 7월 열끗)가 1땡 ~ 9땡을 잡을 수 있는지
@export var use_ddaeng_jabi: bool = true
## 구사(4월 + 9월): 다른 사람 중 제일 센 패가 알리 이하면 다시 하기
@export var use_gusa: bool = true
## 멍텅구리구사(4월 열끗 + 9월 열끗): 다른 사람 중 제일 센 패가 9땡 이하면 다시 하기
@export var use_meongteongguri_gusa: bool = true
