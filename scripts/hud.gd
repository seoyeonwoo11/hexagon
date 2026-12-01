class_name Hud
extends CanvasLayer
## 화면 위 정보와 버튼 (기준 해상도 1920x1080).
## - 왼쪽 위: 웨이브, 돈, 코어 체력 바
## - 오른쪽 위: 일시정지/배속 버튼
## - 아래 가운데: "WAVE 3", "WAVE CLEAR" 같은 짧은 안내
## - 가운데: 일시정지/게임 오버 오버레이 (화면을 어둡게 덮음)
## 일시정지 중에도 동작해야 하므로 PROCESS_MODE_ALWAYS.
## 일시정지 중에는 화면 아무 데나 누르거나 PLAY 버튼으로 이어서 한다.
## 일시정지 창 (PAUSE 버튼으로 연다): 계속 / 소리 / 게임 끝내기 버튼과 타일별 피해 표.
## 게임 끝내기는 판을 바로 끝내고 결과창으로 간다.
## 단축키: Space = 일시정지, F = 배속 전환, R = 게임 오버 후 재시작, F11 = 전체 화면.
## 터치(태블릿/웹): 모든 조작에 화면 버튼이 있다 (스킬, 옮기기, 정보 창 CLOSE, 전체 화면 FULL).
## 탭은 왼쪽 클릭으로 처리된다 (Godot의 터치 → 마우스 흉내).

signal pause_pressed
signal speed_pressed
signal restart_pressed
signal option_chosen(index: int)
signal reroll_pressed
signal upgrade_pressed
signal skill_pressed
signal move_pressed
signal endless_pressed
signal end_run_pressed
signal close_tile_pressed
## 장비 교체 창: 뺄 장비 칸을 골랐을 때 / 다른 타일 고르기
signal gear_swap_chosen(index: int)
signal gear_swap_cancelled
## 게임 끝내기 버튼을 두 번 눌렀을 때 (판을 바로 끝내고 결과창)
signal quit_pressed

const NEON_CYAN := Color(0.0, 0.95, 1.0)
const NEON_PINK := Color(1.0, 0.2, 0.8)
const NEON_YELLOW := Color(1.0, 0.85, 0.1)
const MARGIN := 40
const FONT := preload("res://assets/fonts/Orbitron.ttf")
## 일시정지 창 버튼 크기 (태블릿에서 누르기 쉽게 크게)
const PAUSE_BUTTON_SIZE := Vector2(230, 76)

var _money_label: Label
var _money_icon: CoinIcon
## 돈이 들어올 때 돈 줄이 잠깐 커지며 밝아진다 (한 번에 하나의 Tween만, 연달아 들어오면 처음부터)
var _money_row: HBoxContainer
var _money_shown := 0
var _money_tween: Tween
var _wave_label: Label
## 왼쪽 위: 코어 체력 육각형, 웨이브 진행 줄
var _core_gauge: CoreGauge
var _wave_track: WaveTrack
## 왼쪽 위 돈 아래: 전체 스탯 합계 (상점 영구 강화 + 이번 판 강화 카드). 줄마다 [그림] [이름] [값].
## 0인 스탯 줄은 숨긴다 (아무것도 없으면 칸 전체를 숨김).
var _boost_grid: GridContainer
var _boost_rows := {}
var _banner_label: Label
var _overlay: ColorRect
var _overlay_title: Label
var _overlay_sub: Label
var _stats_panel: StatsPanel
var _pause_button: Button
## 왼쪽 아래: 코어 스킬 버튼(+쿨다운 막대), 타일 옮기기 버튼
var _actions: VBoxContainer
var _skill_box: VBoxContainer
var _skill_button: Button
var _skill_fill: FillMeter
var _skill_color := Color(0, 0, 0, 0)
var _move_button: Button
var _speed_button: Button
## 일시정지 창의 버튼 줄 (계속 / 소리 / 게임 끝내기)
var _pause_actions: HBoxContainer
var _quit_button: Button
var _choice_overlay: ColorRect
var _choice_row: HBoxContainer
var _swap_overlay: ColorRect
var _swap_row: HBoxContainer
var _swap_new: Label
var _swap_new_emblem: CardEmblem
var _swap_hint: Label
## 카드 아래 다시 뽑기 버튼 (판 안 돈으로, 웨이브마다 1번)
var _reroll_button: Button
var _reroll_icon: RerollIcon
var _reroll_cost: Label
var _reroll_coin: CoinIcon
var _tile_panel: PanelContainer
var _tile_emblem: CardEmblem
var _tile_title: Label
var _tile_level: Label
var _tile_stats: RichTextLabel
var _tile_gear: Label
var _tile_next_head: Label
var _tile_next: RichTextLabel
## 정보 창 글이 바뀔 때만 다시 만든다 (Game._process가 매 프레임 부름)
var _tile_key := ""
var _tile_color := Color(0, 0, 0, 0)
var _number_re: RegEx
var _upgrade_button: Button
## 위 가운데: 최종 보스 체력 막대
var _boss_box: VBoxContainer
var _boss_wrap: MarginContainer
var _boss_label: Label
var _boss_bar: ProgressBar
var _boss_color := Color(0, 0, 0, 0)
var _boss_name := ""
## 최종 보스 클리어 화면
var _victory: ColorRect
var _victory_sub: Label
var _victory_panel: PanelContainer
var _victory_tag: Label
var _victory_unlocks: Label
## 이번 판의 스테이지 (웨이브 표시 위에 작게)
var stage := 1
var _stage_label: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := MarginContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		root.add_theme_constant_override("margin_" + side, MARGIN)
	add_child(root)

	_build_status(root)

	# 오른쪽 위 버튼
	var buttons := HBoxContainer.new()
	buttons.size_flags_horizontal = Control.SIZE_SHRINK_END
	buttons.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	buttons.add_theme_constant_override("separation", 16)
	root.add_child(buttons)
	_pause_button = _make_button(Loc.t("PAUSE"), pause_pressed)
	_speed_button = _make_button("1x", speed_pressed)
	if wants_fullscreen_button():
		buttons.add_child(make_fullscreen_button())
	buttons.add_child(_pause_button)
	buttons.add_child(_speed_button)

	# 아래 가운데 안내 문구
	_banner_label = _make_label(Color.WHITE, 56, 900, 0.3)
	_banner_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_banner_label.size_flags_vertical = Control.SIZE_SHRINK_END
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.visible = false
	root.add_child(_banner_label)

	_build_boss_bar(root)
	_build_tile_panel(root)
	_build_actions(root)
	_build_choice_overlay()
	_build_gear_swap()

	# 가운데 오버레이
	_overlay = ColorRect.new()
	_overlay.color = Color(0, 0, 0, 0.6)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# 일시정지 화면은 버튼 밖 아무 데나 눌러도(탭) 이어서 한다. 키보드가 없는 모바일용.
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.gui_input.connect(_on_overlay_input)
	_overlay.visible = false
	add_child(_overlay)
	var center := VBoxContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	center.grow_horizontal = Control.GROW_DIRECTION_BOTH
	center.grow_vertical = Control.GROW_DIRECTION_BOTH
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 18)
	_overlay.add_child(center)
	_overlay_title = _make_label(NEON_CYAN, 96, 900, 0.35)
	_overlay_sub = _make_label(Color(1, 1, 1, 0.85), 28, 500)
	for l in [_overlay_title, _overlay_sub]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		center.add_child(l)
	_build_pause_actions(center)
	# 일시정지 때만: 타일별 웨이브 피해 표
	_stats_panel = StatsPanel.new()
	_stats_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_stats_panel.visible = false
	center.add_child(_stats_panel)
	# 오른쪽 위 버튼(PAUSE/PLAY, 배속)은 어두운 일시정지 화면 위에 그려서 밝게 보이게 한다.
	var top := MarginContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		top.add_theme_constant_override("margin_" + side, MARGIN)
	add_child(top)
	buttons.reparent(top, false)
	_build_victory()


