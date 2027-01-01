# RetroLCD - Copyright (C) 2026 Jarek Porombka (GNU GPLv3)
# If you use or enjoy this source code, feel free to buy me a coffee! :)
# https://ko-fi.com/jarekporombka | https://paypal.me/jarekporombka

class_name LcdScreen
extends Control

## Autentyczny ekran LCD z matryca 10x20, wyswietlaczem 7-segmentowym i obsluga gestow.
## Ma DOKLADNIE taki sam rozmiar niezaleznie od wybranego skina i ksztaltu konsolki!

var engine: TetrisEngine
var snake_engine: SnakeEngine

# Stan nakladki wyboru gry na ekranie LCD (po wcisnieciu przycisku GAME)
var game_select_open: bool = false
var game_select_index: int = 0
const GAME_CATALOG: Array = [
	{"code": "A", "id": "tetris", "name": "TETRIS", "available": true},
	{"code": "B", "id": "snake", "name": "SNAKE", "available": true},
]

# Klasyczny ekran startowy (Game Boy Boot Splash z logo HogWorks na ekranie LCD)
var boot_active: bool = true
var _boot_timer: float = 0.0
var _boot_chime_played: bool = false
var _boot_logo_tex: Texture2D
const BOOT_DROP_DUR: float = 0.72

var _gesture_active: bool = false
var _gesture_start: Vector2 = Vector2.ZERO
var _gesture_last: Vector2 = Vector2.ZERO
var _gesture_moved: bool = false
var _clock_timer: float = 0.0
var _last_clock_minute: int = -1
var _pause_blink: float = 0.0

# Mapa segmentow 7-seg dla cyfr 0..9: [top, top_r, bot_r, bot, bot_l, top_l, mid]
const SEG_MAP: Dictionary = {
	"0": [1, 1, 1, 1, 1, 1, 0],
	"1": [0, 1, 1, 0, 0, 0, 0],
	"2": [1, 1, 0, 1, 1, 0, 1],
	"3": [1, 1, 1, 1, 0, 0, 1],
	"4": [0, 1, 1, 0, 0, 1, 1],
	"5": [1, 0, 1, 1, 0, 1, 1],
	"6": [1, 0, 1, 1, 1, 1, 1],
	"7": [1, 1, 1, 0, 0, 0, 0],
	"8": [1, 1, 1, 1, 1, 1, 1],
	"9": [1, 1, 1, 1, 0, 1, 1],
	"-": [0, 0, 0, 0, 0, 0, 1],
}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	if ResourceLoader.exists("res://assets/pictures/hogworks_lcd_boot.png"):
		_boot_logo_tex = load("res://assets/pictures/hogworks_lcd_boot.png")


func skip_boot() -> void:
	if not boot_active:
		return
	boot_active = false
	if GameState != null and GameState.sfx != null:
		GameState.sfx.play_btn()
	queue_redraw()


func bind_engines(tetris_eng: TetrisEngine, snake_eng: SnakeEngine) -> void:
	engine = tetris_eng
	snake_engine = snake_eng
	if engine != null and not engine.state_changed.is_connected(queue_redraw):
		engine.state_changed.connect(queue_redraw)
	if snake_engine != null and not snake_engine.state_changed.is_connected(queue_redraw):
		snake_engine.state_changed.connect(queue_redraw)
	queue_redraw()


func _is_snake_active() -> bool:
	return GameState.active_game == GameState.GAME_SNAKE and snake_engine != null


func _process(delta: float) -> void:
	if boot_active:
		_boot_timer += delta
		if not _boot_chime_played and _boot_timer >= BOOT_DROP_DUR:
			_boot_chime_played = true
			if GameState != null and GameState.sfx != null:
				GameState.sfx.play_boot()
		queue_redraw()
		return
	_clock_timer += delta
	if _clock_timer >= 2.0:
		_clock_timer = 0.0
		var cur_min := int(Time.get_time_dict_from_system().get("minute", -1))
		if cur_min != _last_clock_minute:
			_last_clock_minute = cur_min
			queue_redraw()
	if engine != null and engine.state == TetrisEngine.State.PAUSED:
		_pause_blink += delta
		if _pause_blink >= 0.45:
			_pause_blink = 0.0
			queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if boot_active:
		if event is InputEventScreenTouch and event.pressed:
			skip_boot()
		elif event is InputEventMouseButton and event.pressed:
			skip_boot()
		return
	if engine == null or not GameState.gesture_enabled:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_gesture_active = true
			_gesture_start = event.position
			_gesture_last = event.position
			_gesture_moved = false
		else:
			if _gesture_active and not _gesture_moved:
				if engine.state == TetrisEngine.State.MENU or engine.state == TetrisEngine.State.GAMEOVER_DONE:
					engine.start_new_game()
				elif engine.state == TetrisEngine.State.PLAYING:
					engine.action_rotate(1)
			_gesture_active = false
	elif event is InputEventScreenDrag and _gesture_active:
		var step_x := maxf(28.0, size.x * 0.07)
		var step_y := maxf(32.0, size.y * 0.055)
		var diff: Vector2 = event.position - _gesture_last
		if absf(diff.x) >= step_x:
			var steps := int(diff.x / step_x)
			for _i in range(absi(steps)):
				if steps > 0:
					engine.action_right()
				else:
					engine.action_left()
			_gesture_last.x += float(steps) * step_x
			_gesture_moved = true
		if diff.y >= step_y:
			engine.action_down()
			_gesture_last.y += step_y
			_gesture_moved = true
		elif diff.y <= -step_y * 2.2 and not _gesture_moved and GameState.quick_down_enabled:
			engine.action_hard_drop()
			_gesture_moved = true
			_gesture_active = false


