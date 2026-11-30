class_name CritFx
extends Node2D
## 치명타(CRIT LENS) 표시: 맞은 자리 위에 작은 "CRITICAL" 글자가 톡 튀어나와 떠오르며 사라진다.
## 성능: 표시마다 노드를 만들지 않는다. 이 노드 하나가 고정 크기 배열(MAX_SHOWN칸)을 돌려 쓰며
## 한 번에 그린다. 칸이 다 차면 가장 오래된 표시를 덮어쓴다.
## 같은 적이 MERGE_TIME 안에 또 치명타를 맞으면(LASER, BURN처럼 자주 때리는 타일) 새로 띄우지 않고
## 그 글자를 그 자리에서 다시 튀어나오게 한다.

const MAX_SHOWN := 16
const DURATION := 0.6
## 처음 튀어나오는 시간 (크게 → 원래 크기)
const POP_TIME := 0.1
const MERGE_TIME := 0.3
const RISE := 20.0
const FONT_SIZE := 16
const TEXT := "CRITICAL"
const COLOR := Color(1.0, 0.3, 0.6)
const TEXT_COLOR := Color(1.0, 0.88, 0.94)

static var _font: Font
static var _text_w := 0.0

## 칸마다: 위치(보드 좌표), 지난 시간(<0이면 빈 칸), 적 id
var _pos := PackedVector2Array()
var _age := PackedFloat32Array()
var _enemy := PackedInt64Array()
## 띄운 순서 (칸이 다 찼을 때 가장 먼저 띄운 것을 덮어쓴다)
var _order := PackedInt64Array()
var _next_order := 0
var _active := 0


func _ready() -> void:
	z_index = 4
	if _font == null:
		_font = Hud.font_weight(800)
		_text_w = _font.get_string_size(TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	_pos.resize(MAX_SHOWN)
	_age.resize(MAX_SHOWN)
	_enemy.resize(MAX_SHOWN)
	_order.resize(MAX_SHOWN)
	_age.fill(-1.0)
	set_process(false)


## global_pos(전역)에 치명타 표시. enemy_id가 같은 최근 표시가 있으면 그걸 다시 띄운다.
func spawn(global_pos: Vector2, enemy_id: int = 0) -> void:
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
	_enemy[slot] = enemy_id
	_order[slot] = _next_order
	_next_order += 1
	set_process(true)
	queue_redraw()


## 지금 떠 있는 표시 수
func shown_count() -> int:
	return _active


## 떠 있는 표시들의 위치 (테스트용)
func shown_positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i in MAX_SHOWN:
		if _age[i] >= 0.0:
			out.append(_pos[i])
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
	var base := Vector2(-_text_w / 2.0, FONT_SIZE * 0.36)
	for i in MAX_SHOWN:
		var a := _age[i]
		if a < 0.0:
			continue
		var k := a / DURATION
		var pop := clampf(a / POP_TIME, 0.0, 1.0)
		var s := lerpf(1.35, 1.0, pop * pop * (3.0 - 2.0 * pop))
		var fade := clampf((1.0 - k) / 0.4, 0.0, 1.0)
		draw_set_transform(_pos[i] + Vector2(0.0, -44.0 - RISE * k), 0.0, Vector2(s, s))
		draw_string_outline(_font, base, TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 5,
				Color(COLOR, 0.75 * fade))
		draw_string(_font, base, TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE,
				Color(TEXT_COLOR, fade))
	draw_set_transform(Vector2.ZERO)