func set_money(value: int) -> void:
	_money_label.text = "%d" % value
	if value > _money_shown:
		_pulse_money()
	_money_shown = value


const MONEY_PULSE_SCALE := 1.18
const MONEY_PULSE_TIME := 0.22


func _pulse_money() -> void:
	if _money_row == null or not _money_row.is_inside_tree():
		return
	if _money_tween != null and _money_tween.is_valid():
		_money_tween.kill()
	_money_row.pivot_offset = Vector2(0.0, _money_row.size.y / 2.0)
	_money_row.scale = Vector2.ONE * MONEY_PULSE_SCALE
	_money_row.modulate = Color(1.6, 1.6, 1.6)
	_money_tween = create_tween().set_parallel()
	_money_tween.tween_property(_money_row, "scale", Vector2.ONE, MONEY_PULSE_TIME) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_money_tween.tween_property(_money_row, "modulate", Color.WHITE, MONEY_PULSE_TIME)


## 목표(FINAL_WAVE)까지는 "WAVE 12 / 30", 무한 모드에서는 "WAVE 31  ENDLESS".
## 그 위 작은 글씨로 스테이지 (스테이지 색).
func set_wave(value: int, endless := false) -> void:
	if endless:
		_wave_label.text = Loc.t("WAVE %d  ENDLESS") % value
	else:
		_wave_label.text = Loc.t("WAVE %d / %d") % [value, EnemyDefs.FINAL_WAVE]
	_stage_label.text = StageDefs.title(stage)
	_stage_label.label_settings.font_color = StageDefs.color(stage)
	_stage_label.label_settings.shadow_color = Color(StageDefs.color(stage), 0.25)
	_wave_track.visible = not endless
	_wave_track.set_progress(value, StageDefs.color(stage))


## 왼쪽 위: [코어 체력 육각형] [스테이지 / 웨이브 / 진행 줄 / 돈]
func _build_status(root: MarginContainer) -> void:
	var status := HBoxContainer.new()
	status.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	status.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status.add_theme_constant_override("separation", 20)
	root.add_child(status)
	_core_gauge = CoreGauge.new(112.0)
	_core_gauge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	status.add_child(_core_gauge)
	var info := VBoxContainer.new()
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_theme_constant_override("separation", 4)
	status.add_child(info)
	_stage_label = _make_label(NEON_CYAN, 20, 700, 0.25)
	_wave_label = _make_label(NEON_CYAN, 38, 800, 0.25)
	_wave_track = WaveTrack.new()
	info.add_child(_stage_label)
	info.add_child(_wave_label)
	info.add_child(_wave_track)
	info.add_child(_spacer(6))
	_money_label = _make_label(NEON_YELLOW, 30, 700)
	var money_row := HBoxContainer.new()
	_money_row = money_row
	money_row.add_theme_constant_override("separation", 10)
	money_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_money_icon = CoinIcon.new(32.0)
	_money_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	money_row.add_child(_money_icon)
	money_row.add_child(_money_label)
	info.add_child(money_row)
	_build_boosts(info)


## 스탯 합계 줄: [stat 키, 그림(CardEmblem boost:<id>), 이름]. 색은 강화 카드, 없으면 상점 강화 색.
const BOOST_ROWS := [
	["damage", "damage", "DAMAGE"],
	["rate", "rate", "ATTACK SPEED"],
	["resonance", "resonance", "DAMAGE PER WAVE"],
	["core_hp", "repair", "CORE HP"],
	["tile_hp", "repair", "TILE HP"],
	["bounty", "bounty", "KILL REWARD"],
	["cooldown", "tuning", "SKILL COOLDOWN"],
]
const BOOST_ICON := 24.0


func _build_boosts(info: VBoxContainer) -> void:
	_boost_grid = GridContainer.new()
	_boost_grid.columns = 3
	_boost_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boost_grid.add_theme_constant_override("h_separation", 10)
	_boost_grid.add_theme_constant_override("v_separation", 3)
	_boost_grid.visible = false
	var colors := {}
	for u in Meta.UPGRADES:
		colors[u["id"]] = u["color"]
	for b in Game.BOOSTS:
		colors[b["id"]] = b["color"]
	for row in BOOST_ROWS:
		var c: Color = colors.get(row[1], Color.WHITE)
		var icon := CardEmblem.new("boost:" + row[1], c, BOOST_ICON)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var name_label := _make_label(Color(c, 0.7), 17, 600)
		name_label.text = Loc.t(row[2])
		var value_label := _make_label(c, 18, 800, 0.2)
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		for n in [icon, name_label, value_label]:
			n.visible = false
			_boost_grid.add_child(n)
		_boost_rows[row[0]] = [icon, name_label, value_label]
	var wrap := MarginContainer.new()
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_theme_constant_override("margin_top", 8)
	wrap.add_child(_boost_grid)
	info.add_child(wrap)