func _draw() -> void:
	var skin := GameState.get_skin()
	var lcd_bg: Color = skin["lcd_bg"]
	var lcd_on: Color = skin["lcd_on"]
	var lcd_off: Color = skin["lcd_off"]
	var lcd_ghost: Color = skin["lcd_ghost"]

	var w := size.x
	var h := size.y
	if w <= 8.0 or h <= 8.0:
		return

	# 1. Tlo ekranu LCD + refleks szkla
	draw_rect(Rect2(0, 0, w, h), lcd_bg, true)
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, 0), Vector2(w * 0.46, 0), Vector2(w * 0.16, h), Vector2(0, h)
	]), Color(1, 1, 1, 0.04))

	# 1b. Jesli trwa ekran startowy Game Boy (HogWorks LCD Boot Splash), rysuj logo i cienie szkla
	if boot_active:
		_draw_boot_splash(w, h, lcd_on, lcd_off)
		_draw_lcd_edge_shadows(w, h)
		return

	# 2. Geometria siatki 10x20 — parzyste piksele (cell, pad, board_x, board_y),
	#    zeby KAZDA kratka byla 100% identyczna zarówno w 1080p na telefonie jak i w 540x960 na PC!
	var pad := floorf(maxf(12.0, minf(w, h) * 0.024) * 0.5) * 2.0
	var inner_h := h - pad * 2.0
	var max_board_w := (w - pad * 3.0) * 0.61
	var cell := floorf(minf(inner_h / float(TetrisEngine.ROWS), max_board_w / float(TetrisEngine.COLS)) * 0.5) * 2.0
	var board_w := cell * float(TetrisEngine.COLS)
	var board_h := cell * float(TetrisEngine.ROWS)
	var board_x := pad
	var board_y := floorf((h - board_h) * 0.25) * 2.0

	# Ramka wokol pola gry 10x20
	var frame_rect := Rect2(board_x - 3.0, board_y - 3.0, board_w + 6.0, board_h + 6.0)
	draw_rect(frame_rect, lcd_on, false, 3.0)

	# 3. Rysowanie matrycy 10x20 (Tetris lub Snake!)
	var font := ThemeDB.fallback_font
	if _is_snake_active():
		_draw_snake_board(board_x, board_y, cell, board_w, board_h, lcd_bg, lcd_on, lcd_off, font)
	elif engine != null:
		var ghost_set: Dictionary = {}
		if GameState.ghost_enabled and engine.state == TetrisEngine.State.PLAYING:
			for gc in engine.get_ghost_cells():
				ghost_set[gc] = true

		var active_set: Dictionary = {}
		if engine.state == TetrisEngine.State.PLAYING or engine.state == TetrisEngine.State.PAUSED or engine.state == TetrisEngine.State.MENU:
			for ac in engine.get_current_cells():
				active_set[ac] = true

		for r in range(TetrisEngine.ROWS):
			var row_clearing := engine.is_row_clearing(r)
			for c in range(TetrisEngine.COLS):
				var cell_rect := Rect2(board_x + float(c) * cell, board_y + float(r) * cell, cell, cell)
				var is_on: bool = false
				if row_clearing:
					is_on = engine.is_clear_blink_visible()
				else:
					is_on = (engine.board[r][c] != 0) or active_set.has(Vector2i(c, r))

				if is_on:
					_draw_lcd_pixel(cell_rect, lcd_on, lcd_bg, false, true)
				elif ghost_set.has(Vector2i(c, r)):
					_draw_lcd_pixel(cell_rect, lcd_ghost, lcd_bg, true, false)
				else:
					_draw_lcd_pixel(cell_rect, lcd_off, lcd_bg, false, false)

		# Nakladki tekstowe na polu gry (GAME SELECT / WELCOME / PAUSED / GAME OVER)
		if game_select_open:
			_draw_game_select_overlay(font, Rect2(board_x, board_y, board_w, board_h), lcd_bg, lcd_on)
		elif engine.state == TetrisEngine.State.MENU:
			_draw_menu_lcd_overlay(font, Rect2(board_x, board_y, board_w, board_h), lcd_bg, lcd_on)
		elif engine.state == TetrisEngine.State.PAUSED:
			_draw_center_banner(font, Rect2(board_x, board_y, board_w, board_h), "PAUSED", "", lcd_bg, lcd_on)
		elif engine.state == TetrisEngine.State.GAMEOVER_DONE:
			var sub := "NEW RECORD!" if engine.new_record else "TAP START"
			_draw_center_banner(font, Rect2(board_x, board_y, board_w, board_h), "GAME OVER", sub, lcd_bg, lcd_on)

	# 4. Panel HUD po prawej stronie ekranu LCD
	var hud_x := floorf(board_x + board_w + pad * 1.15)
	var hud_w := floorf(w - hud_x - pad)
	var hud_rect := Rect2(hud_x, board_y, hud_w, board_h)
	_draw_right_hud(hud_rect, lcd_on, lcd_off, lcd_bg)

	# 5. Glebokie wewnetrzne cienie wciecia 3D na krawedziach szkla LCD!
	_draw_lcd_edge_shadows(w, h)


