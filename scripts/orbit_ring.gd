class_name OrbitRing
extends Node2D
## ORBIT 타일의 도는 구체를 그린다. 이웃 타일과 적 위에 보이도록 z_index를 높인다.
## 움직임과 피해 계산은 HexTile이 하고, 여기서는 그리기만 한다.
## 성능: 구체는 각도 0 기준으로 한 번만 그리고, 회전은 노드 rotation으로 한다 (HexTile이 맞춤).

const TRAIL_STEPS := 10
const TRAIL_ARC := 0.5
const TRAIL_ALPHA := 0.22
## 구체 색을 타일 색보다 이만큼 어둡게 (눈부심 줄이기)
const ORB_DARKEN := 0.08

var tile: HexTile
var _drawn := []


func _ready() -> void:
	z_index = 2


## 구체 수나 반지름이 바뀌었을 때만 다시 그린다.
func sync() -> void:
	var state := [tile.orb_count(), tile.effective_range(), tile.color]
	if state != _drawn:
		_drawn = state
		queue_redraw()


func _draw() -> void:
	# 그리기 호출 1번으로 (NeonDraw 묶어 그리기)
	NeonDraw.begin(self)
	_draw_parts()
	NeonDraw.flush()


func _draw_parts() -> void:
	if tile == null:
		return
	# 눈부심 줄이기: 구체가 여러 개 겹쳐 돌면 화면이 분홍으로 덮여 눈이 아팠다.
	# 구체 색을 살짝 어둡게 하고, 채움·빛 번짐·꼬리를 줄이고, 흰 점은 뺐다. 판정 크기(ORB_RADIUS)는 그대로.
	var c := tile.color.darkened(ORB_DARKEN)
	var r := tile.effective_range()
	# 희미한 궤도선
	NeonDraw.arc(self, Vector2.ZERO, r, 0.0, TAU, 96, Color(c, 0.06), 1.0)
	var n := tile.orb_count()
	for i in n:
		var a := TAU * i / n
		var orb_r := HexTile.ORB_RADIUS
		# 꼬리: 지나온 자리에 뒤로 갈수록 가늘고 옅어지는 원호 조각들 (짧고 옅게)
		for s in TRAIL_STEPS:
			var k := float(s) / TRAIL_STEPS
			var t0 := a - TRAIL_ARC * k
			var t1 := a - TRAIL_ARC * (k + 1.0 / TRAIL_STEPS)
			var seg := PackedVector2Array([Vector2.from_angle(t0) * r, Vector2.from_angle(t1) * r])
			NeonDraw.line(self, seg, Color(c, TRAIL_ALPHA * (1.0 - k)), orb_r * 0.8 * (1.0 - k * 0.7))
		var p := Vector2(cos(a), sin(a)) * r
		# 큰 구체: 옅은 빛 번짐 1겹 + 비치는 몸통 + 테두리 고리 + 가운데 육각형 핵 (흰 점 없음)
		NeonDraw.circle(self, p, orb_r * 1.3, Color(c, 0.08))
		NeonDraw.circle(self, p, orb_r, Color(c, 0.24))
		NeonDraw.arc(self, p, orb_r, 0.0, TAU, 40, Color(c.lightened(0.15), 0.9), 2.5)
		NeonDraw.hexagon(self, p, orb_r * 0.55, c.lightened(0.1), 0.85, 2.0, 0.45)
