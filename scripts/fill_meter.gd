class_name FillMeter
extends Control
## 버튼 안쪽을 왼쪽부터 채우는 막대 (스킬 쿨다운). 글자 위에 옅게 덮는다.

var ratio := 1.0:
	set(value):
		value = clampf(value, 0.0, 1.0)
		if not is_equal_approx(value, ratio):
			ratio = value
			queue_redraw()
var color := Color.WHITE


func _init(c := Color.WHITE) -> void:
	color = c
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _draw() -> void:
	var inset := 3.0
	var r := Rect2(inset, inset, (size.x - inset * 2.0) * ratio, size.y - inset * 2.0)
	if r.size.x <= 0.0:
		return
	draw_rect(r, Color(color, 0.16 if ratio < 1.0 else 0.12))
	if ratio < 1.0:
		draw_rect(Rect2(r.end.x - 2.0, r.position.y, 2.0, r.size.y), Color(color, 0.9))