## Game.stat_totals()를 받아 왼쪽 위 스탯 합계를 고친다 (판 시작, 강화 카드를 고를 때, RESONANCE가 쌓일 때).
func set_boosts(totals: Dictionary) -> void:
	var any := false
	for key in _boost_rows:
		var v: float = totals.get(key, 0.0)
		var shown := v > 0.05
		var nodes: Array = _boost_rows[key]
		for n in nodes:
			n.visible = shown
		if shown:
			any = true
			(nodes[2] as Label).text = boost_text(key, v)
	_boost_grid.visible = any


static func boost_text(key: String, v: float) -> String:
	match key:
		"core_hp":
			return "+%d" % roundi(v)
		"cooldown":
			return "-%d%%" % roundi(v)
	return "+%d%%" % roundi(v)


## 테스트용: 보이는 강화 합계 줄의 값 글자 {키: 글자}
func boost_texts() -> Dictionary:
	var result := {}
	for key in _boost_rows:
		var value_label: Label = _boost_rows[key][2]
		if value_label.visible:
			result[key] = value_label.text
	return result


static func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## 보스 막대는 오른쪽 위 버튼 줄 아래로 내려서 버튼과 겹치지 않게 한다.
func _build_boss_bar(root: MarginContainer) -> void:
	_boss_wrap = MarginContainer.new()
	_boss_wrap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_boss_wrap.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_boss_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_wrap.add_theme_constant_override("margin_top", 84)
	root.add_child(_boss_wrap)
	_boss_box = VBoxContainer.new()
	_boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_box.add_theme_constant_override("separation", 8)
	_boss_box.visible = false
	_boss_wrap.add_child(_boss_box)


func show_boss_bar(boss_name: String, color: Color) -> void:
	if not color.is_equal_approx(_boss_color):
		_boss_color = color
		for c in _boss_box.get_children():
			c.queue_free()
		_boss_label = _make_label(color, 30, 800, 0.25)
		_boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_boss_box.add_child(_boss_label)
		_boss_bar = _make_bar(color)
		_boss_bar.custom_minimum_size = Vector2(640, 18)
		_boss_box.add_child(_boss_bar)
	_boss_name = boss_name
	_boss_label.text = boss_name
	_boss_box.visible = true


## enraged: 체력 절반 아래 (이름 옆에 ENRAGED)
func set_boss_hp(hp: float, max_hp: float, enraged := false) -> void:
	if _boss_bar == null:
		return
	_boss_bar.max_value = max_hp
	_boss_bar.value = hp
	_boss_label.text = Loc.t("%s  -  ENRAGED") % _boss_name if enraged else _boss_name
	# 분노하면 막대 테두리가 하얗게
	var bg := _boss_bar.get_theme_stylebox("background") as StyleBoxFlat
	if bg != null:
		bg.border_color = Color.WHITE if enraged else Color(_boss_color, 0.6)


func hide_boss_bar() -> void:
	_boss_box.visible = false


func is_boss_bar_visible() -> bool:
	return _boss_box.visible


func _build_victory() -> void:
	var gold := EnemyDefs.get_def("overlord")["color"] as Color
	_victory = ColorRect.new()
	_victory.color = Color(0, 0, 0, 0.82)
	_victory.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_victory.mouse_filter = Control.MOUSE_FILTER_STOP
	_victory.visible = false
	add_child(_victory)
	# 금빛 테두리 창 + 뒤에 큰 육각형 두 겹
	_victory_panel = PanelContainer.new()
	_victory_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_victory_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_victory_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_victory_panel.custom_minimum_size = Vector2(960, 0)
	var box := _neon_box(gold, 0.88, 28)
	box.content_margin_top = 48
	box.content_margin_bottom = 52
	box.content_margin_left = 64
	box.content_margin_right = 64
	_victory_panel.add_theme_stylebox_override("panel", box)
	_victory.add_child(_victory_panel)
	var halo := VictoryHalo.new()
	halo.color = gold
	_victory_panel.add_child(halo)
	var center := VBoxContainer.new()
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 22)
	_victory_panel.add_child(center)
	_victory_tag = _make_label(Color(gold, 0.75), 26, 600)
	var title := _make_label(gold, 120, 900, 0.4)
	title.text = Loc.t("VICTORY")
	_victory_sub = _make_label(Color(1, 1, 1, 0.9), 30, 500)
	_victory_sub.label_settings.line_spacing = 10
	# 처음 깬 스테이지면 새로 풀린 것들 (한 줄에 하나)
	_victory_unlocks = _make_label(Color.WHITE, 28, 700)
	_victory_unlocks.label_settings.line_spacing = 8
	_victory_unlocks.visible = false
	for l in [_victory_tag, title, _victory_sub, _victory_unlocks]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		center.add_child(l)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 32)
	center.add_child(row)
	var endless := make_neon_button(Loc.t("CONTINUE  ENDLESS"), gold)
	endless.custom_minimum_size = Vector2(380, 72)
	endless.add_theme_font_size_override("font_size", 26)
	endless.tooltip_text = Loc.t("Keep this run going. Every wave after %d adds shards.") \
			% EnemyDefs.FINAL_WAVE
	endless.pressed.connect(func() -> void: endless_pressed.emit())
	var end := make_neon_button(Loc.t("END RUN"), NEON_CYAN)
	end.custom_minimum_size = Vector2(300, 72)
	end.add_theme_font_size_override("font_size", 26)
	end.pressed.connect(func() -> void: end_run_pressed.emit())
	row.add_child(endless)
	row.add_child(end)


## 최종 보스 클리어 화면. shards: 이번에 받은 SHARD, clears: 지금까지 클리어 횟수,
## cleared_stage: 깬 스테이지, unlocks: 처음 깨서 새로 풀린 것들 (StageDefs.reward_lines, 번역된 글).
func show_victory(wave: int, shards: int, clears: int, cleared_stage := 1,
		unlocks: Array[String] = []) -> void:
	var c := StageDefs.color(cleared_stage)
	_victory_tag.text = Loc.t("%s CLEARED  -  %s DEFEATED") % [StageDefs.title(cleared_stage),
			EnemyDefs.get_def(StageDefs.boss(cleared_stage))["name"]]
	_victory_sub.text = Loc.t("All %d waves cleared   -   +%d shards\nClears  %d") % [wave, shards, clears]
	_victory_unlocks.text = "\n".join(unlocks)
	_victory_unlocks.label_settings.font_color = c
	_victory_unlocks.visible = not unlocks.is_empty()
	# 내용이 바뀌면 창 크기를 다시 맞춘다 (가운데 정렬 유지)
	_victory_panel.reset_size()
	_victory_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_victory.visible = true


