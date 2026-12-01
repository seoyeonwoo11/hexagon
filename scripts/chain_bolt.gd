class_name ChainBolt
extends Node2D
## SPARK 타일이 쏘는 번개 투사체.
## 첫 적에게 날아가 맞히면, bounce_range 안에서 아직 안 맞힌 가장 가까운 적에게 튕겨 간다.
## bounces번 튕기거나 다음 적이 없으면 사라진다. (전역 좌표로 움직이므로 보드의 enemy_layer에 둔다)
##
## 꼬리: 선 하나는 새로운 쪽 끝점이 살아 있는 동안 보인다 (날아가는 중이면 머리와 이어진 선은 계속 보임).
## (예전에는 출발점이 0.25초 만에 지워져서, 사거리가 길어지는 후반(레벨업, SCOPE)에는
## 첫 적까지 날아가는 동안 선이 사라지고 5px 점만 남아 번개가 안 보였다.)

const TRAIL_FADE := 0.25
## 머리 (밝은 점 + 옅은 빛 번짐)
const HEAD_RADIUS := 4.5
const HEAD_GLOW_RADIUS := 11.0

var color := Color(1.0, 0.85, 0.1)
var damage := 5.0
var bounces := 4
var bounce_range := 170.0
var speed := 1100.0
## 쏜 타일. 맞을 때 타일의 장비 효과(화상, 감속 등)를 적용한다.
var source: HexTile

var _target: Enemy
var _hit: Array[Enemy] = []
## 지나온 지점들 (번개 꼬리). 각 항목: [위치, 남은 시간]
var _trail: Array = []
var _done := false


func _ready() -> void:
	# 적 몸체 위에 그린다 (나중에 생긴 적에게 가려지지 않게, DRONE/BOOMERANG/광선과 같은 높이)
	z_index = 2


## from(전역)에서 출발해 first를 향해 날아간다.
func launch(from: Vector2, first: Enemy) -> void:
	global_position = from
	_target = first
	_trail.append([from, TRAIL_FADE])


func _process(delta: float) -> void:
	_age_trail(delta)
	if _done:
		if _trail.is_empty():
			queue_free()
		queue_redraw()
		return
	if _target == null or not is_instance_valid(_target) or not _target.is_alive():
		_target = _next_target(global_position)
		if _target == null:
			_finish()
			return
		# 날아가다 방향을 꺾은 곳도 꼬리에 남긴다 (꺾인 길을 따라 그려지게)
		_trail.append([global_position, TRAIL_FADE])
	var to_target := _target.global_position - global_position
	var step := speed * delta
	if to_target.length() <= step:
		global_position = _target.global_position
		_hit_target()
	else:
		global_position += to_target.normalized() * step
	queue_redraw()


func _hit_target() -> void:
	var enemy := _target
	_hit.append(enemy)
	_trail.append([global_position, TRAIL_FADE])
	if is_instance_valid(source):
		source.apply_hit(enemy, damage)
	else:
		enemy.take_damage(damage)
	if _hit.size() > bounces:
		_finish()
		return
	_target = _next_target(global_position)
	if _target == null:
		_finish()


func _next_target(from: Vector2) -> Enemy:
	var best: Enemy = null
	var best_dist := bounce_range
	for node in get_tree().get_nodes_in_group(Enemy.GROUP):
		var enemy := node as Enemy
		if enemy == null or not enemy.is_alive() or _hit.has(enemy):
			continue
		var d := from.distance_to(enemy.global_position)
		if d <= best_dist:
			best = enemy
			best_dist = d
	return best


## 꼬리 점들의 남은 시간을 줄이고, 더는 그릴 선이 없는 점만 지운다.
## 점 i와 i+1을 잇는 선은 점 i+1(새로운 쪽)이 살아 있는 동안 보이므로, 점 i는 그때까지 남긴다.
## 날아가는 중이면 마지막 점은 머리와 이어지는 선의 시작이라 남긴다.
func _age_trail(delta: float) -> void:
	for p in _trail:
		p[1] -= delta
	var n := _trail.size()
	var first_alive := n
	for i in n:
		if _trail[i][1] > 0.0:
			first_alive = i
			break
	var keep_from: int
	if first_alive < n:
		keep_from = maxi(first_alive - 1, 0)
	elif not _done:
		keep_from = maxi(n - 1, 0)
	else:
		keep_from = n
	if keep_from > 0:
		_trail = _trail.slice(keep_from)


func _finish() -> void:
	_done = true
	_trail.append([global_position, TRAIL_FADE])


func hit_count() -> int:
	return _hit.size()


func _draw() -> void:
	# 지나온 지점들을 지그재그 번개로 잇는다 (로컬 좌표로 변환). 전부 모아 한 번에 그린다.
	NeonDraw.begin(self)
	var pts: Array = _trail.duplicate()
	if not _done:
		pts.append([global_position, TRAIL_FADE])
	for i in range(pts.size() - 1):
		var a: Vector2 = to_local(pts[i][0])
		var b: Vector2 = to_local(pts[i + 1][0])
		var alpha := clampf(float(pts[i + 1][1]) / TRAIL_FADE, 0.0, 1.0)
		if alpha <= 0.0 or a.is_equal_approx(b):
			continue
		NeonDraw.polyline(self, _zigzag(a, b), color, alpha, 2.0)
	if not _done:
		NeonDraw.circle(self, Vector2.ZERO, HEAD_GLOW_RADIUS, Color(color, 0.22))
		NeonDraw.circle(self, Vector2.ZERO, HEAD_RADIUS, color.lightened(0.6))
	NeonDraw.flush()


func _zigzag(a: Vector2, b: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array([a])
	var segments := maxi(2, int(a.distance_to(b) / 24.0))
	var normal := (b - a).orthogonal().normalized()
	for i in range(1, segments):
		var t := float(i) / segments
		pts.append(a.lerp(b, t) + normal * randf_range(-7.0, 7.0))
	pts.append(b)
	return pts
