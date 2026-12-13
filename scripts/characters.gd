class_name Characters
extends RefCounted
## 동물 캐릭터 8명의 정보를 한 곳에 모아 둔 "캐릭터 명단"이에요.
## 이름, 남/여, 그림 파일, 대표 색은 여기서만 고쳐요.
##
## 쓰는 법:
##   Characters.all()                      → 8명 전체 (사전 목록)
##   Characters.get_by_id("bear_m")        → 곰돌이 정보
##   Characters.males() / Characters.females()   → 남자 줄 / 여자 줄
##   Characters.texture_of("bear_m")       → 얼굴 그림 (없으면 null)
##
## 한 명 = {"id": 짧은 이름표, "name": 이름, "female": 여자인지,
##          "animal": 동물, "image": 그림 파일 경로, "color": 대표 색}

const LIST: Array[Dictionary] = [
	{"id": "bear_m", "name": "곰돌이", "female": false, "animal": "곰",
		"image": "res://assets/characters/bear_m.svg", "color": Color(0.72, 0.48, 0.30)},
	{"id": "tiger_m", "name": "호돌이", "female": false, "animal": "호랑이",
		"image": "res://assets/characters/tiger_m.svg", "color": Color(0.98, 0.64, 0.18)},
	{"id": "rabbit_m", "name": "토돌이", "female": false, "animal": "토끼",
		"image": "res://assets/characters/rabbit_m.svg", "color": Color(0.62, 0.78, 0.96)},
	{"id": "dog_m", "name": "멍돌이", "female": false, "animal": "강아지",
		"image": "res://assets/characters/dog_m.svg", "color": Color(0.90, 0.76, 0.42)},
	{"id": "bear_f", "name": "곰순이", "female": true, "animal": "곰",
		"image": "res://assets/characters/bear_f.svg", "color": Color(0.85, 0.50, 0.45)},
	{"id": "tiger_f", "name": "호순이", "female": true, "animal": "호랑이",
		"image": "res://assets/characters/tiger_f.svg", "color": Color(1.00, 0.55, 0.30)},
	{"id": "rabbit_f", "name": "토순이", "female": true, "animal": "토끼",
		"image": "res://assets/characters/rabbit_f.svg", "color": Color(0.96, 0.62, 0.80)},
	{"id": "dog_f", "name": "멍순이", "female": true, "animal": "강아지",
		"image": "res://assets/characters/dog_f.svg", "color": Color(0.80, 0.62, 0.90)},
]


static func all() -> Array[Dictionary]:
	return LIST


## 이름표(id)로 캐릭터를 찾아요. 없으면 빈 사전.
static func get_by_id(id: String) -> Dictionary:
	for c in LIST:
		if c["id"] == id:
			return c
	return {}


static func males() -> Array[Dictionary]:
	return _by_gender(false)


static func females() -> Array[Dictionary]:
	return _by_gender(true)


## 얼굴 그림. 그림 파일이 없으면 null (그럴 땐 이름만 보여 줘요).
static func texture_of(id: String) -> Texture2D:
	var c := get_by_id(id)
	if c.is_empty() or not ResourceLoader.exists(c["image"]):
		return null
	return load(c["image"]) as Texture2D


static func name_of(id: String) -> String:
	return get_by_id(id).get("name", id)


static func color_of(id: String) -> Color:
	return get_by_id(id).get("color", Color.WHITE)


static func _by_gender(female: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c in LIST:
		if c["female"] == female:
			out.append(c)
	return out
