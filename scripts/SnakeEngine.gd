# RetroLCD - Copyright (C) 2026 Jarek Porombka (GNU GPLv3)
# If you use or enjoy this source code, feel free to buy me a coffee! :)
# https://ko-fi.com/jarekporombka | https://paypal.me/jarekporombka

class_name SnakeEngine
extends Node

## Silnik klasycznego Snake'a 10x20 dla RetroLCD (Gra B).
## Obsluguje: przelaczane sciany (twarde vs przechodzenie), Turbo Boost (przytrzymanie A/B),
## poziomy 1..10 (1 = pusta arena, 2..10 = klasyczne przeszkody), tryb Normal/Konstant,
## Auto-Save oraz klasyczna kurtyne RESET/GAME OVER.

signal state_changed

const COLS: int = 10
const ROWS: int = 20

enum State {
	MENU,
	PLAYING,
	PAUSED,
	GAMEOVER_ANIM,
	GAMEOVER_DONE,
	RESET_ANIM,
}

# Czas 1 kroku weza (sekundy) dla predkosci 1..10
const SPEED_INTERVALS: Array[float] = [
	0.34, # speed 1
	0.30, # speed 2
	0.26, # speed 3
	0.22, # speed 4
	0.19, # speed 5
	0.16, # speed 6
	0.135, # speed 7
	0.115, # speed 8
	0.095, # speed 9
	0.078, # speed 10
]

const APPLES_PER_SPEED_UP: int = 5

var state: State = State.MENU
var board: Array = []          # ROWS x COLS (0 = off, 1 = on) — przeszkody lub kurtyna
var obstacles: Array = []      # ROWS x COLS (0/1) — stale przeszkody na arenie

var snake: Array[Vector2i] = [] # [0] = glowa
var dir: Vector2i = Vector2i(0, -1)
var _dir_queue: Array[Vector2i] = []
var food: Vector2i = Vector2i(5, 5)
var turbo_active: bool = false

var score: int = 0
var apples_eaten: int = 0
var speed: int = 1
var level: int = 1
var session_mode: String = GameState.MODE_NORMAL
var new_record: bool = false

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _step_timer: float = 0.0
var _food_blink_timer: float = 0.0
var _food_blink_on: bool = true

var _gameover_row: int = ROWS - 1
var _gameover_phase: int = 0
var _gameover_timer: float = 0.0

var _reset_row: int = ROWS - 1
var _reset_phase: int = 0
var _reset_timer: float = 0.0


func _ready() -> void:
	_rng.randomize()
	speed = GameState.start_speed
	level = GameState.start_level
	_init_empty_grids()
	if not restore_saved_session():
		_setup_menu_demo()


func _init_empty_grids() -> void:
	board.clear()
	obstacles.clear()
	for _r in range(ROWS):
		var b_row: Array[int] = []
		b_row.resize(COLS)
		b_row.fill(0)
		board.append(b_row)
		var o_row: Array[int] = []
		o_row.resize(COLS)
		o_row.fill(0)
		obstacles.append(o_row)


func _setup_menu_demo() -> void:
	_init_empty_grids()
	snake = [
		Vector2i(5, 13), Vector2i(5, 14), Vector2i(5, 15),
		Vector2i(4, 15), Vector2i(3, 15), Vector2i(3, 16), Vector2i(3, 17),
	]
	food = Vector2i(6, 11)
	dir = Vector2i(0, -1)
	_dir_queue.clear()
	turbo_active = false


