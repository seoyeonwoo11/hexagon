class_name CritFx
extends Node2D
## 치명타(CRIT LENS) 표시: 맞은 자리에서 분홍 별빛이 터지고, 큰 피해 숫자가 튀어나와 위로 떠오르며 사라진다.
## 성능: 표시마다 노드를 만들지 않는다. 이 노드 하나가 고정 크기 배열(MAX_SHOWN칸)을 돌려 쓰며
## 한 번에 그린다. 칸이 다 차면 가장 오래된 표시를 덮어쓴다.
## 같은 적이 MERGE_TIME 안에 또 치명타를 맞으면(LASER, BURN처럼 자주 때리는 타일) 새로 띄우지 않고
## 그 숫자에 더해 다시 튀어나오게 한다.

const MAX_SHOWN := 16
const DURATION := 0.75
## 처음 튀어나오는 시간 (크게 → 원래 크기)
const POP_TIME := 0.12
## 별빛이 퍼졌다 사라지는 시간
const BURST_TIME := 0.25
const MERGE_TIME := 0.3
const RISE := 40.0
const FONT_SIZE := 38
const COLOR := Color(1.0, 0.3, 0.6)
const TEXT_COLOR := Color(1.0, 0.9, 0.95)

static var _font: Font

## 칸마다: 위치(보드 좌표), 지난 시간(<0이면 빈 칸), 피해, 적 id
var _pos := PackedVector2Array()
var _age := PackedFloat32Array()
var _amount := PackedFloat32Array()
var _enemy := PackedInt64Array()
## 띄운 순서 (칸이 다 찼을 때 가장 먼저 띄운 것을 덮어쓴다)
var _order := PackedInt64Array()
var _next_order := 0
var _active := 0


func _ready() -> void:
	z_index = 4
	if _font == null:
		_font = Hud.font_weight(900)
	_pos.resize(MAX_SHOWN)
	_age.resize(MAX_SHOWN)
	_amount.resize(MAX_SHOWN)
	_enemy.resize(MAX_SHOWN)
	_order.resize(MAX_SHOWN)
	_age.fill(-1.0)
	set_process(false)


## global_pos(전역)에서 amount 피해의 치명타 표시. enemy_id가 같은 최근 표시가 있으면 거기에 더한다.
func spawn(global_pos: Vector2, amount: float, enemy_id: int = 0) -> void:
	var p := to_local(global_pos)
	var slot := -1
	var oldest := -1
	for i in MAX_SHOWN:
		var a := _age[i]
		if a < 0.0:
			if slot < 0:
				slot = i
			continue
		if enemy_id != 0 and _enemy[i] == enemy_id and a < MERGE_TIME:
			_amount[i] += amount
			_pos[i] = p
			_age[i] = 0.0
			return
		if oldest < 0 or _order[i] < _order[oldest]:
			oldest = i
	if slot < 0:
		slot = oldest
	else:
		_active += 1
	_pos[slot] = p
	_age[slot] = 0.0
	_amount[slot] = amount
	_enemy[slot] = enemy_id
	_order[slot] = _next_order
	_next_order += 1
	set_process(true)
	queue_redraw()


## 지금 떠 있는 표시 수
func shown_count() -> int:
	return _active


## i번째 떠 있는 표시의 피해 (테스트용)
func shown_amounts() -> Array[float]:
	var out: Array[float] = []
	for i in MAX_SHOWN:
		if _age[i] >= 0.0:
			out.append(_amount[i])
	return out


func _process(delta: float) -> void:
	for i in MAX_SHOWN:
		if _age[i] < 0.0:
			continue
		_age[i] += delta
		if _age[i] >= DURATION:
			_age[i] = -1.0
			_active -= 1
	if _active <= 0:
		_active = 0
		set_process(false)
	queue_redraw()


func _draw() -> void:
	if _active <= 0:
		return
	# 별빛 선은 전부 모아 한 번에 그린다
	var lines := PackedVector2Array()
	var colors := PackedColorArray()
	for i in MAX_SHOWN:
		var a := _age[i]
		if a < 0.0 or a >= BURST_TIME:
			continue
		var k := a / BURST_TIME
		var fade := 1.0 - k
		var c := _pos[i]
		# 바깥으로 튀는 빛줄기 8개 (긴 것 4, 짧은 것 4)
		for r in 8:
			var dir := Vector2.from_angle(TAU * r / 8.0 + PI / 8.0)
			var long := r % 2 == 0
			var inner := 10.0 + 22.0 * k
			var outer := inner + (46.0 if long else 24.0) * (1.0 - 0.5 * k)
			lines.append(c + dir * inner)
			lines.append(c + dir * outer)
			var col := Color.WHITE.lerp(COLOR, k) if long else COLOR
			col.a = fade
			colors.append(col)
		# 커지며 사라지는 육각형 고리
		var ring := 12.0 + 40.0 * k
		var ring_col := Color(COLOR, fade)
		for r in 6:
			lines.append(c + Vector2.from_angle(TAU * r / 6.0) * ring)
			lines.append(c + Vector2.from_angle(TAU * (r + 1) / 6.0) * ring)
			colors.append(ring_col)
	if not lines.is_empty():
		draw_multiline_colors(lines, colors, 4.0)
	for i in MAX_SHOWN:
		var a := _age[i]
		if a < 0.0:
			continue
		var k := a / DURATION
		var pop := clampf(a / POP_TIME, 0.0, 1.0)
		var scale_k := lerpf(1.7, 1.0, pop * pop * (3.0 - 2.0 * pop))
		var fade := clampf((1.0 - k) / 0.4, 0.0, 1.0)
		var text := format_amount(_amount[i])
		var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
		var at := _pos[i] + Vector2(0.0, -26.0 - RISE * k)
		draw_set_transform(at, 0.0, Vector2(scale_k, scale_k))
		var base := Vector2(-w / 2.0, FONT_SIZE * 0.35)
		draw_string_outline(_font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 10,
				Color(COLOR, 0.7 * fade))
		draw_string(_font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE,
				Color(TEXT_COLOR, fade))
	draw_set_transform(Vector2.ZERO)


## 피해 숫자를 짧게: 950 → "950!", 12400 → "12.4K!"
static func format_amount(v: float) -> String:
	if v >= 1000000.0:
		return "%.1fM!" % (v / 1000000.0)
	if v >= 10000.0:
		return "%.0fK!" % (v / 1000.0)
	if v >= 1000.0:
		return "%.1fK!" % (v / 1000.0)
	return "%d!" % roundi(v)