func hide_victory() -> void:
	_victory.visible = false


func is_victory_visible() -> bool:
	return _victory.visible


func set_core(hp: float, max_hp: float) -> void:
	_core_gauge.set_value(hp, max_hp)


func set_paused(paused: bool) -> void:
	_pause_button.text = Loc.t("PLAY") if paused else Loc.t("PAUSE")


## 게임 끝내기 버튼을 쓸 수 있는지 (판이 진행 중일 때만).
func set_quit_visible(shown: bool) -> void:
	_quit_button.visible = shown


## 일시정지 창 버튼 줄: 계속 / 소리 / 게임 끝내기. 일시정지 때만 보인다.
func _build_pause_actions(center: VBoxContainer) -> void:
	_pause_actions = HBoxContainer.new()
	_pause_actions.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_pause_actions.add_theme_constant_override("separation", 24)
	_pause_actions.visible = false
	center.add_child(_pause_actions)
	var resume := make_neon_button(Loc.t("RESUME"), NEON_CYAN)
	resume.pressed.connect(func() -> void: pause_pressed.emit())
	var sound := SoundPanel.make_button()
	_quit_button = make_neon_button(Loc.t("END GAME"), NEON_PINK)
	_quit_button.pressed.connect(func() -> void: quit_pressed.emit())
	_quit_button.visible = false
	for b in [resume, sound, _quit_button]:
		b.custom_minimum_size = PAUSE_BUTTON_SIZE
		b.add_theme_font_size_override("font_size", 28)
		_pause_actions.add_child(b)


func set_speed(multiplier: float) -> void:
	_speed_button.text = "%dx" % int(multiplier)


## 아래쪽 짧은 안내 ("WAVE 3", "WAVE CLEAR" 등).
func show_banner(text: String, color := Color.WHITE) -> void:
	_banner_label.text = text
	_set_label_color(_banner_label, color)
	_banner_label.visible = true


func hide_banner() -> void:
	_banner_label.visible = false


## 화면 가운데 큰 오버레이 (일시정지, 게임 오버).
## stats를 주면 아래에 타일별 웨이브 피해 표를 같이 보여 준다 (일시정지).
func show_overlay(title: String, subtitle: String, color := NEON_CYAN,
		stats: DamageStats = null) -> void:
	_overlay_title.text = title
	_overlay_sub.text = subtitle
	_overlay_sub.visible = subtitle != ""
	_set_label_color(_overlay_title, color)
	_stats_panel.visible = stats != null
	_pause_actions.visible = stats != null
	if stats != null:
		_stats_panel.show_stats(stats)
	_overlay.visible = true


func hide_overlay() -> void:
	_overlay.visible = false


func is_overlay_visible() -> bool:
	return _overlay.visible


func _on_overlay_input(event: InputEvent) -> void:
	# 탭은 Godot가 왼쪽 클릭으로 바꿔 준다 (터치 → 마우스 흉내).
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		_overlay.accept_event()
		pause_pressed.emit()


## 웨이브 클리어 카드 3장. options의 각 항목: {title, desc, color, ...}
func show_choices(options: Array) -> void:
	for child in _choice_row.get_children():
		child.queue_free()
	for i in options.size():
		var index := i
		_choice_row.add_child(_make_card(options[i], func() -> void: option_chosen.emit(index)))
	_choice_overlay.visible = true


## 다시 뽑기 버튼: cost = 다음 값, available = 이번 웨이브에 남았는지, affordable = 돈이 되는지.
## 이번 웨이브에 이미 썼으면 아이콘만 흐리게 (값 숨김), 돈이 모자라면 아이콘과 값을 흐리게.
func set_reroll(cost: int, available: bool, affordable: bool) -> void:
	if _reroll_button == null:
		return
	_reroll_cost.text = "%d" % cost
	_reroll_cost.visible = available
	_reroll_coin.visible = available
	_reroll_cost.modulate = Color.WHITE if affordable else Color(1, 1, 1, 0.35)
	_reroll_coin.dim = not affordable
	_reroll_icon.dim = not available or not affordable
	_reroll_button.disabled = not available or not affordable


## 버튼에 보이는 값 ("30", 코인 아이콘 옆). 이번 웨이브에 이미 썼으면 "".
func reroll_cost_text() -> String:
	return _reroll_cost.text if _reroll_cost.visible else ""


func hide_choices() -> void:
	_choice_overlay.visible = false


func is_choosing() -> bool:
	return _choice_overlay.visible