func _build_obstacles_for_level(lvl: int) -> void:
	# Level 1 = czysta arena; Level 2..10 = symetryczne klasyczne przeszkody
	var count := clampi(lvl - 1, 0, 9)
	if count <= 0:
		return
	var presets: Array = [
		# 1: dwie krótkie belki po bokach
		[Vector2i(2, 6), Vector2i(2, 7), Vector2i(7, 12), Vector2i(7, 13)],
		# 2: cztery narożniki wewnętrzne
		[Vector2i(2, 4), Vector2i(7, 4), Vector2i(2, 15), Vector2i(7, 15)],
		# 3: poziome ścianki
		[Vector2i(3, 5), Vector2i(4, 5), Vector2i(5, 5), Vector2i(6, 5), Vector2i(3, 14), Vector2i(4, 14), Vector2i(5, 14), Vector2i(6, 14)],
	]
	# Bazowy wzor z presets + ewentualne dodatkowe losowe klocki z dala od srodka startowego
	var base_pts: Array = presets[(count - 1) % presets.size()]
	for pt: Vector2i in base_pts:
		obstacles[pt.y][pt.x] = 1
	var extra := maxi(0, (count - 3) * 2)
	var tries := 0
	while extra > 0 and tries < 80:
		tries += 1
		var rx := _rng.randi_range(1, COLS - 2)
		var ry := _rng.randi_range(2, ROWS - 3)
		# Zostaw bezpieczny pas startowy po srodku (x=4..5, y=9..15)
		if rx >= 3 and rx <= 6 and ry >= 8 and ry <= 16:
			continue
		if obstacles[ry][rx] == 0:
			obstacles[ry][rx] = 1
			extra -= 1


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)

	# Miganie jedzenia na LCD (w MENU i podczas gry)
	if state == State.MENU or state == State.PLAYING:
		_food_blink_timer += dt
		if _food_blink_timer >= 0.22:
			_food_blink_timer = 0.0
			_food_blink_on = not _food_blink_on
			state_changed.emit()

	match state:
		State.PLAYING:
			_step_timer += dt
			var interval := get_step_interval()
			if _step_timer >= interval:
				_step_timer -= interval
				_step_snake()

		State.GAMEOVER_ANIM:
			_gameover_timer += dt
			if _gameover_timer >= 0.030:
				_gameover_timer = 0.0
				if _gameover_phase == 0:
					for c in range(COLS):
						board[_gameover_row][c] = 1
					_gameover_row -= 1
					if _gameover_row < 0:
						_gameover_phase = 1
						_gameover_row = 0
				else:
					for c in range(COLS):
						board[_gameover_row][c] = 0
					_gameover_row += 1
					if _gameover_row >= ROWS:
						state = State.GAMEOVER_DONE
				state_changed.emit()

		State.RESET_ANIM:
			_reset_timer += dt
			if _reset_timer >= 0.022:
				_reset_timer = 0.0
				if _reset_phase == 0:
					for c in range(COLS):
						board[_reset_row][c] = 1
					_reset_row -= 1
					if _reset_row < 0:
						_reset_phase = 1
						_reset_row = 0
				else:
					for c in range(COLS):
						board[_reset_row][c] = 0
					_reset_row += 1
					if _reset_row >= ROWS:
						state = State.MENU
						_setup_menu_demo()
				state_changed.emit()


func get_step_interval() -> float:
	var idx := clampi(speed - 1, 0, SPEED_INTERVALS.size() - 1)
	var base := SPEED_INTERVALS[idx]
	return maxf(0.052, base * 0.48) if turbo_active else base


func get_speed_up_percent() -> int:
	if session_mode == GameState.MODE_CHILL:
		return -1
	if speed >= 10:
		return 100
	return (apples_eaten % APPLES_PER_SPEED_UP) * 20


func get_display_hi_score() -> int:
	var mode_to_check := session_mode if state != State.MENU else GameState.speed_mode
	var stored := GameState.get_top_score(mode_to_check, GameState.GAME_SNAKE)
	return maxi(stored, score if state != State.MENU else 0)


func is_food_visible() -> bool:
	return _food_blink_on


func start_new_game() -> void:
	session_mode = GameState.MODE_CHILL if GameState.speed_mode == GameState.MODE_CHILL else GameState.MODE_RETROLCD
	speed = clampi(GameState.start_speed, 1, 10)
	level = GameState.start_level
	score = 0
	apples_eaten = 0
	new_record = false
	turbo_active = false
	_step_timer = 0.0
	_dir_queue.clear()
	_init_empty_grids()
	_build_obstacles_for_level(level)

	# Startuj po srodku areny, skierowany w gore
	snake = [Vector2i(5, 11), Vector2i(5, 12), Vector2i(5, 13), Vector2i(5, 14)]
	dir = Vector2i(0, -1)
	_spawn_food()
	state = State.PLAYING
	save_current_session()
	GameState.sfx.play_start()
	GameState.vibrate(22)
	state_changed.emit()


