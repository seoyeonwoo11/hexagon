extends SceneTree
## 실행: godot --headless --fixed-fps 60 --path . -s res://tests/test_boomerang.gd
## BOOMERANG 타일: 던지기, 가는 길·오는 길 두 번 때림 (오는 길이 더 셈), 꿰뚫기, 사거리, 돌아오면 사라짐,
## 공격 속도, 강화, 장비(SPLITTER 날 +1), 날 수 상한, 카드.

var _failures := 0
var _frame := 0
var _game: Game

const DT := 1.0 / 60.0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		printerr("FAIL: ", msg)


func _initialize() -> void:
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
	_check(TileDefs.PLACEABLE.has("boomerang"), "boomerang is a card tile")
	_check(Meta.TILE_PRICES.has("boomerang") and not Meta.is_tile_unlocked("boomerang"),
			"boomerang is bought with shards")

	var tile := HexTile.new()
	tile.setup("boomerang")
	tile.board = board
	tile.position = Vector2(0, -700)
	board.add_child(tile)
	_check(tile.attack == "boomerang" and tile._boomerang != null, "boomerang tile has a thrower")
	var thrower := tile._boomerang

	# 적이 없으면 안 던진다
	_check(not thrower.fire(), "no throw without enemies")

	# 한 줄에 선 적 둘: 둘 다 가는 길에 한 번, 오는 길에 한 번 (꿰뚫기). 오는 길이 더 셈.
	var near := _spawn_at(tile.position + Vector2(60, 0))
	var mid := _spawn_at(tile.position + Vector2(180, 0))
	var side := _spawn_at(tile.position + Vector2(0, 200))
	var far := _spawn_at(tile.position + Vector2(tile.effective_range() + 80.0, 0))
	var dmg := tile.damage()
	_check(thrower.fire() and thrower.active_count() == 1, "throws one blade at the nearest enemy")
	var steps := 0
	while thrower.active_count() > 0 and steps < 600:
		thrower.tick(DT)
		steps += 1
	var flight := thrower.flight_time()
	_check(absf(steps * DT - flight) < 0.05, "blade comes back after the flight time (%.2f vs %.2f)" % [steps * DT, flight])
	var expect := dmg * (1.0 + tile.return_mult)
	_check(absf((near.max_hp - near.hp) - expect) < 0.01,
			"near enemy hit going and coming back (%.1f, want %.1f)" % [near.max_hp - near.hp, expect])
	_check(absf((mid.max_hp - mid.hp) - expect) < 0.01, "blade pierces to the farther enemy")
	_check(thrower.out_hits == 2 and thrower.return_hits == 2, "two out hits, two return hits")
	_check(side.hp == side.max_hp, "enemy off the line untouched")
	_check(far.hp == far.max_hp, "enemy past the range untouched")

	# 공격 속도는 던지는 간격과 날아가는 시간 둘 다 줄인다
	var iv := tile.interval()
	board.rate_mult = 2.0
	_check(absf(tile.interval() - iv * 0.5) < 0.001, "attack speed shortens the throw interval")
	_check(absf(thrower.flight_time() - flight * 0.5) < 0.001, "attack speed makes the blade faster")
	board.rate_mult = 1.0

	# 강화: 돌아오는 길 배율 +
	var r0 := tile.return_mult
	_check(tile.upgrade_preview().has(Loc.t("RETURN HIT x%.2f > x%.2f") % [r0, r0 + BoomerangThrow.UPG_RETURN]),
			"preview shows return multiplier")
	tile.upgrade()
	_check(absf(tile.return_mult - (r0 + BoomerangThrow.UPG_RETURN)) < 0.001, "upgrade raises return multiplier")

	# 장비: 다섯 가지 모두, SPLITTER면 날 +1
	for id in ["scope", "splitter", "igniter", "crit", "detonator"]:
		_check(GearDefs.can_equip(id, tile), "boomerang takes %s" % id)
	tile.equip("splitter")
	_check(thrower.fire() and thrower.active_count() == 2, "splitter throws two blades")
	# 두 날은 서로 다른 적을 노린다: near/mid는 같은 방향(오른쪽)이라 둘째 날은 아래쪽 side로
	var dirs: Array[float] = []
	for b in thrower._blades:
		if b["live"]:
			dirs.append((b["dir"] as Vector2).angle())
	dirs.sort()
	_check(dirs.size() == 2 and absf(dirs[0]) < 0.05 and absf(dirs[1] - PI / 2.0) < 0.05,
			"splitter blades aim at different enemies (%s)" % [dirs])
	for i in 600:
		thrower.tick(DT)
	# 노릴 다른 적이 없으면 날 하나만 (같은 적에게 두 날을 보내지 않음)
	for e in [mid, side]:
		e.queue_free()
	await_free()
	_check(thrower.fire() and thrower.active_count() == 1, "splitter with one enemy throws one blade")
	for i in 600:
		thrower.tick(DT)
	# 같은 방향에 몰린 적 둘: 두 날이 겹쳐 날아가지 않게 하나만
	var behind := _spawn_at(tile.position + Vector2(150, 10))
	_check(thrower.fire() and thrower.active_count() == 1, "enemies in the same direction get one blade")
	behind.queue_free()
	await_free()
	for i in 600:
		thrower.tick(DT)

	# 날 수 상한: 아무리 많이 던져도 MAX_BLADES개까지
	for i in 20:
		thrower.fire()
	_check(thrower.active_count() <= BoomerangThrow.MAX_BLADES, "blade count is capped")
	for i in 600:
		thrower.tick(DT)
	_check(thrower.active_count() == 0, "all blades come back")

	# 실제 판에서 _process로 던진다
	var before := thrower.thrown
	for e in [near, far]:
		e.hp = e.max_hp
	for i in 90:
		tile._process(DT)
	_check(thrower.thrown > before, "tile throws on its own")

	# 출정 타일에 넣으면 카드로 나온다
	Meta.unlocked.append("boomerang")
	Meta.loadout = ["boomerang"]
	var seen := false
	for i in 40:
		for o in _game.make_options():
			if o["type"] == "tile" and o["kind"] == "boomerang":
				seen = true
	_check(seen, "boomerang card shows up when in loadout")
	tile.queue_free()


## queue_free한 적을 바로 그룹에서 뺀다 (이 테스트는 한 프레임 안에서 돈다)
func await_free() -> void:
	for n in get_nodes_in_group(Enemy.GROUP):
		if n.is_queued_for_deletion():
			n.remove_from_group(Enemy.GROUP)


func _spawn_at(pos: Vector2) -> Enemy:
	var en := Enemy.new()
	en.max_hp = 1000.0
	en.hp = 1000.0
	en.speed = 0.0
	_game.board.enemy_layer.add_child(en)
	en.global_position = _game.board.to_global(pos)
	return en