func _draw_boot_splash(w: float, h: float, lcd_on: Color, lcd_off: Color) -> void:
	var font := ThemeDB.fallback_font
	var t := clampf(_boot_timer / BOOT_DROP_DUR, 0.0, 1.0)
	# Klasyczny plynny zjazd z gory (z lekkim hamowaniem i skokiem co 2px jak LCD)
	var ease_t := 1.0 - pow(1.0 - t, 2.2)
	var logo_side := floorf(minf(w, h) * 0.48)
	var start_y := -logo_side * 0.65
	var end_y := h * 0.42 - logo_side * 0.5
	var cur_y := floorf(lerpf(start_y, end_y, ease_t) * 0.5) * 2.0
	var cx := w * 0.5
	var logo_rect := Rect2(floorf(cx - logo_side * 0.5), cur_y, logo_side, logo_side)

	# Subtelna kratka LCD w tle dla autentycznego klimatu
	var grid_step := floorf(maxf(14.0, minf(w, h) * 0.04))
	var gx := grid_step
	while gx < w:
		draw_line(Vector2(gx, 0), Vector2(gx, h), Color(lcd_off.r, lcd_off.g, lcd_off.b, 0.22), 1.0)
		gx += grid_step
	var gy := grid_step
	while gy < h:
		draw_line(Vector2(0, gy), Vector2(w, gy), Color(lcd_off.r, lcd_off.g, lcd_off.b, 0.22), 1.0)
		gy += grid_step

	if _boot_logo_tex != null:
		# Cien pod szklem LCD (+2, +2)
		draw_texture_rect(_boot_logo_tex, Rect2(logo_rect.position + Vector2(2.0, 2.0), logo_rect.size), false, Color(0.0, 0.0, 0.0, 0.18))
		# Monochromatyczny stempel HogWorks w kolorze tuszu LCD
		draw_texture_rect(_boot_logo_tex, logo_rect, false, lcd_on)

	# Podpis pod stemplem + mrugajace "PRESS ANY KEY TO CONTINUE" pojawiaja sie po "ba-ding!"
	if t >= 0.96:
		var title_fs := int(clampf(w * 0.068, 22.0, 48.0))
		var sub_fs := int(clampf(w * 0.036, 13.0, 26.0))
		var prompt_fs := int(clampf(w * 0.038, 13.0, 26.0))
		var y_txt := floorf(end_y + logo_side + title_fs * 1.10)
		_draw_centered_text(font, Vector2(cx + 2.0, y_txt + 2.0), "HOGWORKS", title_fs, Color(0.0, 0.0, 0.0, 0.18))
		_draw_centered_text(font, Vector2(cx, y_txt), "HOGWORKS", title_fs, lcd_on)
		_draw_centered_text(font, Vector2(cx, y_txt + sub_fs * 1.55), "GAME LAB  •  HOGWORKS.DE", sub_fs, lcd_on)
		# Klasyczny mrugajacy napis "PRESS ANY KEY TO CONTINUE"
		var blink_on := int(floorf((_boot_timer - BOOT_DROP_DUR) / 0.55)) % 2 == 0
		if blink_on:
			var y_prompt := floorf(minf(h - prompt_fs * 1.25, y_txt + sub_fs * 3.5))
			_draw_centered_text(font, Vector2(cx, y_prompt), "PRESS ANY KEY TO CONTINUE", prompt_fs, lcd_on)


