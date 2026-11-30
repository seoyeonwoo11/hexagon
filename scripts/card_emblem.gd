class_name CardEmblem
extends Control
## 카드와 타일 정보 창 맨 위의 육각형 그림. 타일 카드는 그 타일 아이콘(HexTile.draw_glyph),
## 장비와 강화 카드는 종류별 작은 기호. kind: 타일 종류, "gear:<id>", "boost:<id>".

var kind := ""
var color := Color.WHITE


func _init(k := "", c := Color.WHITE, px := 92.0) -> void:
	kind = k
	color = c
	custom_minimum_size = Vector2(px, px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(k: String, c: Color) -> void:
	if k == kind and c.is_equal_approx(color):
		return
	kind = k
	color = c
	queue_redraw()


## 카드 하나(Game.make_options의 항목)에 맞는 kind
static func kind_for(option: Dictionary) -> String:
	match option.get("type", ""):
		"tile":
			return option.get("kind", "")
		"gear":
			return "gear:" + str(option.get("gear", ""))
		"boost":
			return "boost:" + str(option.get("id", ""))
	return ""


func _draw() -> void:
	var c := size / 2.0
	var r := minf(size.x, size.y) * 0.46
	var hex := PackedVector2Array()
	for i in 7:
		hex.append(c + Vector2.from_angle(-PI / 2.0 + TAU * i / 6.0) * r)
	draw_colored_polygon(hex.slice(0, 6), Color(color, 0.1))
	NeonDraw.polyline(self, hex, color, 0.9, 2.0)
	draw_set_transform(c)
	var g := r * 0.48
	if kind.begins_with("gear:"):
		_draw_gear(kind.substr(5), g)
	elif kind.begins_with("boost:"):
		_draw_boost(kind.substr(6), g)
	elif kind != "":
		HexTile.draw_glyph(self, kind, g, color, 1.0)
	draw_set_transform(Vector2.ZERO)


func _line(pts: Array, w := 2.0) -> void:
	NeonDraw.polyline(self, PackedVector2Array(pts), color, 0.85, w)


func _draw_gear(id: String, r: float) -> void:
	match id:
		"scope":
			NeonDraw.arc(self, Vector2.ZERO, r * 0.7, 0.0, TAU, 32, color, 2.0)
			for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				_line([d * r * 0.35, d * r * 1.05])
		"splitter":
			_line([Vector2(0, r), Vector2(0, 0)])
			_line([Vector2(-r * 0.75, -r * 0.85), Vector2(0, 0), Vector2(r * 0.75, -r * 0.85)])
		"igniter":
			HexTile.draw_glyph(self, "burn", r, color, 1.0)
		"crit":
			_line([Vector2(0, -r), Vector2(r * 0.3, -r * 0.3), Vector2(r, 0), Vector2(r * 0.3, r * 0.3),
					Vector2(0, r), Vector2(-r * 0.3, r * 0.3), Vector2(-r, 0), Vector2(-r * 0.3, -r * 0.3),
					Vector2(0, -r)])
		"detonator":
			NeonDraw.circle(self, Vector2.ZERO, r * 0.28, color)
			for i in 8:
				var d := Vector2.from_angle(TAU * i / 8.0)
				_line([d * r * 0.5, d * r * (1.05 if i % 2 == 0 else 0.8)])
		_:
			NeonDraw.circle(self, Vector2.ZERO, r * 0.3, color)


func _draw_boost(id: String, r: float) -> void:
	match id:
		"damage":
			# 위로 솟는 화살표 (피해 증가)
			_line([Vector2(0, r), Vector2(0, -r * 0.9)])
			_line([Vector2(-r * 0.6, -r * 0.3), Vector2(0, -r * 0.95), Vector2(r * 0.6, -r * 0.3)])
		"rate":
			# 오른쪽 겹 꺾쇠 (빨라짐)
			for k in 2:
				var x := r * (-0.45 + 0.6 * k)
				_line([Vector2(x - r * 0.3, -r * 0.7), Vector2(x + r * 0.3, 0), Vector2(x - r * 0.3, r * 0.7)])
		"repair":
			_line([Vector2(0, -r * 0.85), Vector2(0, r * 0.85)], 3.0)
			_line([Vector2(-r * 0.85, 0), Vector2(r * 0.85, 0)], 3.0)
		"resonance":
			NeonDraw.circle(self, Vector2.ZERO, r * 0.2, color)
			NeonDraw.arc(self, Vector2.ZERO, r * 0.55, 0.0, TAU, 28, Color(color, 0.85), 2.0)
			NeonDraw.arc(self, Vector2.ZERO, r * 0.95, 0.0, TAU, 36, Color(color, 0.5), 2.0)
		"bounty":
			# 동전 (처치 보상)
			NeonDraw.arc(self, Vector2.ZERO, r * 0.9, 0.0, TAU, 32, color, 2.0)
			NeonDraw.circle(self, Vector2.ZERO, r * 0.35, color)
		"tuning":
			# 시계 (스킬 쿨다운)
			NeonDraw.arc(self, Vector2.ZERO, r * 0.9, 0.0, TAU, 32, color, 2.0)
			_line([Vector2(0, -r * 0.6), Vector2.ZERO, Vector2(r * 0.45, r * 0.2)])
		_:
			NeonDraw.circle(self, Vector2.ZERO, r * 0.3, color)
