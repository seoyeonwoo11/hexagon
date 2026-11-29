extends SceneTree
## 실행: godot --headless --fixed-fps 60 --path . -s res://tests/test_quit.gd
## 일시정지 창: 계속 / 소리 / 게임 끝내기 버튼. 게임 끝내기는 판을 바로 끝내고 결과창과 SHARD 정산.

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
		if _failures == 0:
			print("ALL TESTS PASSED")
		quit(1 if _failures > 0 else 0)
	return false


func _run() -> void:
	var hud := _game.hud
	var actions: HBoxContainer = hud._pause_actions
	var quit_button: Button = hud._quit_button
	_check(not actions.is_visible_in_tree(), "pause buttons are hidden while playing")
	_check(quit_button.text == "게임 끝내기", "quit button is translated (got %s)" % quit_button.text)
	_check(quit_button.custom_minimum_size.y >= 70, "pause buttons are big enough to tap")
	var labels := []
	for b in actions.get_children():
		labels.append((b as Button).text)
	_check(labels == ["계속하기", "소리", "게임 끝내기"], "pause buttons (got %s)" % [labels])

	# 오른쪽 위 줄에는 소리/게임 끝내기가 없다
	for b in hud._pause_button.get_parent().get_children():
		_check((b as Button).text != "소리" and (b as Button).text != "게임 끝내기",
				"top row has no %s" % (b as Button).text)

	# PAUSE로 창을 열고 계속하기로 닫기
	_game.toggle_pause()
	_check(paused and actions.is_visible_in_tree(), "pause window shows the buttons")
	(actions.get_child(0) as Button).pressed.emit()
	_check(not paused and not hud.is_overlay_visible(), "RESUME closes the pause window")

	# 웨이브 3을 깨고 카드 고르는 중에 일시정지 -> 게임 끝내기
	_game.wave = 3
	_game._on_wave_cleared()
	_check(_game.state == Game.State.CHOOSING, "cards are up")
	_game.toggle_pause()
	var shards_before := Meta.shards
	quit_button.pressed.emit()
	_check(_game.is_over, "END GAME ends the run with one press")
	_check(_game.results.is_open(), "results screen opens")
	_check(not hud.is_overlay_visible(), "pause window closes")
	_check(not hud._choice_overlay.visible, "cards are hidden")
	_check(paused, "game is paused behind results")
	_check(_game.run_results()["quit"], "results know the run was quit")
	_check(_game.results._tag.text.ends_with("게임 종료"),
			"results tag says run ended (got %s)" % _game.results._tag.text)
	_check(Meta.shards - shards_before == Meta.shards_for_run(3, _game.stage),
			"quitting pays shards like losing at that wave")

	# 끝난 뒤에는 다시 눌러도 아무 일 없음
	var shards_after := Meta.shards
	_game.quit_run()
	_check(Meta.shards == shards_after, "quitting twice pays nothing more")