func _draw_lcd_edge_shadows(w: float, h: float) -> void:
	# Gora i lewa: mocny cien rzucany przez obudowe (alpha 0.45 -> 0.0 na 22px)
	# Dol i prawa: jasniejszy refleks swiatla (alpha 0.25 -> 0.0 na 10px)
	var sh_depth := 22.0
	var hi_depth := 10.0
	var c_sh_start := Color(0.0, 0.0, 0.0, 0.45)
	var c_sh_end := Color(0.0, 0.0, 0.0, 0.0)
	var c_hi_start := Color(1.0, 1.0, 1.0, 0.25)
	var c_hi_end := Color(1.0, 1.0, 1.0, 0.0)
	draw_polygon(
		PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, sh_depth), Vector2(0, sh_depth)]),
		PackedColorArray([c_sh_start, c_sh_start, c_sh_end, c_sh_end])
	)
	draw_polygon(
		PackedVector2Array([Vector2(0, 0), Vector2(sh_depth, 0), Vector2(sh_depth, h), Vector2(0, h)]),
		PackedColorArray([c_sh_start, c_sh_end, c_sh_end, c_sh_start])
	)
	draw_polygon(
		PackedVector2Array([Vector2(0, h - hi_depth), Vector2(w, h - hi_depth), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([c_hi_end, c_hi_end, c_hi_start, c_hi_start])
	)
	draw_polygon(
		PackedVector2Array([Vector2(w - hi_depth, 0), Vector2(w, 0), Vector2(w, h), Vector2(w - hi_depth, h)]),
		PackedColorArray([c_hi_end, c_hi_start, c_hi_start, c_hi_end])
	)


func _draw_lcd_pixel(rect: Rect2, col: Color, bg_col: Color, is_ghost: bool, cast_shadow: bool = false) -> void:
	# Klasyczny klocek LCD z subtelnym cieniem pod szklem (efekt glebi prawdziwego Brick Game!)
	var s := floorf(rect.size.x * 0.5) * 2.0
	var x0 := floorf(rect.position.x * 0.5) * 2.0
	var y0 := floorf(rect.position.y * 0.5) * 2.0
	var m := floorf(maxf(2.0, s * 0.06) * 0.5) * 2.0
	var bw := floorf(maxf(4.0, s * 0.13) * 0.5) * 2.0
	var gap := floorf(maxf(2.0, s * 0.09) * 0.5) * 2.0

	var outer := Rect2(x0 + m, y0 + m, s - m * 2.0, s - m * 2.0)
	var mid_in := m + bw
	var mid := Rect2(x0 + mid_in, y0 + mid_in, s - mid_in * 2.0, s - mid_in * 2.0)
	var inner_in := mid_in + gap
	var inner := Rect2(x0 + inner_in, y0 + inner_in, s - inner_in * 2.0, s - inner_in * 2.0)

	# Subtelny cien pod szklem LCD (alpha = 0.18, przesuniety o 2px w prawo i w dol)
	if cast_shadow:
		var sh_off := Vector2(2.0, 2.0)
		var sh_col := Color(0.0, 0.0, 0.0, 0.18)
		draw_rect(Rect2(outer.position + sh_off, outer.size), sh_col, true)
		if mid.size.x > 1.0 and mid.size.y > 1.0:
			draw_rect(Rect2(mid.position + sh_off, mid.size), bg_col, true)
		if not is_ghost and inner.size.x > 1.0 and inner.size.y > 1.0:
			draw_rect(Rect2(inner.position + sh_off, inner.size), sh_col, true)

	draw_rect(outer, col, true)
	if mid.size.x > 1.0 and mid.size.y > 1.0:
		draw_rect(mid, bg_col, true)
	if not is_ghost and inner.size.x > 1.0 and inner.size.y > 1.0:
		draw_rect(inner, col, true)


func _draw_game_select_overlay(font: Font, rect: Rect2, lcd_bg: Color, lcd_on: Color) -> void:
	var box := rect.grow(-4.0)
	draw_rect(box, lcd_bg, true)
	draw_rect(box, lcd_on, false, 3.0)

	var cx := box.position.x + box.size.x * 0.5
	var fs_title := int(clampf(box.size.x * 0.105, 18.0, 40.0))
	var fs_item := int(clampf(box.size.x * 0.076, 13.0, 28.0))
	var fs_hint := int(clampf(box.size.x * 0.060, 11.0, 22.0))

	_draw_centered_text(font, Vector2(cx, box.position.y + box.size.y * 0.11), "SELECT GAME", fs_title, lcd_on)
	draw_line(
		Vector2(box.position.x + 14.0, box.position.y + box.size.y * 0.145),
		Vector2(box.end.x - 14.0, box.position.y + box.size.y * 0.145),
		lcd_on,
		2.5
	)

	var start_y := box.position.y + box.size.y * 0.24
	var step_y := box.size.y * 0.115
	for i in range(GAME_CATALOG.size()):
		var item: Dictionary = GAME_CATALOG[i]
		var row_y := start_y + float(i) * step_y
		var is_sel: bool = (i == game_select_index)
		var row_rect := Rect2(box.position.x + 12.0, row_y - fs_item * 0.95, box.size.x - 24.0, fs_item * 1.45)
		if is_sel:
			draw_rect(row_rect, lcd_on, true)
		var txt := "%s %s - %s" % [">" if is_sel else " ", str(item["code"]), str(item["name"])]
		draw_string(font, Vector2(row_rect.position.x + 10.0, row_y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_item, lcd_bg if is_sel else lcd_on)

	_draw_centered_text(font, Vector2(cx, box.end.y - box.size.y * 0.11), "UP/DOWN: SELECT", fs_hint, lcd_on)
	_draw_centered_text(font, Vector2(cx, box.end.y - box.size.y * 0.055), "A/START: OK • GAME: EXIT", fs_hint, lcd_on)


func _draw_snake_board(board_x: float, board_y: float, cell: float, board_w: float, board_h: float, lcd_bg: Color, lcd_on: Color, lcd_off: Color, font: Font) -> void:
	var is_curtain := (snake_engine.state == SnakeEngine.State.GAMEOVER_ANIM or snake_engine.state == SnakeEngine.State.RESET_ANIM)
	var snake_set: Dictionary = {}
	if not is_curtain:
		for pt in snake_engine.snake:
			snake_set[pt] = true

	for r in range(SnakeEngine.ROWS):
		for c in range(SnakeEngine.COLS):
			var cell_rect := Rect2(board_x + float(c) * cell, board_y + float(r) * cell, cell, cell)
			var is_on := false
			if is_curtain:
				is_on = (snake_engine.board[r][c] != 0)
			else:
				var p := Vector2i(c, r)
				var is_food := (p == snake_engine.food and snake_engine.is_food_visible() and snake_engine.state != SnakeEngine.State.GAMEOVER_DONE)
				is_on = (snake_engine.obstacles[r][c] != 0) or snake_set.has(p) or is_food
			_draw_lcd_pixel(cell_rect, lcd_on if is_on else lcd_off, lcd_bg, false, is_on)

	var rect := Rect2(board_x, board_y, board_w, board_h)
	if game_select_open:
		_draw_game_select_overlay(font, rect, lcd_bg, lcd_on)
	elif snake_engine.state == SnakeEngine.State.MENU:
		_draw_menu_lcd_overlay(font, rect, lcd_bg, lcd_on)
	elif snake_engine.state == SnakeEngine.State.PAUSED:
		_draw_center_banner(font, rect, "PAUSED", "", lcd_bg, lcd_on)
	elif snake_engine.state == SnakeEngine.State.GAMEOVER_DONE:
		var sub := "NEW RECORD!" if snake_engine.new_record else "TAP START"
		_draw_center_banner(font, rect, "GAME OVER", sub, lcd_bg, lcd_on)


func _draw_menu_lcd_overlay(font: Font, rect: Rect2, lcd_bg: Color, lcd_on: Color) -> void:
	var cx := rect.position.x + rect.size.x * 0.5
	var fs_title := int(clampf(rect.size.x * 0.115, 18.0, 44.0))
	var fs_sub := int(clampf(rect.size.x * 0.068, 12.0, 26.0))

	# Delikatne podbicie czytelnosci tekstu na gornej polowie matrycy
	draw_rect(Rect2(rect.position.x + 6, rect.position.y + rect.size.y * 0.04, rect.size.x - 12, rect.size.y * 0.44), Color(lcd_bg.r, lcd_bg.g, lcd_bg.b, 0.72), true)

	_draw_centered_text(font, Vector2(cx, rect.position.y + rect.size.y * 0.13), "WELCOME", fs_title, lcd_on)
	var mode_tag := I18n.tr_key("mode_chill_short") if GameState.speed_mode == GameState.MODE_CHILL else (I18n.tr_key("mode_gameboy_short") if GameState.speed_mode == GameState.MODE_GAMEBOY else I18n.tr_key("mode_normal_short"))
	if _is_snake_active():
		var wall_tag := "WALLS" if GameState.snake_walls_solid else "WRAP"
		_draw_centered_text(font, Vector2(cx, rect.position.y + rect.size.y * 0.21), "B - SNAKE", int(fs_sub * 1.15), lcd_on)
		_draw_centered_text(font, Vector2(cx, rect.position.y + rect.size.y * 0.28), "%s • %s" % [mode_tag, wall_tag], fs_sub, lcd_on)
	else:
		var algo_tag := "7-BAG" if GameState.piece_algo == GameState.ALGO_BAG7 else "RND"
		_draw_centered_text(font, Vector2(cx, rect.position.y + rect.size.y * 0.21), "A - TETRIS", int(fs_sub * 1.15), lcd_on)
		_draw_centered_text(font, Vector2(cx, rect.position.y + rect.size.y * 0.28), "%s • %s" % [mode_tag, algo_tag], fs_sub, lcd_on)
	_draw_centered_text(font, Vector2(cx, rect.position.y + rect.size.y * 0.36), "DIR: SPEED / LVL", fs_sub, lcd_on)
	_draw_centered_text(font, Vector2(cx, rect.position.y + rect.size.y * 0.43), "START TO PLAY", int(fs_sub * 1.05), lcd_on)


func _draw_center_banner(font: Font, rect: Rect2, title: String, subtitle: String, lcd_bg: Color, lcd_on: Color) -> void:
	var box_h := rect.size.y * (0.20 if not subtitle.is_empty() else 0.13)
	var box := Rect2(rect.position.x + 8.0, rect.position.y + (rect.size.y - box_h) * 0.44, rect.size.x - 16.0, box_h)
	draw_rect(box, lcd_bg, true)
	draw_rect(box, lcd_on, false, 3.0)
	var cx := box.position.x + box.size.x * 0.5
	var fs_title := int(clampf(rect.size.x * 0.11, 18.0, 42.0))
	var fs_sub := int(clampf(rect.size.x * 0.068, 12.0, 26.0))
	if subtitle.is_empty():
		_draw_centered_text(font, Vector2(cx, box.position.y + box.size.y * 0.64), title, fs_title, lcd_on)
	else:
		_draw_centered_text(font, Vector2(cx, box.position.y + box.size.y * 0.44), title, fs_title, lcd_on)
		_draw_centered_text(font, Vector2(cx, box.position.y + box.size.y * 0.78), subtitle, fs_sub, lcd_on)


func _draw_bold_string(font: Font, pos: Vector2, text: String, font_size: int, col: Color) -> void:
	# Wyrazny, gruby druk LCD (podwojne rysowanie z przesunieciem 1.2px)
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)
	draw_string(font, pos + Vector2(1.2, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)


func _draw_centered_text(font: Font, center_baseline: Vector2, text: String, font_size: int, col: Color) -> void:
	var sz := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	_draw_bold_string(font, Vector2(center_baseline.x - sz.x * 0.5, center_baseline.y), text, font_size, col)


func _draw_right_hud(rect: Rect2, lcd_on: Color, lcd_off: Color, lcd_bg: Color) -> void:
	var font := ThemeDB.fallback_font
	var x := rect.position.x
	var y := rect.position.y
	var w := rect.size.x
	var h := rect.size.y

	var lbl_fs := int(clampf(w * 0.135, 16.0, 30.0))
	var seg_h := floorf(clampf(h * 0.058, 24.0, 48.0))

	var is_snake := _is_snake_active()

	# 1. SCORE (zawsze aktualny wynik)
	var score_val := (snake_engine.score if is_snake else (engine.score if engine != null else 0))
	_draw_bold_string(font, Vector2(x, floorf(y + lbl_fs)), "SCORE", lbl_fs, lcd_on)
	_draw_7seg_number(Rect2(x, floorf(y + lbl_fs + 8.0), w, seg_h), str(score_val), 6, lcd_on, lcd_off)

	# 2. HI-SCORE (identyczny rozmiar jak SCORE!)
	var y2 := floorf(y + h * 0.158)
	_draw_bold_string(font, Vector2(x, y2 + lbl_fs), "HI-SCORE", lbl_fs, lcd_on)
	var hi_val := (snake_engine.get_display_hi_score() if is_snake else (engine.get_display_hi_score() if engine != null else 0))
	_draw_7seg_number(Rect2(x, y2 + lbl_fs + 8.0, w, seg_h), str(hi_val), 6, lcd_on, lcd_off)

	# 3. LEVEL
	var y3 := floorf(y + h * 0.312)
	_draw_bold_string(font, Vector2(x, y3 + lbl_fs), "LEVEL", lbl_fs, lcd_on)
	var lvl_val := (snake_engine.level if is_snake else (engine.level if engine != null else GameState.start_level))
	_draw_7seg_number(Rect2(x, y3 + lbl_fs + 6.0, w, seg_h), str(lvl_val), 2, lcd_on, lcd_off)

	# 4. SPEED
	var y4 := floorf(y + h * 0.452)
	_draw_bold_string(font, Vector2(x, y4 + lbl_fs), "SPEED", lbl_fs, lcd_on)
	var spd_val := (snake_engine.speed if is_snake else (engine.speed if engine != null else GameState.start_speed))
	_draw_7seg_number(Rect2(x, y4 + lbl_fs + 6.0, w, seg_h), str(spd_val), 2, lcd_on, lcd_off)

	# 5. NEXT (Tetris) lub LENGTH / TURBO (Snake)
	var y5 := floorf(y + h * 0.590)
	if is_snake:
		_draw_bold_string(font, Vector2(x, y5 + lbl_fs), "TURBO" if snake_engine.turbo_active else "LENGTH", lbl_fs, lcd_on)
		_draw_7seg_number(Rect2(x, y5 + lbl_fs + 10.0, w, seg_h), str(snake_engine.snake.size()), 3, lcd_on, lcd_off)
	else:
		_draw_bold_string(font, Vector2(x, y5 + lbl_fs), "NEXT", lbl_fs, lcd_on)
		var mini_cell := floorf(minf(w / 4.2, (h * 0.135) / 3.0))
		var mini_x := floorf(x + (w - mini_cell * 4.0) * 0.5)
		var mini_y := floorf(y5 + lbl_fs + 10.0)
		var next_cells: Dictionary = {}
		if engine != null:
			for nc in engine.get_next_piece_cells():
				next_cells[nc] = true
		for mr in range(3):
			for mc in range(4):
				var r_cell := Rect2(mini_x + float(mc) * mini_cell, mini_y + float(mr) * mini_cell, mini_cell, mini_cell)
				if next_cells.has(Vector2i(mc, mr)):
					_draw_lcd_pixel(r_cell, lcd_on, lcd_bg, false, true)
				else:
					_draw_lcd_pixel(r_cell, lcd_off, lcd_bg, false, false)

	# 6. SPEED UP / MODE
	var y6 := floorf(y + h * 0.780)
	var is_chill := false
	if is_snake:
		is_chill = (snake_engine.session_mode == GameState.MODE_CHILL) if snake_engine.state != SnakeEngine.State.MENU else (GameState.speed_mode == GameState.MODE_CHILL)
	else:
		is_chill = (engine.session_mode == GameState.MODE_CHILL) if (engine != null and engine.state != TetrisEngine.State.MENU) else (GameState.speed_mode == GameState.MODE_CHILL)
	_draw_bold_string(font, Vector2(x, y6 + lbl_fs), I18n.tr_key("mode_chill_short") if is_chill else "SPEED UP", lbl_fs, lcd_on)
	if is_chill:
		_draw_7seg_number(Rect2(x, y6 + lbl_fs + 6.0, w, seg_h), "--", 2, lcd_on, lcd_off)
	else:
		var pct := (snake_engine.get_speed_up_percent() if is_snake else (engine.get_speed_up_percent() if engine != null else 0))
		var pct_str := "%d" % maxi(0, pct)
		var pct_w := floorf(w - lbl_fs * 1.15)
		_draw_7seg_number(Rect2(x, y6 + lbl_fs + 6.0, pct_w, seg_h), pct_str, 3, lcd_on, lcd_off)
		_draw_bold_string(font, Vector2(x + pct_w + 4.0, y6 + lbl_fs + seg_h), "%", int(lbl_fs * 1.1), lcd_on)

	# 7. Dolny pasek ikon LCD: glosnik, pauza, WYRAZNY zegarek HH:MM
	var bot_h := floorf(seg_h * 0.86)
	var bot_y := floorf(y + h - bot_h)
	_draw_speaker_icon(Rect2(x, bot_y + 2.0, bot_h * 0.90, bot_h * 0.80), GameState.sound_enabled, lcd_on, lcd_off)

	var pause_on := (snake_engine.state == SnakeEngine.State.PAUSED) if is_snake else (engine != null and engine.state == TetrisEngine.State.PAUSED)
	var pause_col := lcd_on if pause_on else lcd_off
	var px := x + bot_h * 1.08
	var bar_w := floorf(maxf(4.0, bot_h * 0.14))
	draw_rect(Rect2(px, bot_y + 3.0, bar_w, bot_h * 0.74), pause_col, true)
	draw_rect(Rect2(px + bar_w * 2.1, bot_y + 3.0, bar_w, bot_h * 0.74), pause_col, true)

	# Wyrazny zegar HH:MM (duze, czytelne cyfry!)
	var t_dict := Time.get_time_dict_from_system()
	var clock_str := "%02d:%02d" % [int(t_dict.get("hour", 0)), int(t_dict.get("minute", 0))]
	var clock_fs := int(clampf(bot_h * 0.95, 22.0, 42.0))
	var clock_sz := font.get_string_size(clock_str, HORIZONTAL_ALIGNMENT_LEFT, -1, clock_fs)
	var clock_x := x + w - clock_sz.x
	_draw_bold_string(font, Vector2(clock_x, bot_y + bot_h * 0.84), clock_str, clock_fs, lcd_on)

	# 7b. Stempel swini HogWorks w prawo i na dol — tuz obok godziny!
	if _boot_logo_tex != null:
		var left_lim := px + bar_w * 4.2 + 8.0
		var right_lim := clock_x - 10.0
		var avail_w := maxf(0.0, right_lim - left_lim)
		var avail_h := maxf(0.0, (bot_y + bot_h) - (y6 + lbl_fs + 14.0))
		var stamp_sz := floorf(minf(avail_w, avail_h))
		if stamp_sz >= 22.0:
			var stamp_x := floorf(right_lim - stamp_sz)
			var stamp_y := floorf((bot_y + bot_h) - stamp_sz)
			var sr := Rect2(stamp_x, stamp_y, stamp_sz, stamp_sz)
			draw_texture_rect(_boot_logo_tex, Rect2(sr.position + Vector2(1.5, 1.5), sr.size), false, Color(0.0, 0.0, 0.0, 0.16))
			draw_texture_rect(_boot_logo_tex, sr, false, Color(lcd_on.r, lcd_on.g, lcd_on.b, 0.95))


func _draw_speaker_icon(rect: Rect2, sound_on: bool, lcd_on: Color, lcd_off: Color) -> void:
	var x := rect.position.x
	var y := rect.position.y
	var h := rect.size.y
	# Korpus glosnika
	var poly := PackedVector2Array([
		Vector2(x, y + h * 0.30),
		Vector2(x + h * 0.28, y + h * 0.30),
		Vector2(x + h * 0.56, y + h * 0.06),
		Vector2(x + h * 0.56, y + h * 0.94),
		Vector2(x + h * 0.28, y + h * 0.70),
		Vector2(x, y + h * 0.70),
	])
	draw_colored_polygon(poly, lcd_on)
	if sound_on:
		draw_arc(Vector2(x + h * 0.60, y + h * 0.50), h * 0.22, -0.8, 0.8, 8, lcd_on, 2.2)
		draw_arc(Vector2(x + h * 0.60, y + h * 0.50), h * 0.38, -0.8, 0.8, 8, lcd_on, 2.2)
	else:
		var cx := x + h * 0.85
		var cy := y + h * 0.50
		var r := h * 0.22
		draw_line(Vector2(cx - r, cy - r), Vector2(cx + r, cy + r), lcd_on, 2.5)
		draw_line(Vector2(cx + r, cy - r), Vector2(cx - r, cy + r), lcd_on, 2.5)


func _draw_7seg_number(rect: Rect2, text: String, total_slots: int, col_on: Color, col_off: Color) -> void:
	var h := floorf(rect.size.y)
	var gap := floorf(maxf(5.0, h * 0.14))
	var digit_w := floorf(minf(h * 0.54, (rect.size.x - float(total_slots - 1) * gap) / float(total_slots)))
	var total_w := float(total_slots) * digit_w + float(total_slots - 1) * gap
	var start_x := floorf(rect.position.x + rect.size.x - total_w)
	var start_y := floorf(rect.position.y)

	var padded := text
	if padded.length() > total_slots:
		padded = padded.right(total_slots)
	var empty_left := total_slots - padded.length()

	for i in range(total_slots):
		var dx := start_x + float(i) * (digit_w + gap)
		var d_rect := Rect2(dx, start_y, digit_w, h)
		if i < empty_left:
			_draw_7seg_digit(d_rect, "", col_on, col_off)
		else:
			_draw_7seg_digit(d_rect, padded[i - empty_left], col_on, col_off)


func _draw_7seg_clock(rect: Rect2, clock_str: String, col_on: Color, col_off: Color) -> void:
	# Format HH:MM (4 cyfry + dwukropek)
	var h := rect.size.y
	var colon_w := maxf(4.0, h * 0.24)
	var gap := maxf(2.0, h * 0.11)
	var digit_w := minf(h * 0.50, (rect.size.x - colon_w - gap * 4.0) / 4.0)
	var total_w := digit_w * 4.0 + colon_w + gap * 4.0
	var sx := rect.position.x + rect.size.x - total_w

	_draw_7seg_digit(Rect2(sx, rect.position.y, digit_w, h), clock_str[0], col_on, col_off)
	sx += digit_w + gap
	_draw_7seg_digit(Rect2(sx, rect.position.y, digit_w, h), clock_str[1], col_on, col_off)
	sx += digit_w + gap
	var dot_r := maxf(1.8, h * 0.08)
	draw_rect(Rect2(sx + colon_w * 0.35, rect.position.y + h * 0.28, dot_r * 1.6, dot_r * 1.6), col_on, true)
	draw_rect(Rect2(sx + colon_w * 0.35, rect.position.y + h * 0.65, dot_r * 1.6, dot_r * 1.6), col_on, true)
	sx += colon_w + gap
	_draw_7seg_digit(Rect2(sx, rect.position.y, digit_w, h), clock_str[3], col_on, col_off)
	sx += digit_w + gap
	_draw_7seg_digit(Rect2(sx, rect.position.y, digit_w, h), clock_str[4], col_on, col_off)


func _draw_7seg_digit(rect: Rect2, ch: String, col_on: Color, col_off: Color) -> void:
	# Parzyste wspolrzedne i parzysta grubosc t — zero rozmycia na 1080p i 540p!
	var x := floorf(rect.position.x * 0.5) * 2.0
	var y := floorf(rect.position.y * 0.5) * 2.0
	var w := floorf(rect.size.x * 0.5) * 2.0
	var h := floorf(rect.size.y * 0.5) * 2.0
	var t := floorf(clampf(w * 0.25, 4.0, 8.0) * 0.5) * 2.0
	var half := floorf(h * 0.25) * 2.0
	var g := 2.0

	var segs: Array = [
		Rect2(x + t, y, w - t * 2.0, t), # 0: top
		Rect2(x + w - t, y + g, t, half - g - t * 0.5), # 1: top_r
		Rect2(x + w - t, y + half + t * 0.5, t, h - half - t * 0.5 - g), # 2: bot_r
		Rect2(x + t, y + h - t, w - t * 2.0, t), # 3: bot
		Rect2(x, y + half + t * 0.5, t, h - half - t * 0.5 - g), # 4: bot_l
		Rect2(x, y + g, t, half - g - t * 0.5), # 5: top_l
		Rect2(x + t, y + half - floorf(t * 0.5), w - t * 2.0, t), # 6: mid
	]

	var mask: Array = SEG_MAP.get(ch, [0, 0, 0, 0, 0, 0, 0])
	var sh_col := Color(0.0, 0.0, 0.0, 0.18)
	for i in range(7):
		if mask[i] == 1:
			draw_rect(Rect2(segs[i].position + Vector2(2.0, 2.0), segs[i].size), sh_col, true)
			draw_rect(segs[i], col_on, true)
		else:
			draw_rect(segs[i], col_off, true)
