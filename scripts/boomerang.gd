class_name BoomerangThrow
extends Node2D
## BOOMERANG 타일이 던지는 날들. 가까운 적 쪽으로 날을 던지면 사거리 끝까지 날아갔다가 타일로 돌아온다.
## 가는 길과 오는 길에 한 번씩, 경로에 있는 적을 모두 꿰뚫고 때린다 (같은 적은 가는 길 1번, 오는 길 1번).
## 돌아오는 길 피해가 더 세다 (tile.return_mult 배).
## 움직임: 나갈 때는 빠르게 출발해 끝에서 멈칫, 다시 빨라지며 돌아온다 (sin 곡선, 진짜 부메랑처럼).
## 공격 속도(BOOSTER, 전체 강화, 레벨)는 던지는 간격과 날아가는 속도 둘 다 올린다.
##
## 성능: 날은 노드를 따로 만들지 않고 이 노드 하나가 배열로 들고 있다 (_blades, 최대 MAX_BLADES개,
## 다 쓴 자리를 다시 씀). 그리기는 NeonDraw로 묶어 1번, 날아다니는 날이 있을 때만 다시 그린다.
## 적 목록은 날이 떠 있을 때만, 프레임마다 한 번 훑는다.

## 날아가는 평균 속도 (픽셀/초). 왕복 시간 = 2 × 사거리 / (SPEED × 공격 속도 배율)
const SPEED := 560.0
## 날 판정 반지름 (그림 크기와 같음)
const BLADE_R := 22.0
## 한 번 왕복하는 동안 도는 바퀴 수
const SPINS := 3.0
## 동시에 떠 있을 수 있는 날 수 (넘으면 가장 오래된 날을 다시 씀)
const MAX_BLADES := 8
## SPLITTER로 늘어난 날: 다른 적을 노릴 때 첫 날과 이만큼은 벌어져 있어야 함 (라디안).
## 노릴 다른 적이 없으면 첫 날 양옆으로 SPREAD만큼 벌려 던진다.
const MIN_GAP := 0.45
const SPREAD := 0.6
## 강화마다 돌아오는 길 배율 +
const UPG_RETURN := 0.05
## 잔상 (지나온 자리에 몇 개, 진행 몇 간격으로)
const GHOSTS := 3
const GHOST_STEP := 0.03
## 부메랑 모양을 몇 마디로 나눌지
const SHAPE_STEPS := 10

var tile: HexTile
## 날 하나 = {dir: 던진 방향, t: 0~1 진행, dur: 왕복 시간, reach: 사거리, out: {적 id}, back: {적 id}, live}
var _blades: Array[Dictionary] = []
var _showing := false
## 이번 판 이 타일이 던진 날 수, 돌아오는 길에 맞힌 수 (테스트, 통계용)
var thrown := 0
var return_hits := 0
var out_hits := 0


func _ready() -> void:
	z_index = 2


## 떠 있는 날 수
func active_count() -> int:
	var n := 0
	for b in _blades:
		if b["live"]:
			n += 1
	return n


## 왕복 시간(초)
func flight_time() -> float:
	return 2.0 * tile.effective_range() / (SPEED * tile.speed_mult())


## 가장 가까운 적 쪽으로 날을 던진다. 적이 없으면 false.
## 날이 여러 개면 (SPLITTER) 날마다 다른 적을 노린다: 가까운 순서로, 이미 고른 방향과 MIN_GAP 이상
## 벌어진 적만. 그런 적이 모자라면 남은 날은 첫 날 양옆으로 SPREAD씩 벌려 던진다.
func fire() -> bool:
	var target := tile.find_target()
	if target == null:
		return false
	var n := tile.target_count()
	var angles: Array[float] = []
	for e in tile.nearest_targets(64):
		if angles.size() >= n:
			break
		var a := (e.global_position - tile.global_position).angle()
		var free := true
		for b in angles:
			if absf(angle_difference(a, b)) < MIN_GAP:
				free = false
				break
		if free:
			angles.append(a)
	var base: float = angles[0]
	var k := 1
	while angles.size() < n:
		var side := 1.0 if k % 2 == 1 else -1.0
		angles.append(base + side * SPREAD * ceili(k / 2.0))
		k += 1
	for a in angles:
		_launch(Vector2.from_angle(a))
	queue_redraw()
	return true


func _launch(dir: Vector2) -> void:
	var slot: Dictionary = {}
	for b in _blades:
		if not b["live"]:
			slot = b
			break
	if slot.is_empty():
		if _blades.size() < MAX_BLADES:
			_blades.append(slot)
		else:
			# 가장 오래된(가장 많이 간) 날을 다시 쓴다
			slot = _blades[0]
			for b in _blades:
				if b["t"] > slot["t"]:
					slot = b
	slot["dir"] = dir
	slot["t"] = 0.0
	slot["dur"] = flight_time()
	slot["reach"] = tile.effective_range()
	slot["live"] = true
	slot["prev"] = Vector2.ZERO
	if slot.has("out"):
		(slot["out"] as Dictionary).clear()
		(slot["back"] as Dictionary).clear()
	else:
		slot["out"] = {}
		slot["back"] = {}
	thrown += 1


## 진행 t(0~1)일 때 날 위치 (타일 기준 로컬)
static func blade_pos(dir: Vector2, reach: float, t: float) -> Vector2:
	return dir * reach * sin(PI * clampf(t, 0.0, 1.0))