## 선택한 타일 정보 창. tile이 null이면 숨긴다.
func show_tile_panel(tile: HexTile, money: int) -> void:
	if tile == null or not is_instance_valid(tile):
		_tile_panel.visible = false
		return
	_tile_panel.visible = true
	_tile_title.text = tile.display_name
	_tile_level.text = "LV %d" % tile.level
	if not tile.color.is_equal_approx(_tile_color):
		_tile_color = tile.color
		_set_label_color(_tile_title, tile.color)
		_set_label_color(_tile_level, Color(tile.color, 0.75))
		var box := _neon_box(tile.color, 0.82, 18)
		box.content_margin_top = 22
		_tile_panel.add_theme_stylebox_override("panel", box)
	_tile_emblem.setup("core_" + tile.core_type if tile.kind == "core" and tile.core_type != "core" \
			else tile.kind, tile.color)
	var lines: Array[String] = []
	if tile.attack != "none":
		lines.append(Loc.t("DMG %.1f    RANGE %d") % [tile.damage(), roundi(tile.effective_range())])
		if tile.attack == "orbit":
			lines.append(Loc.t("ORBS %d    HIT EVERY %.2f S") % [tile.orb_count(), tile.interval()])
		elif tile.attack == "shock":
			lines.append(Loc.t("WAVE EVERY %.1f S    WAVE SPEED %d%%") % [tile.interval(),
					roundi(tile.wave_speed * tile.speed_mult() * 100.0)])
		else:
			lines.append(Loc.t("RATE %.1f / S") % (1.0 / tile.interval()))
	if tile.haste > 0.0:
		lines.append(Loc.t("ADJACENT TILES +%d%% SPEED") % roundi(tile.haste * 100.0))
	elif tile.attack != "none" and tile.haste_bonus() > 0.0:
		lines.append(Loc.t("BOOSTED +%d%% SPEED") % roundi(tile.haste_bonus() * 100.0))
	if tile.kill_bonus > 0.0:
		lines.append(Loc.t("KILLS PAY +%d%% $") % roundi(tile.kill_bonus * 100.0))
	if tile.income > 0:
		lines.append(Loc.t("$%d EVERY %d S IN WAVES") % [tile.income, roundi(Game.BANK_TICK)])
	if tile.attack == "laser" and tile.target_count() > 1:
		lines.append(Loc.t("BEAMS %d") % tile.target_count())
	if tile.beam:
		lines.append(Loc.t("LOCK-ON BEAM"))
	if tile.focus_max > 0:
		lines.append(Loc.t("FOCUS +%d%% / HIT (MAX x%.1f)") % [roundi(tile.focus_step * 100.0),
				1.0 + tile.focus_step * tile.focus_max])
	if tile.attack == "spark":
		lines.append(Loc.t("BOUNCES %d") % tile.bounces)
	if tile.attack == "drone":
		lines.append(Loc.t("DRONES %d") % tile.drone_count())
	if tile.pack_bonus > 0.0:
		lines.append(Loc.t("PACK %d ARCHERS (+%d%% DMG)") % [tile.linked_archers(),
				roundi(tile.pack_bonus * tile.linked_archers() * 100.0)])
	if tile.attack == "frost":
		lines.append(Loc.t("SLOW %d%%") % roundi((1.0 - tile.frost_slow) * 100.0))
	if tile.attack == "burn":
		if tile.target_count() > 1:
			lines.append(Loc.t("FLAMES %d") % tile.target_count())
		lines.append(Loc.t("BURN %.1f / S FOR %.1f S") % [tile.damage() * FlameJet.BURN_DPS_RATIO, tile.burn_time])
		lines.append(Loc.t("FIRE SPREADS ON TOUCH (%d%%)") % roundi(FlameJet.SPREAD_RATIO * 100.0))
	if tile.attack == "boomerang":
		if tile.target_count() > 1:
			lines.append(Loc.t("BLADES %d") % tile.target_count())
		lines.append(Loc.t("RETURN HIT x%.2f") % tile.return_mult)
	if tile.attack == "shock":
		lines.append(Loc.t("STUN %.1f S (BOSS %.1f S)") % [tile.stun_time, tile.stun_time * Enemy.BOSS_STUN_MULT])
	lines.append(Loc.t("HP %d / %d") % [ceili(tile.hp), ceili(tile.max_hp)])
	var stats_text := "\n".join(lines)
	if not tile.gears.is_empty():
		var lines_g: Array[String] = []
		for id in tile.gears:
			lines_g.append(Loc.t("GEAR  %s") % GearDefs.get_def(id)["name"])
		if tile.gears.size() < tile.gear_slots():
			lines_g.append(Loc.t("GEAR  EMPTY SLOT"))
		_tile_gear.text = "\n".join(lines_g)
		_set_label_color(_tile_gear, GearDefs.get_def(tile.gears[-1])["color"])
		_tile_gear.visible = true
	else:
		_tile_gear.visible = false
	var next_text := "\n".join(tile.upgrade_preview())
	var key := stats_text + "|" + next_text
	if key != _tile_key:
		_tile_key = key
		_tile_stats.text = _highlight_numbers(stats_text, Color.WHITE)
		_tile_next.text = _highlight_numbers(next_text, Color(0.6, 1.0, 0.65))
	var cost := tile.upgrade_cost()
	_upgrade_button.text = Loc.t("UPGRADE  $%d") % cost
	_upgrade_button.disabled = money < cost


## 정보 창 글: 숫자(15.7, +20, 11%, 80 / 80, $45)는 밝게, 나머지 글자는 흐리게.
func _highlight_numbers(text: String, number_color: Color) -> String:
	if _number_re == null:
		_number_re = RegEx.new()
		_number_re.compile("[+\\-]?\\$?\\d+(?:\\.\\d+)?%?(?: / \\d+)?")
	var safe := text.replace("[", "[lb]")
	return _number_re.sub(safe, "[color=#%s]$0[/color]" % number_color.to_html(false), true)


func _build_actions(root: MarginContainer) -> void:
	_actions = VBoxContainer.new()
	_actions.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_actions.size_flags_vertical = Control.SIZE_SHRINK_END
	_actions.add_theme_constant_override("separation", 14)
	root.add_child(_actions)
	_skill_box = VBoxContainer.new()
	_skill_box.add_theme_constant_override("separation", 6)
	_actions.add_child(_skill_box)
	_move_button = make_neon_button(Loc.t("MOVE"), Color.WHITE)
	_move_button.custom_minimum_size = Vector2(300, 52)
	_move_button.tooltip_text = Loc.t("Move or swap one tile per wave. Right-click cancels.")
	_move_button.pressed.connect(func() -> void: move_pressed.emit())
	_actions.add_child(_move_button)


## 코어 스킬 버튼. cooldown이 0이면 쓸 수 있음, active면 지속 중.
func set_skill(skill_name: String, color: Color, cooldown: float, max_cooldown: float,
		active: bool) -> void:
	if _skill_box == null:
		return
	if not color.is_equal_approx(_skill_color):
		# 코어 색이 바뀌면 버튼과 막대를 그 색으로 새로 만든다
		_skill_color = color
		for c in _skill_box.get_children():
			c.queue_free()
		_skill_button = make_neon_button(skill_name, color)
		_skill_button.custom_minimum_size = Vector2(300, 60)
		_skill_button.add_theme_font_size_override("font_size", 24)
		_skill_button.pressed.connect(func() -> void: skill_pressed.emit())
		_skill_box.add_child(_skill_button)
		# 쿨다운은 버튼 안을 왼쪽부터 채워 보여 준다 (따로 막대 없음)
		_skill_fill = FillMeter.new(color)
		_skill_button.add_child(_skill_fill)
	if active:
		_skill_button.text = Loc.t("%s  ON") % skill_name
	elif cooldown > 0.0:
		_skill_button.text = Loc.t("%s  %ds") % [skill_name, ceili(cooldown)]
	else:
		_skill_button.text = key_hint("%s  [Q]" % skill_name)
	_skill_button.disabled = cooldown > 0.0 and not active
	_skill_fill.ratio = 1.0 if max_cooldown <= 0.0 else 1.0 - cooldown / max_cooldown


