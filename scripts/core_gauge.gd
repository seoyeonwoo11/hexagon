class_name CoreGauge
extends Control
## 왼쪽 위 코어 체력: 코어 타일과 같은 육각형. 둘레의 빛나는 선이 남은 체력만큼 이어지고
## (맨 위 꼭짓점에서 시계 방향), 가운데에 남은 체력 숫자. 30% 아래면 빨갛게 바뀐다.
## 값이 바뀔 때만 다시 그린다 (Game._process가 매 프레임 set_value를 부름).

const COLOR := Color(1.0, 0.2, 0.8)
const DANGER := Color(1.0, 0.28, 0.25)
const DANGER_RATIO := 0.3

var hp := 1.0
var max_hp := 1.0
var _font: Font
var _label_font: Font


func _init(px := 104.0) -> void:
	custom_minimum_size = Vector2(px, px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = Hud.font_weight(800)
	_label_font = Hud.font_weight(600)


func set_value(value: float, max_value: float) -> void:
	value = maxf(value, 0.0)
	if is_equal_approx(value, hp) and is_equal_approx(max_value, max_hp):
		return
	hp = value
	max_hp = maxf(max_value, 1.0)
	queue_redraw()


func ratio() -> float:
	return clampf(hp / max_hp, 0.0, 1.0)


func _draw() -> void:
	var c := size / 2.0
	var r := minf(size.x, size.y) * 0.46
	var low := ratio() < DANGER_RATIO
	var col := DANGER if low else COLOR
	# 꼭짓점: 맨 위(-90도)부터 시계 방향
	var pts := PackedVector2Array()
	for i in 7:
		pts.append(c + Vector2.from_angle(-PI / 2.0 + TAU * i / 6.0) * r)
	draw_colored_polygon(pts.slice(0, 6), Color(col, 0.1 if not low else 0.16))
	draw_polyline(pts, Color(col, 0.22), 3.0, true)
	# 남은 체력만큼 둘레를 따라
	var left := ratio() * 6.0
	var arc := PackedVector2Array([pts[0]])
	for i in 6:
		if left <= 0.0:
			break
		var t := minf(left, 1.0)
		arc.append(pts[i].lerp(pts[i + 1], t))
		left -= 1.0
	if arc.size() > 1:
		NeonDraw.polyline(self, arc, col, 1.0, 4.0)
	var s := "%d" % ceili(hp)
	var fs := 28 if s.length() <= 3 else 22
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(_font, Vector2(c.x - w / 2.0, c.y + fs * 0.3), s, HORIZONTAL_ALIGNMENT_LEFT, -1,
			fs, Color.WHITE if low else col.lightened(0.35))
	var tag := Loc.t("CORE")
	var tw := _label_font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	draw_string(_label_font, Vector2(c.x - tw / 2.0, c.y + r * 0.62), tag,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(col, 0.7))