func tick(delta: float) -> void:
	var any := false
	for b in _blades:
		if b["live"]:
			any = true
			break
	if not any:
		if _showing:
			_showing = false
			queue_redraw()
		return
	_showing = true
	# 날이 닿을 수 있는 적만 한 번 골라 둔다
	var origin := tile.global_position
	var near: Array[Enemy] = []
	var reach := tile.effective_range() + BLADE_R + 40.0
	for node in get_tree().get_nodes_in_group(Enemy.GROUP):
		var e := node as Enemy
		if e != null and e.is_alive() and origin.distance_to(e.global_position) <= reach + e.radius:
			near.append(e)
	for b in _blades:
		if not b["live"]:
			continue
		var t: float = b["t"] + delta / maxf(b["dur"], 0.05)
		var going := t < 0.5
		var from: Vector2 = b["prev"]
		var to := blade_pos(b["dir"], b["reach"], t)
		b["t"] = t
		b["prev"] = to
		_sweep(b, origin + from, origin + to, going, near)
		if t >= 1.0:
			b["live"] = false
	queue_redraw()


## 이번 프레임에 날이 지나간 선분(a→b, 전역) 근처의 적을 때린다. 가는 길/오는 길마다 적 하나에 1번.
func _sweep(b: Dictionary, a: Vector2, c: Vector2, going: bool, near: Array[Enemy]) -> void:
	var hit: Dictionary = b["out"] if going else b["back"]
	for e in near:
		if not e.is_alive():
			continue
		var id := e.get_instance_id()
		if hit.has(id):
			continue
		var p := Geometry2D.get_closest_point_to_segment(e.global_position, a, c)
		if p.distance_to(e.global_position) <= BLADE_R + e.radius:
			hit[id] = true
			if going:
				out_hits += 1
				tile.apply_hit(e, tile.damage())
			else:
				return_hits += 1
				tile.apply_hit(e, tile.damage() * tile.return_mult)


func _draw() -> void:
	if tile == null:
		return
	NeonDraw.begin(self)
	for b in _blades:
		if b["live"]:
			_draw_blade(b)
	NeonDraw.flush()


## 날 하나: 지나온 자리에 옅어지는 잔상 몇 개 + 빙글빙글 도는 부메랑. 돌아오는 길엔 더 하얗고 밝게.
func _draw_blade(b: Dictionary) -> void:
	var t: float = b["t"]
	var dir: Vector2 = b["dir"]
	var reach: float = b["reach"]
	var back := t >= 0.5
	var c := tile.color.lerp(Color.WHITE, 0.4) if back else tile.color
	for k in range(GHOSTS, 0, -1):
		var tk := t - k * GHOST_STEP
		if tk <= 0.0:
			continue
		draw_blade_shape(self, blade_pos(dir, reach, tk), BLADE_R, tk * SPINS * TAU, c,
				0.5 * (1.0 - float(k) / (GHOSTS + 1)), false)
	draw_blade_shape(self, blade_pos(dir, reach, t), BLADE_R, t * SPINS * TAU, c, 1.0)


## 부메랑 모양 (반지름 1 기준): 둥글게 꺾인 가운데 선을 따라, 꺾인 곳은 두껍고 끝으로 갈수록 가늘게.
## [바깥 선, 안쪽 선] 을 한 번만 만들어 둔다.
static var _unit_shape: Array[PackedVector2Array] = []


static func _shape() -> Array[PackedVector2Array]:
	if _unit_shape.is_empty():
		var outer := PackedVector2Array()
		var inner := PackedVector2Array()
		var a := Vector2(-0.95, 0.62)
		var k := Vector2(0.0, -2.0)
		var b := Vector2(0.95, 0.62)
		for i in SHAPE_STEPS + 1:
			var s := float(i) / SHAPE_STEPS
			var p := a.lerp(k, s).lerp(k.lerp(b, s), s)
			var tan := ((k - a) * (1.0 - s) + (b - k) * s).normalized()
			var n := tan.orthogonal()
			var w := 0.07 + 0.17 * sin(PI * s)
			outer.append(p + n * w)
			inner.append(p - n * w)
		_unit_shape = [outer, inner]
	return _unit_shape


## 부메랑 모양. 타일 아이콘과 날아가는 날이 같이 쓴다. filled가 false면 테두리만 (잔상).
static func draw_blade_shape(canvas: CanvasItem, center: Vector2, r: float, angle: float, c: Color,
		intensity: float, filled := true) -> void:
	var sh := _shape()
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for p in sh[0]:
		outer.append(center + (p * r).rotated(angle))
	for p in sh[1]:
		inner.append(center + (p * r).rotated(angle))
	if filled:
		# 오목한 모양이라 마디마다 작은 사각형으로 나눠 채운다 (NeonDraw.fill은 볼록 다각형만)
		var fc := Color(c, 0.3 * intensity)
		for i in outer.size() - 1:
			NeonDraw.fill(canvas, PackedVector2Array([outer[i], outer[i + 1], inner[i + 1], inner[i]]), fc)
	var ring := outer.duplicate()
	for i in range(inner.size() - 1, -1, -1):
		ring.append(inner[i])
	ring.append(outer[0])
	if filled:
		NeonDraw.polyline(canvas, ring, c, intensity * 0.9, 2.0)
	else:
		NeonDraw.line(canvas, ring, Color(c, intensity), 1.5)
