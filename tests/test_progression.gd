extends SceneTree
## 실행: godot --headless --fixed-fps 60 --path . -s res://tests/test_progression.gd
## 성장 시스템: 타일 종류, 강화, 웨이브 클리어 카드, 배치 모드.

var _failures := 0
var _frame := 0
var _game: Game


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		printerr("FAIL: ", msg)


func _initialize() -> void:
	# 시작 화면 없이 바로 시작, 실제 저장 파일 대신 테스트용 빈 진행 상태
	Game.hub_enabled = false
	Meta.save_path = "user://test_meta.cfg"
	Meta.reset()
	Meta.loaded = true
	change_scene_to_file("res://scenes/main.tscn")


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 2:
		_game = current_scene as Game
		_run()
		if _failures == 0:
			print("ALL TESTS PASSED")
		quit(1 if _failures > 0 else 0)
	return false


func _run() -> void:
	var board := _game.board
	var core := board.core_tile()
	_check(core.kind == "core" and core.max_hp == 100.0, "core tile setup")

	# 모든 타일 종류가 만들어지는지
	for kind in TileDefs.PLACEABLE:
		var t := HexTile.new()
		t.setup(kind)
		_check(t.display_name == TileDefs.get_def(kind)["name"], "setup %s" % kind)
		t.free()

	# 강화: 돈이 모자라면 실패, 충분하면 레벨업 + 돈 차감
	var cost := core.upgrade_cost()
	_check(not _game.try_upgrade(core), "upgrade fails without money")
	_game.add_money(cost + 5)
	var dmg_before := core.damage()
	_check(_game.try_upgrade(core), "upgrade succeeds")
	_check(core.level == 2, "level 2")
	_check(_game.money == 5, "money deducted")
	_check(core.damage() > dmg_before, "damage increased")
	_check(core.upgrade_cost() > cost, "next upgrade costs more")
	_check(absf(core.damage() / dmg_before - HexTile.UPG_DAMAGE) < 0.01, "upgrade damage x UPG_DAMAGE")
	_check(core.upgrade_preview().has(Loc.t("+1 BEAM")), "preview shows beam at next level")
	core.upgrade()
	_check(core.target_count() == 2, "laser/core gets extra beam at lv 3")
	var frost := HexTile.new()
	frost.setup("frost")
	var slow_before := frost.frost_slow
	frost.upgrade()
	_check(frost.frost_slow < slow_before, "frost upgrade slows more")
	frost.free()
	_game.add_money(-_game.money)

	# 타일 선택
	board.select_tile(core)
	_check(board.selected_tile == core and core.selected, "select tile")
	board.select_tile(null)
	_check(board.selected_tile == null and not core.selected, "deselect tile")

	# 웨이브 클리어 카드: 무작위 구성 (서로 다른 3장, 타일 카드 수가 매번 달라질 수 있음)
	var tile_counts := {}
	for i in 300:
		var opts := _game.make_options()
		_check(opts.size() == 3, "3 options")
		var titles := {}
		var n_tiles := 0
		for o in opts:
			titles[o["title"]] = true
			if o["type"] == "tile":
				n_tiles += 1
		_check(titles.size() == 3, "options are distinct")
		tile_counts[n_tiles] = true
	_check(tile_counts.size() >= 3, "card mix varies (tile counts seen: %s)" % [tile_counts.keys()])

	# 다시 뽑기(리롤): 돈이 들고, 카드가 뜰 때마다 1번, 값은 판 전체에서 쌓여 오른다
	_game.add_money(-_game.money)
	_game._on_wave_cleared()
	_check(_game.state == Game.State.CHOOSING and _game.current_options.size() == 3, "cards offered")
	var first_cost := _game.reroll_cost()
	_check(first_cost == Game.REROLL_BASE, "first reroll costs base")
	_check(not _game.reroll(), "reroll fails without money")
	_check(_game.hud.reroll_cost_text() == "%d" % first_cost, "reroll button shows cost")
	_game.add_money(first_cost * 3 + 7)
	_check(_game.reroll(), "reroll succeeds")
	_check(_game.money == first_cost * 2 + 7, "reroll cost deducted")
	_check(_game.current_options.size() == 3 and _game.state == Game.State.CHOOSING, "new cards after reroll")
	_check(not _game.reroll(), "only one reroll per wave")
	_check(_game.money == first_cost * 2 + 7, "failed reroll costs nothing")
	_check(_game.hud.reroll_cost_text() == "", "reroll button hides cost once used")
	_check(_game.reroll_cost() == first_cost * 2, "next reroll costs double")
	# 다음 카드: 다시 1번, 값은 그대로 오른 채
	_game._on_wave_cleared()
	_check(_game.reroll_cost() == first_cost * 2, "reroll cost carries over waves")
	_check(_game.reroll(), "reroll again next wave")
	_check(_game.reroll_cost() == first_cost * 4, "cost keeps growing")
	_game.add_money(-_game.money)
	# 타일 카드와 강화 카드가 모두 있는 구성을 골라 아래 흐름을 확인
	_game.state = Game.State.CHOOSING
	var tile_idx := -1
	var boost_idx := -1
	while tile_idx < 0 or boost_idx < 0:
		_game.current_options = _game.make_options()
		tile_idx = -1
		boost_idx = -1
		for i in _game.current_options.size():
			if _game.current_options[i]["type"] == "tile":
				tile_idx = i
			elif _game.current_options[i]["type"] == "boost":
				boost_idx = i

	# 강화 카드: 바로 다음 웨이브 대기로
	var opts_copy := _game.current_options.duplicate()
	_game.choose_option(boost_idx)
	_check(_game.state == Game.State.INTERMISSION, "boost -> intermission")

	# 타일 카드: 배치 모드 -> 맞닿지 않은 칸은 실패 -> 맞닿은 칸에 배치
	_game.state = Game.State.CHOOSING
	_game.current_options = opts_copy
	var kind: String = opts_copy[tile_idx]["kind"]
	_game.choose_option(tile_idx)
	_check(_game.state == Game.State.PLACING and board.is_placing(), "tile -> placing")
	_check(board.try_place(Vector2i(3, 0)) == null, "cannot place far away")
	_check(board.is_placing(), "still placing after invalid click")
	var placed := board.try_place(Vector2i(0, 1))
	_check(placed != null and placed.kind == kind, "placed chosen kind")
	_check(not board.is_placing(), "placement ends")
	_check(_game.state == Game.State.INTERMISSION, "placement -> intermission")

	# 전체 강화 배율이 타일에 반영되는지
	var before := placed.damage()
	_game._apply_boost("damage")
	if placed.attack != "none":
		_check(placed.damage() > before, "damage boost applies")

	# SPARK: 번개가 가까운 적들 사이를 튕긴다
	var e1 := _spawn_enemy_at(Vector2(150, 0))
	var e2 := _spawn_enemy_at(Vector2(250, 0))
	var e3 := _spawn_enemy_at(Vector2(350, 0))
	var far := _spawn_enemy_at(Vector2(-900, 0))
	var bolt := ChainBolt.new()
	bolt.damage = 1.0
	bolt.bounces = 3
	board.enemy_layer.add_child(bolt)
	bolt.launch(Vector2.ZERO, e1)
	for i in 60:
		if bolt.is_queued_for_deletion() or bolt._done:
			break
		bolt._process(1.0 / 60.0)
	_check(bolt.hit_count() == 3, "bolt hit 3 nearby enemies (hit %d)" % bolt.hit_count())
	_check(e1.hp < e1.max_hp and e2.hp < e2.max_hp and e3.hp < e3.max_hp, "chain damaged all")
	_check(far.hp == far.max_hp, "far enemy untouched")
	for e in [e1, e2, e3, far]:
		e.queue_free()

	# ORBIT: 도는 구체가 궤도 위의 적을 때리고, 궤도 밖의 적은 건드리지 않는다
	# 다른 타일 사거리 밖에 보드 규칙 없이 직접 놓는다
	var orbit := HexTile.new()
	orbit.setup("orbit")
	orbit.board = board
	orbit.position = Vector2(0, -600)
	board.add_child(orbit)
	_check(orbit.orb_count() == 3, "orbit starts with 3 orbs")
	var on_path := _spawn_enemy_at(orbit.position + Vector2(orbit.effective_range(), 0))
	var off_path := _spawn_enemy_at(orbit.position + Vector2(orbit.effective_range() + 90.0, 0))
	var inside := _spawn_enemy_at(orbit.position + Vector2(30, 0))
	for i in 240:
		orbit._process_orbit(1.0 / 60.0)
	var hits := roundi((on_path.max_hp - on_path.hp) / orbit.damage())
	_check(hits >= 2 and hits <= 5, "orbs hit enemy on orbit path (hits %d)" % hits)
	_check(off_path.hp == off_path.max_hp, "enemy outside orbit untouched")
	_check(inside.hp == inside.max_hp, "enemy inside orbit untouched")
	orbit.equip("splitter")
	_check(orbit.orb_count() == 4, "splitter adds an orb")
	orbit.upgrade()
	_check(orbit.orb_count() == 5, "upgrade adds an orb")
	_check(GearDefs.can_equip("detonator", orbit), "orbit takes attack gear")
	for e in [on_path, off_path, inside]:
		e.queue_free()
	orbit.queue_free()

	# 장비: 카드 -> 장착 모드 -> 맞지 않는 타일은 실패 -> 맞는 타일에 장착
	var bank_tile := board.place_tile(Vector2i(-1, 0), "bank")
	_game.state = Game.State.CHOOSING
	_game.current_options = [{"type": "gear", "gear": "scope", "title": "SCOPE",
			"color": Color.WHITE}]
	_game.choose_option(0)
	_check(_game.state == Game.State.EQUIPPING and board.is_equipping(), "gear -> equipping")
	_check(not board.equippable_tiles().has(bank_tile), "scope not equippable on bank")
	_check(board.try_equip(bank_tile.coord) == null, "cannot equip scope on bank")
	var range_before := core.effective_range()
	_check(board.try_equip(core.coord) == core, "equip scope on core")
	_check(core.gears == ["scope"] and core.effective_range() > range_before, "scope adds range")
	_check(_game.state == Game.State.INTERMISSION, "equip -> intermission")

	# 장비 교체
	core.equip("splitter")
	_check(core.gears == ["splitter"] and core.target_count() == 2 + core.extra_beams, "splitter replaces scope")
	_check(core.effective_range() == core.attack_range, "scope bonus gone after replace")
	_check(not board.tiles.values().any(func(t: HexTile) -> bool:
			return t.kind == "bank" and GearDefs.ids().any(func(id: String) -> bool:
				return GearDefs.can_equip(id, t))), "bank takes no gear")

	# 장비 칸: 레벨 SECOND_SLOT_LEVEL부터 2칸. 꽉 차면 가장 먼저 단 장비가 빠진다. 같은 장비는 1개만.
	var slot_tile := board.place_tile(Vector2i(0, -1), "laser")
	_check(slot_tile.gear_slots() == 1, "one gear slot at level 1")
	slot_tile.equip("scope")
	_check(not GearDefs.can_equip("scope", slot_tile), "same gear cannot be equipped twice")
	slot_tile.equip("igniter")
	_check(slot_tile.gears == ["igniter"], "full single slot replaces gear")
	while slot_tile.level < GearDefs.SECOND_SLOT_LEVEL - 1:
		slot_tile.upgrade()
	_check(slot_tile.gear_slots() == 1, "still one slot below unlock level")
	_check(slot_tile.upgrade_preview().has(Loc.t("+1 GEAR SLOT")), "preview shows gear slot unlock")
	slot_tile.upgrade()
	_check(slot_tile.gear_slots() == 2 and slot_tile.gears == ["igniter"], "second slot unlocks, gear kept")
	_check(not slot_tile.upgrade_preview().has(Loc.t("+1 GEAR SLOT")), "preview mentions slot only once")
	slot_tile.equip("scope")
	_check(slot_tile.gears == ["igniter", "scope"], "second gear fills empty slot")
	_check(slot_tile.has_gear("igniter") and slot_tile.effective_range() > slot_tile.attack_range,
			"both gears active")
	slot_tile.equip("splitter")
	_check(slot_tile.gears == ["scope", "splitter"], "full slots drop the oldest gear")
	_check(slot_tile.target_count() == 2 + slot_tile.extra_beams, "splitter works in second slot")
	slot_tile.equip("crit", 1)
	_check(slot_tile.gears == ["scope", "crit"], "equip with index replaces that slot")

	# 장비 교체 창: 칸이 꽉 찬 타일을 고르면 바로 달지 않고 뺄 장비를 고른다
	_game.state = Game.State.CHOOSING
	_game.current_options = [{"type": "gear", "gear": "igniter", "title": "IGNITER",
			"color": Color.WHITE}]
	_game.choose_option(0)
	_check(board.try_equip(slot_tile.coord) == null, "full tile does not equip right away")
	_check(board.is_swapping() and _game.hud.is_gear_swap_open(), "full tile opens swap window")
	_check(slot_tile.gears == ["scope", "crit"], "gear unchanged while choosing")
	_check(_game.state == Game.State.EQUIPPING, "still equipping while swap window open")
	_game.cancel_gear_swap()
	_check(not board.is_swapping() and not _game.hud.is_gear_swap_open() and board.is_equipping(),
			"cancel swap -> back to picking a tile")
	_check(slot_tile.gears == ["scope", "crit"], "cancel keeps gear")
	board.try_equip(slot_tile.coord)
	_game.choose_gear_swap(0)
	_check(slot_tile.gears == ["igniter", "crit"], "chosen slot (first) is replaced")
	_check(not board.is_swapping() and not board.is_equipping() and not _game.hud.is_gear_swap_open(),
			"swap done -> equip finished")
	_check(_game.state == Game.State.INTERMISSION, "swap -> intermission")
	_game.state = Game.State.CHOOSING
	_game.current_options = [{"type": "gear", "gear": "scope", "title": "SCOPE",
			"color": Color.WHITE}]
	_game.choose_option(0)
	board.try_equip(slot_tile.coord)
	_game.choose_gear_swap(1)
	_check(slot_tile.gears == ["igniter", "scope"], "chosen slot (second) is replaced")
	var bank_preview := bank_tile
	while bank_preview.level < GearDefs.SECOND_SLOT_LEVEL - 1:
		bank_preview.upgrade()
	_check(not bank_preview.upgrade_preview().has(Loc.t("+1 GEAR SLOT")), "no slot preview on gearless tile")
	slot_tile.take_damage(1e9)

	# CRIT LENS: 평균 피해가 늘어난다 (25% 확률로 3.5배 → 기대값 1.625배)
	core.equip("crit")
	var tank := _spawn_enemy_at(Vector2(-700, 400))
	tank.max_hp = 100000.0
	tank.hp = tank.max_hp
	for i in 1000:
		core.apply_hit(tank, 1.0)
	var dealt := tank.max_hp - tank.hp
	var crit_avg := 1000.0 * (1.0 - GearDefs.CRIT_CHANCE + GearDefs.CRIT_CHANCE * GearDefs.CRIT_MULT)
	_check(absf(dealt - crit_avg) < crit_avg * 0.12, "crit average damage (dealt %.0f, expected %.0f)" % [dealt, crit_avg])
	# 치명타 표시: 같은 적에게 몰아친 치명타는 "CRITICAL" 글자 하나로 합쳐진다
	var fx := board.crit_fx
	_check(fx.shown_count() == 1, "crits on one enemy merge into one mark (%d)" % fx.shown_count())
	tank.queue_free()
	# 서로 다른 적이 아주 많아도 표시는 MAX_SHOWN개까지만 (가장 오래된 것을 덮어씀)
	for i in 60:
		fx.spawn(Vector2(i * 10.0, 0.0), 1000 + i)
	_check(fx.shown_count() == CritFx.MAX_SHOWN, "crit marks capped (%d)" % fx.shown_count())
	var shown := fx.shown_positions()
	_check(shown.has(fx.to_local(Vector2(590.0, 0.0))) and not shown.has(fx.to_local(Vector2.ZERO)),
			"newest marks kept")
	fx._process(CritFx.DURATION + 0.01)
	_check(fx.shown_count() == 0 and not fx.is_processing(), "crit marks fade out and fx sleeps")
	# 돈 표시: 가까운 자리에 연달아 들어온 돈은 숫자 하나로 합치고, 많아도 MAX_SHOWN개까지만
	var mfx := board.money_fx
	mfx._process(MoneyFx.DURATION + 0.01)
	mfx.spawn(Vector2(300.0, 300.0), 3)
	mfx.spawn(Vector2(310.0, 300.0), 4, true)
	_check(mfx.shown_count() == 1 and mfx.shown_amounts()[0] == 7, "nearby money merges (%s)" % str(mfx.shown_amounts()))
	for i in 60:
		mfx.spawn(Vector2(i * 100.0, -2000.0), 1)
	_check(mfx.shown_count() == MoneyFx.MAX_SHOWN, "money marks capped (%d)" % mfx.shown_count())
	mfx._process(MoneyFx.DURATION + 0.01)
	_check(mfx.shown_count() == 0 and not mfx.is_processing(), "money marks fade out and fx sleeps")

	# DETONATOR: 맞힐 때마다 폭발해 근처 다른 적에게 맞힌 피해의 45%, 멀리 있는 적은 무사
	core.equip("detonator")
	var target := _spawn_enemy_at(Vector2(600, 400))
	var near := _spawn_enemy_at(Vector2(660, 400))
	var away := _spawn_enemy_at(Vector2(900, 400))
	core.apply_hit(target, 2.0)
	_check(target.is_alive(), "detonator works without a kill")
	_check(is_equal_approx(target.max_hp - target.hp, 2.0), "hit enemy takes no extra blast")
	_check(is_equal_approx(near.max_hp - near.hp, 2.0 * GearDefs.DETONATE_RATIO),
			"explosion hurts nearby enemy (%.2f)" % (near.max_hp - near.hp))
	_check(away.hp == away.max_hp, "explosion misses far enemy")
	target.queue_free()
	near.queue_free()
	away.queue_free()

	# 장비 효과: IGNITER 화상
	var victim := _spawn_enemy_at(Vector2(-700, -400))
	core.equip("igniter")
	core.apply_hit(victim, 1.0)
	_check(victim.is_burning(), "igniter burns")
	victim.queue_free()
	_check(not GearDefs.DEFS.has("cryo") and not GearDefs.DEFS.has("collector"),
			"removed gear stays removed")

	# 카드 풀에 장비 카드가 등장
	var saw_gear := false
	for i in 100:
		for o in _game.make_options():
			if o["type"] == "gear":
				saw_gear = true
	_check(saw_gear, "gear cards appear in draws")

	# BANK: 시간 수입과 처치 보너스
	var bank := HexTile.new()
	bank.setup("bank")
	_check(bank.income > 0 and bank.kill_bonus > 0.0, "bank has income and kill bonus")
	bank.free()

	# 후반 성장: 강화 카드는 웨이브가 높을수록 세다
	var saved_wave := _game.wave
	_game.wave = 1
	var early_v := _game.boost_value("damage")
	_game.wave = 21
	_check(_game.boost_value("damage") > early_v * 1.4, "late boost cards are stronger")
	_game.wave = saved_wave
	# OVERCHARGE / OVERCLOCK는 더하기로 쌓인다 (두 번 고르면 같은 양씩 늘어남)
	var dm0 := board.damage_mult
	var dv := _game.boost_value("damage") / 100.0
	_game._apply_boost("damage")
	_game._apply_boost("damage")
	_check(absf(board.damage_mult - dm0 - dv * 2.0) < 0.001, "overcharge stacks additively")
	board.damage_mult = dm0
	var rm0 := board.rate_mult
	_game._apply_boost("rate")
	_check(absf(board.rate_mult - rm0 - _game.boost_value("rate") / 100.0) < 0.001,
			"overclock stacks additively")
	board.rate_mult = rm0
	# REINFORCE: 코어 최대 체력 +v, 다른 타일 최대 체력 +15%, 모두 완전 수리
	var some: HexTile = null
	for t in board.tiles.values():
		if t != board.core_tile():
			some = t
	_check(some != null, "a non-core tile exists for the reinforce test")
	if some != null:
		var hp0 := some.max_hp
		some.hp = 1.0
		var core_t := board.core_tile()
		var core_max := core_t.max_hp
		core_t.hp = 1.0
		_game._apply_boost("repair")
		_check(is_equal_approx(some.max_hp, hp0 * (1.0 + Game.REINFORCE_TILE_HP))
				and is_equal_approx(some.hp, some.max_hp), "reinforce boosts and repairs tiles")
		_check(is_equal_approx(core_t.max_hp, core_max + _game.boost_value("repair"))
				and is_equal_approx(core_t.hp, core_t.max_hp), "reinforce boosts and repairs core")
	# RESONANCE: 이후 웨이브를 넘길 때마다 공격력이 더해진다
	_game.resonance = 0.0
	_game._apply_boost("resonance")
	var res_v := _game.resonance
	var mult_before := board.damage_mult
	_game.state = Game.State.WAVE
	_game._on_wave_cleared()
	_check(absf(board.damage_mult - mult_before - res_v) < 0.001 and res_v > 0.0, "resonance grows damage per wave")
	_game.hud.hide_choices()
	_game.state = Game.State.INTERMISSION
	_game.resonance = 0.0
	# 왼쪽 위 강화 합계: 고른 강화 카드의 전체 스탯이 누적으로 보인다 (안 고른 줄은 숨김)
	for k in _game.boost_totals:
		_game.boost_totals[k] = 0.0
	_game.hud.set_boosts(_game.stat_totals())
	_check(_game.hud.boost_texts().is_empty() and not _game.hud._boost_grid.visible,
			"no boost rows before any boost card")
	var bdm := board.damage_mult
	var brm := board.rate_mult
	var bv := _game.boost_value("damage")
	_game._apply_boost("damage")
	_game._apply_boost("damage")
	var texts := _game.hud.boost_texts()
	_check(texts.keys() == ["damage"] and texts["damage"] == "+%d%%" % roundi(bv * 2.0),
			"boost panel sums damage cards: %s" % texts)
	_game._apply_boost("rate")
	_game._apply_boost("repair")
	_game._apply_boost("repair")
	texts = _game.hud.boost_texts()
	_check(texts.get("rate", "") == "+%d%%" % roundi(_game.boost_value("rate")), "boost panel shows rate")
	_check(texts.get("core_hp", "") == "+%d" % roundi(_game.boost_value("repair") * 2.0),
			"boost panel shows core hp")
	_check(texts.get("tile_hp", "") == "+32%", "boost panel compounds tile hp (1.15^2): %s" % texts)
	_game._apply_boost("resonance")
	var total_before: float = _game.boost_totals["damage"]
	_game.state = Game.State.WAVE
	_game._on_wave_cleared()
	_game.hud.hide_choices()
	_game.state = Game.State.INTERMISSION
	_check(absf(_game.boost_totals["damage"] - total_before - _game.resonance * 100.0) < 0.001,
			"resonance growth counts toward the damage total")
	_check(_game.hud.boost_texts().has("resonance"), "boost panel shows resonance per wave")
	# 상점 영구 강화도 같은 줄에 더해진다 (처치 보상, 스킬 쿨다운은 상점 전용 줄)
	var saved_levels := Meta.levels.duplicate()
	Meta.levels = {"damage": 2, "tile_hp": 1, "bounty": 1, "tuning": 3}
	var st := _game.stat_totals()
	_check(absf(st["damage"] - 16.0 - _game.boost_totals["damage"]) < 0.001, "stat totals add shop damage")
	_check(absf(st["tile_hp"] - (1.1 * 1.15 * 1.15 - 1.0) * 100.0) < 0.001, "stat totals multiply shop tile hp")
	_game.hud.set_boosts(st)
	texts = _game.hud.boost_texts()
	_check(texts.get("bounty", "") == "+8%" and texts.get("cooldown", "") == "-21%",
			"stat panel shows shop-only bounty and cooldown: %s" % texts)
	Meta.levels = saved_levels
	board.damage_mult = bdm
	board.rate_mult = brm
	_game.resonance = 0.0
	# BANK: 웨이브 클리어 때는 돈을 주지 않고 (이자 없음), 처치 보상 +20%와 웨이브 중 시간 수입
	_game.add_money(-_game.money)
	var bank_cell := Vector2i(99, 99)
	for c in board.tiles.keys():
		for n in HexGrid.neighbors(c):
			if bank_cell == Vector2i(99, 99) and board.is_inside(n) and not board.tiles.has(n):
				bank_cell = n
	# 앞에서 무작위 카드로 놓인 BANK는 치운다
	for t in board.tiles.values().duplicate():
		if t.kind == "bank":
			board._on_tile_destroyed(t)
	var others_bonus := _game.bank_kill_bonus()
	_check(is_zero_approx(others_bonus), "no banks, no kill bonus")
	var bank_t := board.place_tile(bank_cell, "bank")
	_game.state = Game.State.WAVE
	_game._on_wave_cleared()
	_game.hud.hide_choices()
	_check(_game.money == 0, "bank pays nothing on wave clear (got %d)" % _game.money)
	_game.state = Game.State.INTERMISSION
	_game._bank_carry = 0.0
	var paid := 0
	for i in 10:
		paid += _game._bank_bonus(10)
	_check(paid == roundi(100.0 * _game.bank_kill_bonus()), "bank kill bonus paid (got %d)" % paid)
	if is_zero_approx(others_bonus):
		var one: float = TileDefs.DEFS["bank"]["kill_bonus"]
		_check(is_equal_approx(_game.bank_kill_bonus(), one), "one bank: kills +%d%%" % roundi(one * 100.0))
		# 두 번째 BANK는 절반만 더해진다
		var bank2: HexTile = null
		for n in HexGrid.neighbors(bank_cell):
			if bank2 == null and board.is_inside(n) and not board.tiles.has(n):
				bank2 = board.place_tile(n, "bank")
		_check(is_equal_approx(_game.bank_kill_bonus(), one * (1.0 + Game.BANK_EXTRA_RATIO)), "second bank adds half (%.2f)" % _game.bank_kill_bonus())
		board._on_tile_destroyed(bank2)
	# 1원짜리 처치를 보너스가 1이 될 만큼 하면 1을 준다 (소수점은 모아서 줌)
	if is_zero_approx(others_bonus):
		_game._bank_carry = 0.0
		var small := 0
		for i in ceili(1.0 / _game.bank_kill_bonus()):
			small += _game._bank_bonus(1)
		_check(small == 1, "small bonuses carry over (got %d)" % small)
	var money0 := _game.money
	_game._bank_timer = 0.0
	_game._tick_banks(Game.BANK_TICK - 0.01)
	_check(_game.money == money0, "no bank income before tick")
	_game._tick_banks(0.02)
	var tick_paid := _game.money - money0
	_check(tick_paid >= bank_t.income, "bank income every %.0f s (got %d)" % [Game.BANK_TICK, tick_paid])
	_check(board.money_fx.shown_count() >= 1, "bank income pops a +$ mark")
	var bonus_lv1 := bank_t.kill_bonus
	var income_lv1 := bank_t.income
	bank_t.upgrade()
	_check(is_equal_approx(bank_t.kill_bonus, bonus_lv1 + HexTile.UPG_KILL_BONUS)
			and bank_t.income == income_lv1 + HexTile.UPG_INCOME, "bank upgrade raises bonus and income")
	board._on_tile_destroyed(bank_t)
	_game.add_money(-_game.money)

	# BOOSTER: 맞닿은 타일만 공격 속도 +25%, 강화하면 +30%, 여러 개면 가장 센 것 + 나머지 절반
	var free_cells: Array[Vector2i] = []
	for n in HexGrid.neighbors(core.coord):
		if not board.tiles.has(n):
			free_cells.append(n)
	# 앞에서 무작위 카드로 BOOSTER가 이미 놓였을 수 있으므로 기존 보너스를 기준으로 비교
	var bonus0 := core.haste_bonus()
	var base_interval := core.interval() * (1.0 + bonus0)
	var far_tile: HexTile = null
	for t in board.tiles.values():
		if HexGrid.distance(t.coord, core.coord) >= 2 and t.attack != "none":
			far_tile = t
	var far_before := far_tile.interval() if far_tile != null else 0.0
	var booster := board.place_tile(free_cells[0], "booster")
	_check(booster != null and booster.attack == "none", "booster placed")
	# 앞에서 놓인 BOOSTER가 있으면 겹치기 규칙(가장 센 것 + 나머지 절반)으로 더해진다
	var before_hastes: Array[float] = []
	for n in HexGrid.neighbors(core.coord):
		var nt: HexTile = board.tiles.get(n)
		if nt != null and nt != booster and nt.haste > 0.0:
			before_hastes.append(nt.haste)
	var with_new: Array[float] = before_hastes.duplicate()
	with_new.append(0.25)
	_check(absf(base_interval / core.interval() - (1.0 + HexTile.stack_haste(with_new))) < 0.001,
			"adjacent tile 25% faster")
	if far_tile != null and HexGrid.distance(far_tile.coord, booster.coord) > 1:
		_check(far_tile.interval() == far_before, "non-adjacent tile unaffected")
	_check(booster.boosted_neighbors().has(core), "booster lists core as boosted")
	booster.upgrade()
	var others: Array[float] = []
	for n in HexGrid.neighbors(core.coord):
		var nt: HexTile = board.tiles.get(n)
		if nt != null and nt != booster and nt.haste > 0.0:
			others.append(nt.haste)
	var with_up: Array[float] = others.duplicate()
	with_up.append(0.30)
	_check(absf(core.haste_bonus() - HexTile.stack_haste(with_up)) < 0.001, "upgraded booster +30%")
	var booster2 := board.place_tile(free_cells[1], "booster")
	with_up.append(0.25)
	_check(absf(core.haste_bonus() - HexTile.stack_haste(with_up)) < 0.001, "two boosters stack")
	_check(absf(base_interval / core.interval() - (1.0 + core.haste_bonus())) < 0.001, "interval uses haste")
	_check(is_equal_approx(HexTile.stack_haste([0.25, 0.30] as Array[float]), 0.30 + 0.125),
			"strongest booster full, the rest half")
	_check(is_equal_approx(HexTile.stack_haste([] as Array[float]), 0.0), "no booster no bonus")
	_check(not GearDefs.ids().any(func(id: String) -> bool: return GearDefs.can_equip(id, booster2)),
			"booster takes no gear")

	# 그리드가 꽉 차면 타일 카드 없음
	for cell in HexGrid.cells_in_radius(Vector2i.ZERO, board.grid_radius):
		if not board.tiles.has(cell):
			board.tiles[cell] = core  # 자리만 채움
	var full_opts := _game.make_options()
	_check(full_opts.all(func(o: Dictionary) -> bool: return o["type"] != "tile"),
			"no tile cards when board is full")


func _spawn_enemy_at(pos: Vector2) -> Enemy:
	var e := Enemy.new()
	e.max_hp = 100.0
	e.speed = 0.0
	_game.board.enemy_layer.add_child(e)
	e.global_position = _game.board.to_global(pos)
	return e