func reset_to_menu() -> void:
	if state == State.RESET_ANIM:
		return
	speed = GameState.start_speed
	level = GameState.start_level
	score = 0
	apples_eaten = 0
	new_record = false
	turbo_active = false
	_dir_queue.clear()
	GameState.clear_session(GameState.GAME_SNAKE)
	state = State.RESET_ANIM
	_reset_phase = 0
	_reset_row = ROWS - 1
	_reset_timer = 0.0
	GameState.sfx.play_start()
	GameState.vibrate(24, 0.70)
	state_changed.emit()


func toggle_pause_or_start() -> void:
	match state:
		State.MENU, State.GAMEOVER_DONE:
			start_new_game()
		State.PLAYING:
			state = State.PAUSED
			turbo_active = false
			save_current_session()
			GameState.sfx.play_pause()
			GameState.vibrate(14)
			state_changed.emit()
		State.PAUSED:
			state = State.PLAYING
			GameState.sfx.play_pause()
			GameState.vibrate(14)
			state_changed.emit()


func pause_if_playing() -> void:
	if state == State.PLAYING:
		state = State.PAUSED
		turbo_active = false
		save_current_session()
		state_changed.emit()


func set_turbo(active: bool) -> void:
	if state != State.PLAYING:
		turbo_active = false
		return
	turbo_active = active


func _spawn_food() -> void:
	var free_cells: Array[Vector2i] = []
	for r in range(ROWS):
		for c in range(COLS):
			if obstacles[r][c] != 0:
				continue
			var p := Vector2i(c, r)
			if p in snake:
				continue
			free_cells.append(p)
	if free_cells.is_empty():
		# Plansza pelna — wygrana!
		_trigger_game_over()
		return
	food = free_cells[_rng.randi_range(0, free_cells.size() - 1)]
	_food_blink_on = true
	_food_blink_timer = 0.0


func _step_snake() -> void:
	if not _dir_queue.is_empty():
		dir = _dir_queue.pop_front()

	var next_head := snake[0] + dir

	# Sciany: twarde (kolizja) lub przechodzenie (wrap-around)
	if next_head.x < 0 or next_head.x >= COLS or next_head.y < 0 or next_head.y >= ROWS:
		if GameState.snake_walls_solid:
			_trigger_game_over()
			return
		next_head.x = (next_head.x + COLS) % COLS
		next_head.y = (next_head.y + ROWS) % ROWS

	# Kolizja z przeszkoda
	if obstacles[next_head.y][next_head.x] != 0:
		_trigger_game_over()
		return

	var will_eat := (next_head == food)
	# Kolizja z wlasnym cialem (ogon sie przesuwa, jesli nie jemy)
	var check_len := snake.size() if will_eat else (snake.size() - 1)
	for i in range(check_len):
		if snake[i] == next_head:
			_trigger_game_over()
			return

	snake.push_front(next_head)
	if will_eat:
		apples_eaten += 1
		score += 100 + (speed - 1) * 15
		GameState.sfx.play_clear(1)
		GameState.vibrate(28, 0.70)
		if session_mode == GameState.MODE_NORMAL and (apples_eaten % APPLES_PER_SPEED_UP == 0) and speed < 10:
			speed += 1
			GameState.sfx.play_level_up()
		_spawn_food()
		save_current_session()
	else:
		snake.pop_back()
		if turbo_active:
			GameState.sfx.play_soft_drop()

	state_changed.emit()


func _trigger_game_over() -> void:
	turbo_active = false
	GameState.clear_session(GameState.GAME_SNAKE)
	new_record = GameState.record_score(score, apples_eaten, level, speed, session_mode, GameState.GAME_SNAKE)
	state = State.GAMEOVER_ANIM
	_gameover_phase = 0
	_gameover_row = ROWS - 1
	_gameover_timer = 0.0
	GameState.sfx.play_gameover()
	GameState.vibrate(65, 0.85)
	state_changed.emit()


func _queue_direction(new_dir: Vector2i) -> void:
	var last_dir: Vector2i = _dir_queue.back() if not _dir_queue.is_empty() else dir
	# Nie pozwalaj zawrocic o 180 stopni ani dublowac tego samego kierunku
	if new_dir == last_dir or new_dir == -last_dir:
		return
	if _dir_queue.size() < 2:
		_dir_queue.append(new_dir)
		GameState.sfx.play_move()
		GameState.vibrate(14, 0.50)


