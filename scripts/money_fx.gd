class_name MoneyFx
extends Node2D
## 돈 획득 표시: 적을 처치한 자리(또는 돈을 번 BANK 위)에 작은 동전과 "+5" 숫자가 떠올랐다 사라진다.
## BANK 보너스가 섞인 돈은 테두리가 BANK 색(보라)이다.
## 성능: CritFx처럼 표시마다 노드를 만들지 않는다. 이 노드 하나가 고정 크기 배열(MAX_SHOWN칸)을
## 돌려 쓰고, 동전은 NeonDraw로 묶어 한 번에 그린다. 칸이 다 차면 가장 오래된 표시를 덮어쓴다.
## 가까운 자리(MERGE_DIST)에서 MERGE_TIME 안에 또 돈이 들어오면 (SPLITTER 무리, 범위 공격)
## 새로 띄우지 않고 그 숫자에 더한다.

const MAX_SHOWN := 24
const DURATION := 0.9
const POP_TIME := 0.1
const MERGE_TIME := 0.25
const MERGE_DIST := 36.0
const RISE := 30.0
const FONT_SIZE := 24
const COIN_R := 8.0
const COLOR := Color(1.0, 0.85, 0.1)
const BANK_COLOR := Color(0.8, 0.45, 1.0)

static var _font: Font

## 칸마다: 위치(이 노드 좌표), 지난 시간(<0이면 빈 칸), 금액, BANK 보너스가 섞였는지, 띄운 순서
var _pos := PackedVector2Array()
var _age := PackedFloat32Array()
var _amount := PackedInt32Array()
var _bank := PackedByteArray()
var _order := PackedInt64Array()
var _next_order := 0
var _active := 0


func _ready() -> void:
	z_index = 4
	if _font == null:
		_font = Hud.font_weight(800)
	_pos.resize(MAX_SHOWN)
	_age.resize(MAX_SHOWN)
	_amount.resize(MAX_SHOWN)
	_bank.resize(MAX_SHOWN)
	_order.resize(MAX_SHOWN)
	_age.fill(-1.0)
	set_process(false)


## global_pos(전역)에 +amount 표시. bank면 BANK 색 테두리.
func spawn(global_pos: Vector2, amount: int, bank := false) -> void:
	if amount <= 0 or _pos.is_empty():
		return
	var p := to_local(global_pos)
	var slot := -1
	var oldest := -1
	for i in MAX_SHOWN:
		var a := _age[i]
		if a < 0.0:
			if slot < 0:
				slot = i
			continue
		if a < MERGE_TIME and _pos[i].distance_squared_to(p) < MERGE_DIST * MERGE_DIST:
			_amount[i] += amount
			if bank:
				_bank[i] = 1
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
	_bank[slot] = 1 if bank else 0
	_order[slot] = _next_order
	_next_order += 1
	set_process(true)
	queue_redraw()


## 지금 떠 있는 표시 수
func shown_count() -> int:
	return _active


## 떠 있는 표시들의 금액 (테스트용)
func shown_amounts() -> Array[int]:
	var out: Array[int] = []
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


## 표시 하나의 (떠오른 위치, 크기, 투명도)
func _frame(i: int) -> Array:
	var a := _age[i]
	var k := a / DURATION
	var pop := clampf(a / POP_TIME, 0.0, 1.0)
	var s := lerpf(1.4, 1.0, pop * pop * (3.0 - 2.0 * pop))
	var fade := clampf((1.0 - k) / 0.35, 0.0, 1.0)
	return [_pos[i] + Vector2(0.0, -6.0 - RISE * (1.0 - (1.0 - k) * (1.0 - k))), s, fade]


func _text_width(i: int) -> float:
	return _font.get_string_size("+%d" % _amount[i], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x


func _draw() -> void:
	if _active <= 0:
		return
	# 동전 (바깥 원, 테두리, 가운데 육각형)은 전부 모아 한 번에
	NeonDraw.begin(self)
	for i in MAX_SHOWN:
		if _age[i] < 0.0:
			continue
		var f := _frame(i)
		var s: float = f[1]
		var fade: float = f[2]
		var w := _text_width(i) * s
		var gap := 4.0 * s
		var r := COIN_R * s
		var c: Vector2 = f[0] + Vector2(-(w + gap + r * 2.0) / 2.0 + r, 0.0)
		var rim := BANK_COLOR if _bank[i] == 1 else COLOR
		NeonDraw.circle(self, c, r + 2.0 * s, Color(rim, 0.25 * fade))
		NeonDraw.circle(self, c, r, Color(COLOR.darkened(0.7), 0.95 * fade))
		NeonDraw.arc(self, c, r, 0.0, TAU, 16, Color(COLOR.lightened(0.25), fade), 1.8 * s)
		var hex := HexGrid.corners(r * 0.5)
		hex.append(hex[0])
		for j in hex.size():
			hex[j] += c
		NeonDraw.line(self, hex, Color(COLOR, fade), 1.4 * s)
	NeonDraw.flush()
	for i in MAX_SHOWN:
		if _age[i] < 0.0:
			continue
		var f := _frame(i)
		var s: float = f[1]
		var fade: float = f[2]
		var text := "+%d" % _amount[i]
		var w := _text_width(i)
		var r := COIN_R
		draw_set_transform(f[0], 0.0, Vector2(s, s))
		var base := Vector2(-(w + 4.0 + r * 2.0) / 2.0 + r * 2.0 + 4.0, FONT_SIZE * 0.36)
		var rim := BANK_COLOR if _bank[i] == 1 else COLOR.darkened(0.55)
		draw_string_outline(_font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 6,
				Color(rim, 0.85 * fade))
		draw_string(_font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE,
				Color(COLOR.lightened(0.3), fade))
	draw_set_transform(Vector2.ZERO)
