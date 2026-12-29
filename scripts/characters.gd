class_name Characters
extends RefCounted
## 선수로 고르는 바다 친구 8명의 이름, 색, 그림을 찾아 주는 "명단"이에요.
## 진짜 정보는 모든 게임이 같이 쓰는 SeaFriends(core/sea_friends.gd)에 있고, 여기서는 꺼내 주기만 해요.
##   Characters.name_of("penguin")     → "펭귄"
##   Characters.texture_of("penguin")  → 얼굴 그림 (없으면 null)


static func name_of(id: String) -> String:
	return SeaFriends.NAMES.get(id, id)


## 이름 글씨와 테두리에 쓰는 색. 펭귄처럼 어두운 색은 검은 화면에서도 보이게 밝게 해요.
static func color_of(id: String) -> Color:
	var color: Color = SeaFriends.COLORS.get(id, Color.WHITE)
	return color if color.get_luminance() > 0.3 else color.lightened(0.55)


## 얼굴 그림. 모르는 이름표면 null (그럴 땐 이름만 보여 줘요).
static func texture_of(id: String) -> Texture2D:
	if not id in SeaFriends.IDS:
		return null
	return load(SeaFriends.face_path(id)) as Texture2D
