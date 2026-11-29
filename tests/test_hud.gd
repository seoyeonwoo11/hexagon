extends SceneTree
## 실행: godot --headless --fixed-fps 60 --path . -s res://tests/test_hud.gd
## 판 화면 HUD: 코어 체력 육각형, 웨이브 진행 줄, 보스 막대 위치, 타일 정보 창, 카드 높이, 단축키 안내.

var _failures := 0
var _frame := 0
var _game: Game


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		printerr("FAIL: ", msg)


func _initialize() -> void:
	Game.hub_enabled = false
	Meta.save_path = "user://test_meta.cfg"
	Meta.reset()
	Meta.loaded = true
	Loc.lang = "ko"
	change_scene_to_file("res://scenes/main.tscn")


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 2:
		_game = current_scene as Game
		_run()
	if _frame == 4:
		_after_layout()
		if _failures == 0:
			print("ALL TESTS PASSED")
		quit(1 if _failures > 0 else 0)
	return false


func _run() -> void:
	var hud := _game.hud
	# 코어 체력
	hud.set_core(30, 120)
	_check(is_equal_approx(hud._core_gauge.ratio(), 0.25), "core gauge ratio")
	hud.set_core(-5, 120)
	_check(hud._core_gauge.ratio() == 0.0, "core gauge never goes below zero")
	# 웨이브 진행 줄: 무한 모드에서는 숨김
	hud.set_wave(12)
	_check(hud._wave_track.wave == 12 and hud._wave_track.visible, "wave track follows the wave")
	hud.set_wave(31, true)
	_check(not hud._wave_track.visible, "wave track hidden in endless")
	hud.set_wave(12)
	# 보스 막대
	hud.show_boss_bar("MONOLITH", Color.RED)
	hud.set_boss_hp(50, 100, true)
	# 타일 정보 창: 숫자만 밝게
	var tile := _game.board.place_tile(Vector2i(1, 0), "laser")
	_game.board.select_tile(tile)
	hud.show_tile_panel(tile, 999)
	_check(hud._tile_title.text == tile.display_name and hud._tile_level.text == "LV 1", "tile header")
	_check(hud._tile_stats.text.contains("[color=#ffffff]"), "tile numbers are highlighted")
	_check(not hud._upgrade_button.disabled, "upgrade enabled with money")
	hud.show_tile_panel(tile, 0)
	_check(hud._upgrade_button.disabled, "upgrade disabled without money")
	# 카드: 긴 설명도 카드 안에
	hud.show_choices([{"type": "tile", "kind": "burn", "tag": "NEW TILE", "title": "BURN",
			"desc": Loc.t(TileDefs.get_def("burn")["desc"]), "color": Color.ORANGE}])
	# 단축키 안내
	_check(Hud.strip_key_hint("타일 옮기기  1  [M]") == "타일 옮기기  1", "strip [M]")
	_check(Hud.strip_key_hint("다시 하기  (R)") == "다시 하기", "strip (R)")
	_check(Hud.strip_key_hint("계속  (ENTER)") == "계속", "strip (ENTER)")
	_check(Hud.strip_key_hint("OVERDRIVE") == "OVERDRIVE", "no hint left alone")


func _after_layout() -> void:
	var hud := _game.hud
	var bar := hud._boss_box.get_global_rect()
	var buttons := hud._pause_button.get_parent() as Control
	_check(not bar.intersects(buttons.get_global_rect()), "boss bar does not cover the top-right buttons")
	var card := hud._choice_row.get_child(hud._choice_row.get_child_count() - 1) as Button
	var box := card.get_child(0) as Control
	_check(box.get_global_rect().end.y <= card.get_global_rect().end.y + 1.0, "card text fits inside the card")