# =============================================================================
# AKCJE STEROWANIA
# =============================================================================

func action_left() -> void:
	if state == State.MENU:
		GameState.start_speed = 10 if GameState.start_speed <= 1 else GameState.start_speed - 1
		speed = GameState.start_speed
		GameState.save_settings()
		GameState.sfx.play_btn()
		GameState.vibrate(16, 0.55)
		state_changed.emit()
		return
	if state == State.PLAYING:
		_queue_direction(Vector2i(-1, 0))


func action_right() -> void:
	if state == State.MENU:
		GameState.start_speed = 1 if GameState.start_speed >= 10 else GameState.start_speed + 1
		speed = GameState.start_speed
		GameState.save_settings()
		GameState.sfx.play_btn()
		GameState.vibrate(16, 0.55)
		state_changed.emit()
		return
	if state == State.PLAYING:
		_queue_direction(Vector2i(1, 0))


func action_up() -> void:
	if state == State.MENU:
		GameState.start_level = 1 if GameState.start_level >= 10 else GameState.start_level + 1
		level = GameState.start_level
		GameState.save_settings()
		GameState.sfx.play_btn()
		GameState.vibrate(16, 0.55)
		state_changed.emit()
		return
	if state == State.PLAYING:
		_queue_direction(Vector2i(0, -1))


func action_down() -> void:
	if state == State.MENU:
		GameState.start_level = 10 if GameState.start_level <= 1 else GameState.start_level - 1
		level = GameState.start_level
		GameState.save_settings()
		GameState.sfx.play_btn()
		GameState.vibrate(16, 0.55)
		state_changed.emit()
		return
	if state == State.PLAYING:
		_queue_direction(Vector2i(0, 1))


func action_primary_tap() -> void:
	if state == State.MENU or state == State.GAMEOVER_DONE:
		start_new_game()


# =============================================================================
# AUTO-SAVE / RESUME
# =============================================================================

func save_current_session() -> void:
	if state != State.PLAYING and state != State.PAUSED:
		return
	var snake_ser: Array = []
	for pt in snake:
		snake_ser.append([pt.x, pt.y])
	GameState.save_session({
		"obstacles": obstacles,
		"snake": snake_ser,
		"dir_x": dir.x,
		"dir_y": dir.y,
		"food_x": food.x,
		"food_y": food.y,
		"score": score,
		"apples_eaten": apples_eaten,
		"speed": speed,
		"level": level,
		"session_mode": session_mode,
	}, GameState.GAME_SNAKE)


func restore_saved_session() -> bool:
	var d := GameState.load_session(GameState.GAME_SNAKE)
	if d.is_empty() or not d.has("snake"):
		return false
	var saved_snake = d["snake"]
	if not (saved_snake is Array) or saved_snake.is_empty():
		return false
	_init_empty_grids()
	var saved_obs = d.get("obstacles", [])
	if saved_obs is Array and saved_obs.size() == ROWS:
		for r in range(ROWS):
			var row = saved_obs[r]
			if row is Array and row.size() == COLS:
				for c in range(COLS):
					obstacles[r][c] = 1 if int(row[c]) != 0 else 0
	snake.clear()
	for pair in saved_snake:
		if pair is Array and pair.size() >= 2:
			snake.append(Vector2i(int(pair[0]), int(pair[1])))
	if snake.is_empty():
		return false
	dir = Vector2i(int(d.get("dir_x", 0)), int(d.get("dir_y", -1)))
	food = Vector2i(clampi(int(d.get("food_x", 5)), 0, COLS - 1), clampi(int(d.get("food_y", 5)), 0, ROWS - 1))
	score = maxi(0, int(d.get("score", 0)))
	apples_eaten = maxi(0, int(d.get("apples_eaten", 0)))
	speed = clampi(int(d.get("speed", GameState.start_speed)), 1, 10)
	level = clampi(int(d.get("level", GameState.start_level)), 1, 10)
	var sm := str(d.get("session_mode", GameState.MODE_NORMAL))
	session_mode = sm if (sm == GameState.MODE_NORMAL or sm == GameState.MODE_CHILL) else GameState.MODE_NORMAL
	new_record = false
	turbo_active = false
	state = State.PAUSED
	state_changed.emit()
	return true