## 타일 옮기기 버튼. charges: 이번 웨이브에 남은 횟수, active: 옮기기 모드 중.
func set_move(charges: int, active: bool) -> void:
	if _move_button == null:
		return
	if active:
		_move_button.text = key_hint(Loc.t("CANCEL MOVE  [M]"))
	else:
		_move_button.text = key_hint(Loc.t("MOVE TILE  %d  [M]") % charges)
	_move_button.disabled = charges <= 0 and not active


func _build_tile_panel(root: MarginContainer) -> void:
	_tile_panel = PanelContainer.new()
	_tile_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	_tile_panel.size_flags_vertical = Control.SIZE_SHRINK_END
	_tile_panel.custom_minimum_size = Vector2(360, 0)
	_tile_panel.add_theme_stylebox_override("panel", _neon_box(NEON_CYAN, 0.82, 18))
	_tile_panel.visible = false
	root.add_child(_tile_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_tile_panel.add_child(box)
	# 머리: 타일 아이콘 육각형 + 이름 / 레벨
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tile_emblem = CardEmblem.new("", NEON_CYAN, 64.0)
	head.add_child(_tile_emblem)
	var names := VBoxContainer.new()
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.add_theme_constant_override("separation", 0)
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tile_title = _make_label(NEON_CYAN, 30, 800)
	_tile_level = _make_label(NEON_CYAN, 18, 700)
	names.add_child(_tile_title)
	names.add_child(_tile_level)
	head.add_child(names)
	_tile_stats = _make_rich_text(Color(1, 1, 1, 0.55), 20)
	_tile_gear = _make_label(Color.WHITE, 19, 700)
	_tile_next_head = _make_label(Color(0.45, 1.0, 0.5, 0.75), 16, 700)
	_tile_next_head.text = Loc.t("NEXT LEVEL")
	_tile_next = _make_rich_text(Color(0.45, 1.0, 0.5, 0.6), 18)
	var close := make_neon_button(Loc.t("CLOSE"), Color(1, 1, 1, 0.7))
	close.custom_minimum_size = Vector2(0, 52)
	close.pressed.connect(func() -> void: close_tile_pressed.emit())
	# 강화는 돈을 쓰므로 돈 색(노랑)
	_upgrade_button = make_neon_button(Loc.t("UPGRADE"), NEON_YELLOW)
	_upgrade_button.add_theme_font_size_override("font_size", 24)
	_upgrade_button.pressed.connect(func() -> void: upgrade_pressed.emit())
	_upgrade_button.custom_minimum_size = Vector2(0, 64)
	for c in [head, _divider(), _tile_stats, _tile_gear, _divider(), _tile_next_head, _tile_next,
			_spacer(4), _upgrade_button, close]:
		box.add_child(c)


## 정보 창 구분선 (옅은 한 줄)
func _divider() -> Control:
	var line := ColorRect.new()
	line.color = Color(1, 1, 1, 0.1)
	line.custom_minimum_size = Vector2(0, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


## 숫자만 색을 바꿀 수 있는 글 (BBCode). 기본 글자색 color.
func _make_rich_text(color: Color, font_size: int) -> RichTextLabel:
	var t := RichTextLabel.new()
	t.bbcode_enabled = true
	t.fit_content = true
	t.scroll_active = false
	t.autowrap_mode = TextServer.AUTOWRAP_OFF
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.add_theme_font_override("normal_font", font_weight(500))
	t.add_theme_font_size_override("normal_font_size", font_size)
	t.add_theme_color_override("default_color", color)
	t.add_theme_constant_override("line_separation", 6)
	return t


func _build_choice_overlay() -> void:
	_choice_overlay = ColorRect.new()
	_choice_overlay.color = Color(0, 0, 0, 0.72)
	_choice_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_choice_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_choice_overlay.visible = false
	add_child(_choice_overlay)
	var center := VBoxContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	center.grow_horizontal = Control.GROW_DIRECTION_BOTH
	center.grow_vertical = Control.GROW_DIRECTION_BOTH
	center.add_theme_constant_override("separation", 36)
	_choice_overlay.add_child(center)
	var title := _make_label(Color.WHITE, 44, 800, 0.25)
	title.text = Loc.t("CHOOSE ONE")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(title)
	_choice_row = HBoxContainer.new()
	_choice_row.add_theme_constant_override("separation", 32)
	_choice_row.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(_choice_row)
	# 글자 대신 새로고침 아이콘 + 값
	_reroll_button = make_neon_button("", NEON_YELLOW)
	_reroll_button.custom_minimum_size = Vector2(180, 64)
	_reroll_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_reroll_button.tooltip_text = Loc.t("Draw 3 new cards. Once per wave, and every reroll costs more.")
	_reroll_button.pressed.connect(func() -> void: reroll_pressed.emit())
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reroll_button.add_child(row)
	_reroll_icon = RerollIcon.new()
	_reroll_icon.color = NEON_YELLOW
	_reroll_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_reroll_icon)
	_reroll_coin = CoinIcon.new(20.0)
	_reroll_coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_reroll_coin)
	_reroll_cost = _make_label(NEON_YELLOW, 24, 700)
	_reroll_cost.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_reroll_cost)
	center.add_child(_reroll_button)


