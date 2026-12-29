class_name SutdaTable
extends MatGame
## 정면 화면 가운데에 매트의 패를 크게 보여 줘요. (규칙은 GameManager, 매트의 패는 Deck 이 맡아요)
## 매트의 패가 지금 있는 자리와 뒤집힌 정도를 그대로 읽어서, 패 돌리기와 뒤집기도 똑같이 보여요.

var deck: Deck


## 패 묶음 전체의 매트 영역 (mm)
func stage_area() -> Rect2:
	if deck == null or deck.cards.is_empty():
		return Rect2()
	var last := deck.rows * deck.columns - 1
	return Rect2(deck.card_center_mm(0), Vector2.ZERO).expand(deck.card_center_mm(last)) \
		.grow_individual(deck.card_mm.x / 2.0, deck.card_mm.y / 2.0, deck.card_mm.x / 2.0, deck.card_mm.y / 2.0)


## 정면에서 패 한 장의 크기 (패 비율 140:220 그대로)
func card_size(view: StageView) -> Vector2:
	var slot := Vector2(deck.card_mm.y, deck.card_mm.x) * view.mm_scale()  # 매트에서 눕힌 패를 정면에서는 세워요
	return Card.CARD_SIZE * minf(slot.x / Card.CARD_SIZE.x, slot.y / Card.CARD_SIZE.y)


func draw_target(canvas: CanvasItem, view: StageView) -> void:
	var size := card_size(view)
	for i in deck.cards.size():  # 가져간 자리는 옅은 네모
		var spot := Rect2(view.at(deck.card_center_mm(i)) - size / 2.0, size)
		canvas.draw_rect(spot, Color(1, 1, 1, 0.12), false, 2.0)
	var order := deck.cards.duplicate()
	order.sort_custom(func(a: Card, b: Card) -> bool: return a.z_index < b.z_index)
	for card: Card in order:
		if card.visible:
			_draw_card(canvas, view, card, size)
	canvas.draw_set_transform(Vector2.ZERO)


func _draw_card(canvas: CanvasItem, view: StageView, card: Card, size: Vector2) -> void:
	var wide := card.scale / card.base_scale
	if absf(wide.x) < 0.01:
		return  # 뒤집는 중에 딱 옆모습
	canvas.draw_set_transform(view.at(mapping.pixel_to_mm(card.position)),
		card.rotation - deg_to_rad(deck.card_rotation_deg), wide)
	Card.draw_picture(canvas, Rect2(-size / 2.0, size), card.image_path if card.shows_front() else "")
	if card.is_removed:  # 가져가는 중: 매트와 같이 흐려져요
		canvas.draw_rect(Rect2(-size / 2.0, size), Color(Color("06141c"), 1.0 - card.modulate.a))
