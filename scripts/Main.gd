# RetroLCD - Copyright (C) 2026 Jarek Porombka (GNU GPLv3)
# If you use or enjoy this source code, feel free to buy me a coffee! :)
# https://ko-fi.com/jarekporombka | https://paypal.me/jarekporombka

extends Control

## Glowny kontroler sceny RetroLCD.
## Laczy ConsoleShell, LcdScreen, silniki gier (Tetris + Snake) oraz OptionsOverlay.

var engine: TetrisEngine
var snake_engine: SnakeEngine
var shell: ConsoleShell
var lcd: LcdScreen
var options_overlay: OptionsOverlay

# Obsluga klawiatury na PC z DAS
var _key_held_dir: String = ""
var _key_das_timer: float = 0.0
var _key_das_repeating: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	engine = TetrisEngine.new()
	add_child(engine)

	snake_engine = SnakeEngine.new()
	add_child(snake_engine)

	shell = ConsoleShell.new()
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shell.button_triggered.connect(_on_console_button)
	shell.button_released.connect(_on_console_button_released)
	add_child(shell)

	lcd = LcdScreen.new()
	lcd.bind_engines(engine, snake_engine)
	lcd.game_select_index = 1 if GameState.active_game == GameState.GAME_SNAKE else 0
	add_child(lcd)

	options_overlay = OptionsOverlay.new()
	options_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	options_overlay.closed.connect(_on_options_closed)
	add_child(options_overlay)

	GameState.skin_changed.connect(_refresh_layout_and_redraw)
	GameState.settings_changed.connect(_refresh_layout_and_redraw)
	resized.connect(_layout_lcd)

	call_deferred("_layout_lcd")


func _is_snake() -> bool:
	return GameState.active_game == GameState.GAME_SNAKE


func _pause_active_game() -> void:
	if _is_snake():
		snake_engine.pause_if_playing()
	else:
		engine.pause_if_playing()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if options_overlay != null and options_overlay.visible:
			options_overlay.handle_back()
		elif lcd != null and lcd.game_select_open:
			lcd.game_select_open = false
			lcd.queue_redraw()
		elif _is_snake() and snake_engine != null and snake_engine.state == SnakeEngine.State.PLAYING:
			snake_engine.toggle_pause_or_start()
		elif not _is_snake() and engine != null and engine.state == TetrisEngine.State.PLAYING:
			engine.toggle_pause_or_start()
		else:
			get_tree().quit()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if engine != null:
			engine.pause_if_playing()
			engine.save_current_session()
		if snake_engine != null:
			snake_engine.pause_if_playing()
			snake_engine.save_current_session()
		if shell != null:
			shell.clear_all_pressed()


func _layout_lcd() -> void:
	if shell == null or lcd == null:
		return
	var r := shell.get_lcd_rect()
	lcd.position = r.position
	lcd.size = r.size
	lcd.queue_redraw()
	shell.queue_redraw()


func _refresh_layout_and_redraw() -> void:
	_layout_lcd()
	if lcd != null:
		lcd.queue_redraw()
	if shell != null:
		shell.queue_redraw()


func _on_options_closed() -> void:
	if shell != null:
		shell.clear_all_pressed()
	_refresh_layout_and_redraw()


func _switch_to_game(game_id: String) -> void:
	if GameState.active_game == game_id:
		return
	# Zapisz i zapauzuj poprzednia gre przed przelaczeniem!
	_pause_active_game()
	if engine != null:
		engine.save_current_session()
	if snake_engine != null:
		snake_engine.save_current_session()

	GameState.active_game = game_id
	GameState.save_settings()
	lcd.queue_redraw()