## 장비 교체 창: 장비 칸이 꽉 찬 타일에 새 장비를 달 때 어느 장비를 뺄지 고른다.
## 위에 새 장비, 가운데 지금 단 장비 카드(누르면 그 장비가 빠지고 새 장비가 들어감), 아래 다른 타일 고르기.
func _build_gear_swap() -> void:
	_swap_overlay = ColorRect.new()
	_swap_overlay.color = Color(0, 0, 0, 0.72)
	_swap_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_swap_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_swap_overlay.visible = false
	# 오른쪽 클릭 = 다른 타일 고르기 (장착 모드의 오른쪽 클릭과 같게)
	_swap_overlay.gui_input.connect(func(event: InputEvent) -> void:
		var mb := event as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			_swap_overlay.accept_event()
			gear_swap_cancelled.emit())
	add_child(_swap_overlay)
	var center := VBoxContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	center.grow_horizontal = Control.GROW_DIRECTION_BOTH
	center.grow_vertical = Control.GROW_DIRECTION_BOTH
	center.add_theme_constant_override("separation", 26)
	_swap_overlay.add_child(center)
	var title := _make_label(Color.WHITE, 44, 800, 0.25)
	title.text = Loc.t("SWAP GEAR")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(title)
	# 새 장비: 작은 그림 + 이름
	var new_row := HBoxContainer.new()
	new_row.alignment = BoxContainer.ALIGNMENT_CENTER
	new_row.add_theme_constant_override("separation", 14)
	center.add_child(new_row)
	_swap_new_emblem = CardEmblem.new("", Color.WHITE, 44.0)
	_swap_new_emblem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	new_row.add_child(_swap_new_emblem)
	_swap_new = _make_label(Color.WHITE, 30, 800, 0.2)
	_swap_new.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	new_row.add_child(_swap_new)
	_swap_hint = _make_label(Color(1, 1, 1, 0.75), 22, 500)
	_swap_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(_swap_hint)
	_swap_row = HBoxContainer.new()
	_swap_row.add_theme_constant_override("separation", 32)
	_swap_row.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(_swap_row)
	var back := make_neon_button(Loc.t("PICK ANOTHER TILE"), NEON_CYAN)
	back.custom_minimum_size = Vector2(340, 68)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func() -> void: gear_swap_cancelled.emit())
	center.add_child(back)


## 장비 교체 창 열기: tile = 칸이 꽉 찬 타일, new_gear = 새로 달 장비 id.
func show_gear_swap(tile: HexTile, new_gear: String) -> void:
	var ndef := GearDefs.get_def(new_gear)
	var ncolor: Color = ndef["color"]
	_swap_new_emblem.setup("gear:" + new_gear, ncolor)
	_swap_new.text = Loc.t("NEW  %s") % ndef["name"]
	_set_label_color(_swap_new, ncolor)
	_swap_hint.text = Loc.t("%s gear slots are full. Tap the gear to take off.") \
			% tile.display_name
	for child in _swap_row.get_children():
		child.queue_free()
	for i in tile.gears.size():
		var id := tile.gears[i]
		var gdef := GearDefs.get_def(id)
		var index := i
		var card := _make_card({"type": "gear", "gear": id, "tag": "TAKE OFF",
				"title": gdef["name"], "desc": Loc.t(gdef["desc"]), "color": gdef["color"]},
				func() -> void: gear_swap_chosen.emit(index))
		_swap_row.add_child(card)
	_swap_overlay.visible = true


func hide_gear_swap() -> void:
	_swap_overlay.visible = false


func is_gear_swap_open() -> bool:
	return _swap_overlay.visible


## 카드: 위에 종류 그림(육각형), 그 아래 종류 / 이름 / 설명. 모두 가운데 정렬.
func _make_card(option: Dictionary, on_press: Callable) -> Button:
	var color: Color = option["color"]
	var card := Button.new()
	card.focus_mode = Control.FOCUS_NONE
	card.custom_minimum_size = Vector2(340, 330)
	card.add_theme_stylebox_override("normal", _neon_box(color, 0.88, 12))
	var hover := _neon_box(color, 0.88, 26)
	hover.bg_color = Color(color.darkened(0.82), 0.95)
	hover.set_border_width_all(3)
	card.add_theme_stylebox_override("hover", hover)
	card.add_theme_stylebox_override("pressed", hover)
	card.pressed.connect(on_press)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 26
	box.offset_right = -26
	box.offset_top = 30
	box.offset_bottom = -26
	box.add_theme_constant_override("separation", 10)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(box)
	var emblem := CardEmblem.new(CardEmblem.kind_for(option), color, 88.0)
	emblem.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var tag := _make_label(Color(color, 0.65), 16, 700)
	tag.text = Loc.t(option.get("tag", ""))
	var title := _make_label(color, 34, 800, 0.2)
	title.text = option["title"]
	var desc := _make_label(Color(1, 1, 1, 0.8), 19, 500)
	desc.text = option["desc"]
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(288, 0)
	desc.label_settings.line_spacing = 4
	for l in [tag, title, desc]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(emblem)
	box.add_child(_spacer(4))
	for c in [tag, title, desc]:
		box.add_child(c)
	# 설명이 길면 카드를 그만큼 길게 (Button은 안쪽 글에 맞춰 자라지 않는다)
	_fit_card.call_deferred(card, box)
	return card


func _fit_card(card: Button, box: VBoxContainer) -> void:
	if not is_instance_valid(card):
		return
	var need := box.get_combined_minimum_size().y - box.offset_bottom + box.offset_top
	if need > card.custom_minimum_size.y:
		card.custom_minimum_size.y = need


func _neon_box(color: Color, bg_alpha: float, glow: int) -> StyleBoxFlat:
	return neon_box(color, bg_alpha, glow)


static func neon_box(color: Color, bg_alpha: float, glow: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0, 0, 0, bg_alpha)
	box.border_color = color
	box.set_border_width_all(2)
	box.set_corner_radius_all(8)
	box.shadow_color = Color(color, 0.3)
	box.shadow_size = glow
	box.content_margin_left = 24
	box.content_margin_right = 24
	box.content_margin_top = 20
	box.content_margin_bottom = 20
	return box


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if is_gear_swap_open() and key.keycode == KEY_ESCAPE:
		gear_swap_cancelled.emit()
		get_viewport().set_input_as_handled()
		return
	match key.keycode:
		KEY_SPACE:
			pause_pressed.emit()
		KEY_F:
			speed_pressed.emit()
		KEY_R:
			restart_pressed.emit()
		KEY_F11:
			_toggle_fullscreen()
		KEY_Q:
			skill_pressed.emit()
		KEY_M:
			move_pressed.emit()
		_:
			return
	get_viewport().set_input_as_handled()


