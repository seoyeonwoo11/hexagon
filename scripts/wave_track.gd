class_name WaveTrack
extends Control
## 웨이브 글자 아래 진행 줄: 최종 웨이브까지 한 칸씩. 지난 웨이브는 스테이지 색, 지금 웨이브는 흰색으로
## 조금 길게, 보스 웨이브(10, 20, 30)는 작은 육각형. 무한 모드에서는 숨긴다.

var wave := 0
var color := Color(0.0, 0.95, 1.0)


func _init() -> void:
	custom_minimum_size = Vector2(300, 18)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_progress(value: int, c: Color) -> void:
	if value == wave and c.is_equal_approx(color):
		return
	wave = value
	color = c
	queue_redraw()


func _draw() -> void:
	var n := EnemyDefs.FINAL_WAVE
	var step := size.x / n
	var mid := size.y / 2.0
	for i in n:
		var w := i + 1
		var x := step * (i + 0.5)
		var col: Color
		if w < wave:
			col = Color(color, 0.85)
		elif w == wave:
			col = Color.WHITE
		else:
			col = Color(color, 0.18)
		if EnemyDefs.is_boss_wave(w):
			var r := size.y * 0.42
			var hex := PackedVector2Array()
			for k in 7:
				hex.append(Vector2(x, mid) + Vector2.from_angle(-PI / 2.0 + TAU * k / 6.0) * r)
			if w <= wave:
				draw_colored_polygon(hex.slice(0, 6), col)
			draw_polyline(hex, col if w > wave else col.lightened(0.2), 1.5, true)
		else:
			var h := size.y * (0.9 if w == wave else 0.5)
			var bw := maxf(step * 0.45, 2.0)
			draw_rect(Rect2(x - bw / 2.0, mid - h / 2.0, bw, h), col)