func _on_console_button(action: String) -> void:
	if options_overlay.visible:
		return
	if lcd != null and lcd.boot_active:
		lcd.skip_boot()
		return

	# Przycisk GAME otwiera/zamyka liste gier na ekranie LCD (bez resetowania obecnej gry!)
	if action == "game":
		GameState.sfx.play_btn()
		GameState.vibrate(14)
		if lcd.game_select_open:
			lcd.game_select_open = false
		else:
			_pause_active_game()
			lcd.game_select_index = 1 if _is_snake() else 0
			lcd.game_select_open = true
		lcd.queue_redraw()
		return

	# Nawigacja po liscie gier na ekranie LCD
	if lcd.game_select_open:
		match action:
			"up":
				lcd.game_select_index = (lcd.game_select_index - 1 + LcdScreen.GAME_CATALOG.size()) % LcdScreen.GAME_CATALOG.size()
				GameState.sfx.play_btn()
				GameState.vibrate(14, 0.50)
				lcd.queue_redraw()
			"down":
				lcd.game_select_index = (lcd.game_select_index + 1) % LcdScreen.GAME_CATALOG.size()
				GameState.sfx.play_btn()
				GameState.vibrate(14, 0.50)
				lcd.queue_redraw()
			"a", "start":
				var sel: Dictionary = LcdScreen.GAME_CATALOG[lcd.game_select_index]
				if bool(sel.get("available", false)):
					lcd.game_select_open = false
					_switch_to_game(str(sel["id"]))
					GameState.sfx.play_start()
					GameState.vibrate(20)
					lcd.queue_redraw()
				else:
					GameState.sfx.play_lock()
			"b", "reset":
				lcd.game_select_open = false
				GameState.sfx.play_btn()
				lcd.queue_redraw()
			"options":
				lcd.game_select_open = false
				shell.clear_all_pressed()
				GameState.sfx.play_btn()
				options_overlay.open("hub")
		return

	# Wspolne przyciski systemowe
	if action == "sound":
		GameState.sound_enabled = not GameState.sound_enabled
		GameState.save_settings()
		GameState.settings_changed.emit()
		if GameState.sound_enabled:
			GameState.sfx.play_btn()
		GameState.vibrate(16, 0.55)
		return
	if action == "options":
		_pause_active_game()
		shell.clear_all_pressed()
		GameState.sfx.play_btn()
		GameState.vibrate(16, 0.55)
		options_overlay.open("hub")
		return

	# Routing do aktywnej gry (Snake lub Tetris)
	if _is_snake():
		match action:
			"left": snake_engine.action_left()
			"right": snake_engine.action_right()
			"up": snake_engine.action_up()
			"down": snake_engine.action_down()
			"a", "b":
				if snake_engine.state == SnakeEngine.State.PLAYING:
					snake_engine.set_turbo(true)
					GameState.vibrate(14, 0.45)
				else:
					snake_engine.action_primary_tap()
			"start": snake_engine.toggle_pause_or_start()
			"reset": snake_engine.reset_to_menu()
	else:
		match action:
			"left": engine.action_left()
			"right": engine.action_right()
			"down": engine.action_down()
			"up": engine.action_up()
			"a": engine.action_rotate(1)
			"b": engine.action_rotate(-1)
			"start": engine.toggle_pause_or_start()
			"reset": engine.reset_to_menu()


func _on_console_button_released(action: String) -> void:
	if _is_snake() and (action == "a" or action == "b"):
		snake_engine.set_turbo(false)


func _process(delta: float) -> void:
	if options_overlay.visible or _key_held_dir.is_empty():
		return
	if _is_snake():
		return
	_key_das_timer += delta
	var rate := ConsoleShell.DAS_REPEAT_DOWN if _key_held_dir == "down" else ConsoleShell.DAS_REPEAT_LR
	if not _key_das_repeating:
		if _key_das_timer >= ConsoleShell.DAS_DELAY:
			_key_das_timer -= ConsoleShell.DAS_DELAY
			_key_das_repeating = true
			_on_console_button(_key_held_dir)
	else:
		if _key_das_timer >= rate:
			_key_das_timer -= rate
			_on_console_button(_key_held_dir)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var k: InputEventKey = event
	if k.echo:
		return

	if k.pressed:
		if lcd != null and lcd.boot_active:
			lcd.skip_boot()
			return
		if k.keycode == KEY_ESCAPE:
			if options_overlay.visible:
				options_overlay.handle_back()
			else:
				_on_console_button("options")
			return
		if options_overlay.visible:
			return
		match k.keycode:
			KEY_LEFT, KEY_A:
				_start_key_dir("left")
			KEY_RIGHT, KEY_D:
				_start_key_dir("right")
			KEY_DOWN, KEY_S:
				_start_key_dir("down")
			KEY_UP, KEY_W:
				_on_console_button("up")
			KEY_SPACE:
				if _is_snake():
					_on_console_button("a")
				elif engine.state == TetrisEngine.State.PLAYING:
					engine.action_hard_drop()
				else:
					_on_console_button("start")
			KEY_X, KEY_E:
				_on_console_button("a")
			KEY_Z, KEY_Q:
				_on_console_button("b")
			KEY_ENTER, KEY_P:
				_on_console_button("start")
			KEY_R:
				_on_console_button("reset")
			KEY_M:
				_on_console_button("sound")
			KEY_G:
				_on_console_button("game")
	else:
		match k.keycode:
			KEY_LEFT, KEY_A:
				if _key_held_dir == "left":
					_key_held_dir = ""
			KEY_RIGHT, KEY_D:
				if _key_held_dir == "right":
					_key_held_dir = ""
			KEY_DOWN, KEY_S:
				if _key_held_dir == "down":
					_key_held_dir = ""
			KEY_SPACE, KEY_X, KEY_E, KEY_Z, KEY_Q:
				if _is_snake():
					snake_engine.set_turbo(false)


func _start_key_dir(dir: String) -> void:
	_key_held_dir = dir
	_key_das_timer = 0.0
	_key_das_repeating = false
	_on_console_button(dir)
