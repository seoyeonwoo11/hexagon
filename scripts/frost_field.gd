class_name FrostField
extends Node2D
## FROST 타일의 감속 범위. 타일과 이웃 타일 뒤에 깔리도록 z_index를 낮춘다.
## 옅게 채운 원, 또렷한 테두리, 천천히 도는 눈금, 몇 초에 한 번 천천히 퍼지는 냉기 파동.
## 성능: 범위 그림은 사거리가 바뀔 때만 다시 그리고, 눈금 회전은 노드 rotation으로 한다.
## 매 프레임 다시 그리는 건 파동 원 하나뿐 (_Pulse).

const TICKS := 18

var tile: HexTile
var _drawn := []
var _pulse: _Pulse


func _ready() -> void:
	z_index = -1
	_pulse = _Pulse.new()
	_pulse.tile = tile
	add_child(_pulse)


func sync() -> void:
	rotation = tile._time * 0.25
	var state := [tile.effective_range(), tile.color]
	if state != _drawn:
		_drawn = state
		queue_redraw()
	if _pulse != null:
		_pulse.rotation = -rotation
		_pulse.queue_redraw()


func _draw() -> void:
	# 그리기 호출 1번으로 (NeonDraw 묶어 그리기)
	NeonDraw.begin(self)
	_draw_parts()
	NeonDraw.flush()


func _draw_parts() -> void:
	if tile == null:
		return
	var c := tile.color
	var r := tile.effective_range()
	# 범위 안을 옅게 채움 (가장자리로 갈수록 조금 진하게)
	NeonDraw.circle(self, Vector2.ZERO, r, Color(c, 0.05))
	NeonDraw.arc(self, Vector2.ZERO, r * 0.93, 0.0, TAU, 96, Color(c, 0.05), r * 0.14)
	# 테두리: 넓고 흐린 빛 + 얇고 밝은 선
	NeonDraw.arc(self, Vector2.ZERO, r, 0.0, TAU, 128, Color(c, 0.12), 8.0)
	NeonDraw.arc(self, Vector2.ZERO, r, 0.0, TAU, 128, Color(c, 0.6), 1.8)
	# 테두리 안쪽 눈금
	for i in TICKS:
		var d := Vector2.from_angle(TAU * i / TICKS)
		NeonDraw.line(self, PackedVector2Array([d * (r - 10.0), d * (r - 2.0)]), Color(c, 0.55), 1.5)


## 냉기 파동: 공격 주기와 상관없이 PERIOD초마다 하나씩, 타일에서 테두리까지 천천히 퍼지는 은은한 원.
## 보이기만 하는 효과라 게임 수치(감속, 공격 주기)에는 영향 없음.
class _Pulse extends Node2D:
	## 파동 하나가 퍼지는 데 걸리는 시간 (초). 한 번에 파동은 하나만.
	const PERIOD := 2.6
	## 가장 진할 때 선의 불투명도
	const ALPHA := 0.22
	var tile: HexTile

	func _draw() -> void:
		if tile == null:
			return
		var phase := fposmod(tile._time, PERIOD) / PERIOD
		# 처음엔 조금 빠르다가 테두리에 가까울수록 느려짐
		var ease := 1.0 - (1.0 - phase) * (1.0 - phase)
		var pr := lerpf(tile.size * 0.8, tile.effective_range() * 0.97, ease)
		# 부드럽게 나타났다가 퍼지면서 천천히 사라짐
		var a := ALPHA * smoothstep(0.0, 0.15, phase) * pow(1.0 - phase, 1.5)
		if a <= 0.005:
			return
		NeonDraw.arc(self, Vector2.ZERO, pr, 0.0, TAU, 64, Color(tile.color, a), 2.0)