## 터치 화면(태블릿)에서는 키보드가 없으니 글 끝의 단축키 안내 "[Q]", "(R)", "(ENTER)"를 뺀다.
static func key_hint(text: String) -> String:
	if not DisplayServer.is_touchscreen_available():
		return text
	return strip_key_hint(text)


## 글 끝의 단축키 안내를 뺀 글 ("타일 옮기기  1  [M]" -> "타일 옮기기  1")
static func strip_key_hint(text: String) -> String:
	var re := RegEx.new()
	re.compile("\\s*[\\[(][A-Z]+[\\])]\\s*$")
	return re.sub(text, "")


## 전체 화면 버튼을 보여 줄지: 웹(브라우저)이거나 터치 화면이면.
static func wants_fullscreen_button() -> bool:
	return OS.has_feature("web") or DisplayServer.is_touchscreen_available()


## FULL 버튼 (F11과 같음). 브라우저에서는 주소창을 없애 태블릿 화면을 넓게 쓴다.
static func make_fullscreen_button() -> Button:
	var b := make_neon_button(Loc.t("FULL"), NEON_CYAN)
	b.custom_minimum_size = Vector2(130, 60)
	b.add_theme_font_size_override("font_size", 24)
	b.pressed.connect(toggle_fullscreen)
	return b


func _toggle_fullscreen() -> void:
	toggle_fullscreen()


static func toggle_fullscreen() -> void:
	var w := (Engine.get_main_loop() as SceneTree).root
	if w.mode == Window.MODE_FULLSCREEN or w.mode == Window.MODE_EXCLUSIVE_FULLSCREEN:
		w.mode = Window.MODE_MAXIMIZED
	else:
		w.mode = Window.MODE_FULLSCREEN


## SHARD 아이콘 (assets/ui/shard.svg). 글자 "샤드" 대신 쓴다.
const SHARD_ICON := preload("res://assets/ui/shard.svg")


## SHARD 아이콘 그림 (h 높이, 폭은 그림 비율대로)
static func make_shard_icon(h: float) -> TextureRect:
	var t := TextureRect.new()
	t.name = "ShardIcon"
	t.texture = SHARD_ICON
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.custom_minimum_size = Vector2(h * shard_aspect(), h)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## 그림의 폭 / 높이
static func shard_aspect() -> float:
	return float(SHARD_ICON.get_width()) / SHARD_ICON.get_height()


## 가격: 작은 SHARD 아이콘 + 숫자. center를 가운데로 그린다 (Control._draw 안에서).
static func draw_shard_price(ci: CanvasItem, font: Font, center: Vector2, amount: int,
		font_size: int, color: Color) -> void:
	var s := "%d" % amount
	var ih := font_size * 1.35
	var iw := ih * shard_aspect()
	var gap := font_size * 0.15
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var x := center.x - (iw + gap + w) / 2.0
	ci.draw_texture_rect(SHARD_ICON, Rect2(x, center.y - ih / 2.0, iw, ih), false,
			Color(1, 1, 1, color.a))
	ci.draw_string(font, Vector2(x + iw + gap, center.y + font_size * 0.35), s,
			HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


static func font_weight(weight: int) -> Font:
	var f := FontVariation.new()
	f.base_font = FONT
	var tag := TextServerManager.get_primary_interface().name_to_tag("wght")
	f.variation_opentype = {tag: weight}
	# 한글은 Orbitron에 없으므로 같은 굵기의 한글 폰트로 (Loc 참고)
	f.fallbacks = [Loc.korean_font(weight)]
	return f


## glow: 글자 뒤 빛 번짐의 세기 (0이면 없음). 작은 글자에 번짐을 주면 뿌옇게 보이므로
## 큰 제목에만 약하게 쓴다.
func _make_label(color: Color, font_size: int, weight: int, glow: float = 0.0) -> Label:
	return make_label(color, font_size, weight, glow)


static func make_label(color: Color, font_size: int, weight: int, glow: float = 0.0) -> Label:
	var label := Label.new()
	var settings := LabelSettings.new()
	settings.font = font_weight(weight)
	settings.font_size = font_size
	settings.font_color = color
	settings.shadow_color = Color(color, glow)
	settings.shadow_size = 6 if glow > 0.0 else 0
	settings.shadow_offset = Vector2.ZERO
	label.label_settings = settings
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _set_label_color(label: Label, color: Color) -> void:
	var glow := label.label_settings.shadow_color.a
	label.label_settings.font_color = color
	label.label_settings.shadow_color = Color(color, glow)


func _make_bar(color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(240, 14)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.show_percentage = false
	bar.value = 100
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(color, 0.08)
	bg.border_color = Color(color, 0.6)
	bg.set_border_width_all(2)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.shadow_color = Color(color, 0.3)
	fill.shadow_size = 4
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	return bar


func _make_button(text: String, sig: Signal) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(150, 60)
	button.add_theme_font_override("font", font_weight(700))
	button.add_theme_font_size_override("font_size", 24)
	button.add_theme_color_override("font_color", NEON_CYAN)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0, 0, 0, 0.6)
	normal.border_color = NEON_CYAN
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(6)
	normal.shadow_color = Color(NEON_CYAN, 0.35)
	normal.shadow_size = 10
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(NEON_CYAN, 0.15)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.pressed.connect(func() -> void: sig.emit())
	return button


## 다른 화면(Shop)에서도 쓰는 네온 버튼. 비활성 상태는 흐리게.
static func make_neon_button(text: String, color: Color) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_override("font", font_weight(700))
	button.add_theme_font_size_override("font_size", 22)
	button.add_theme_color_override("font_color", color)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.3))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0, 0, 0, 0.6)
	normal.border_color = color
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(6)
	normal.shadow_color = Color(color, 0.35)
	normal.shadow_size = 8
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(color, 0.15)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.border_color = Color(1, 1, 1, 0.25)
	disabled.shadow_size = 0
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_stylebox_override("disabled", disabled)
	return button


## 승리 화면 창 뒤의 큰 육각형 두 겹 (옅게).
class VictoryHalo extends Control:
	var color := Color.WHITE

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size / 2.0
		for k in 2:
			var r := size.y * (0.62 + 0.16 * k)
			var pts := PackedVector2Array()
			for i in 7:
				pts.append(c + Vector2.from_angle(-PI / 2.0 + TAU * i / 6.0) * r)
			draw_polyline(pts, Color(color, 0.12 - 0.05 * k), 2.0, true)
