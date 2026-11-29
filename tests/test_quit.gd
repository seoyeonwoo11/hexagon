extends SceneTree
## 실행: godot --headless --fixed-fps 60 --path . -s res://tests/test_quit.gd
## 게임 끝내기 버튼: 두 번 눌러야 끝남, 확인 대기는 시간이 지나면 풀림, 끝내면 결과창과 SHARD 정산.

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
	var button: Button = hud._quit_button
	_check(button.visible, "quit button shows during a run")
	_check(button.text == "게임 끝내기", "quit button is translated (got %s)" % button.text)
	_check(button.custom_minimum_size.y >= 60, "quit button is big enough to tap")

	# 한 번 누르면 확인 대기만, 판은 그대로
	button.pressed.emit()
	_check(hud.is_quit_armed(), "first press arms")
	_check(not _game.is_over, "first press does not end the run")
	_check(button.text == "다시 누르면 끝", "armed text (got %s)" % button.text)

	# 시간이 지나면 풀림
	hud._quit_armed_until = Time.get_ticks_msec() - 1
	hud._process(0.0)
	_check(not hud.is_quit_armed(), "armed state times out")
	_check(button.text == "게임 끝내기", "text returns after timeout")

	# 웨이브 3을 깨고 카드 고르는 중에 끝내기
	_game.wave = 3
	_game._on_wave_cleared()
	_check(_game.state == Game.State.CHOOSING, "cards are up")
	var shards_before := Meta.shards
	button.pressed.emit()
	button.pressed.emit()
	_check(_game.is_over, "second press ends the run")
	_check(_game.results.is_open(), "results screen opens")
	_check(not hud._choice_overlay.visible, "cards are hidden")
	_check(not button.visible, "quit button hides after the run ends")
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
