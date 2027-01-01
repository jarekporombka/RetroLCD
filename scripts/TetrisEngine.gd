# RetroLCD - Copyright (C) 2026 Jarek Porombka (GNU GPLv3)
# If you use or enjoy this source code, feel free to buy me a coffee! :)
# https://ko-fi.com/jarekporombka | https://paypal.me/jarekporombka

class_name TetrisEngine
extends Node

## Silnik klasycznego Tetrisa 10x20 dla RetroLCD.
## Obsluguje: 7-Bag oraz Classic Random, tryb Normal (przyspieszajacy) oraz Chill (stale tempo),
## handicap poziomow 0..9, Quick Down (Hard Drop), animacje blyskania linii oraz kurtyny Game Over.

signal state_changed

const COLS: int = 10
const ROWS: int = 20

enum State {
	MENU,
	PLAYING,
	PAUSED,
	LINE_CLEAR,
	GAMEOVER_ANIM,
	GAMEOVER_DONE,
	RESET_ANIM,
}

# 7 klasycznych tetromino (I, O, T, S, Z, J, L) - kazde w 4 rotacjach jako tablica Vector2i
const SHAPES: Array = [
	# 0: I
	[
		[Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1)],
		[Vector2i(2, 0), Vector2i(2, 1), Vector2i(2, 2), Vector2i(2, 3)],
		[Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2)],
		[Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, 2), Vector2i(1, 3)],
	],
	# 1: O
	[
		[Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 1), Vector2i(2, 1)],
		[Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 1), Vector2i(2, 1)],
		[Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 1), Vector2i(2, 1)],
		[Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 1), Vector2i(2, 1)],
	],
	# 2: T
	[
		[Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)],
		[Vector2i(1, 0), Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2)],
		[Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2)],
		[Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, 2)],
	],
	# 3: S
	[
		[Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1)],
		[Vector2i(1, 0), Vector2i(1, 1), Vector2i(2, 1), Vector2i(2, 2)],
		[Vector2i(1, 1), Vector2i(2, 1), Vector2i(0, 2), Vector2i(1, 2)],
		[Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, 2)],
	],
	# 4: Z
	[
		[Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(2, 1)],
		[Vector2i(2, 0), Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2)],
		[Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, 2), Vector2i(2, 2)],
		[Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 2)],
	],
	# 5: J
	[
		[Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)],
		[Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 1), Vector2i(1, 2)],
		[Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(2, 2)],
		[Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 2), Vector2i(1, 2)],
	],
	# 6: L
	[
		[Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)],
		[Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, 2), Vector2i(2, 2)],
		[Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(0, 2)],
		[Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, 2)],
	],
]

# Czas opadania (sekundy na 1 wiersz) dla predkosci 1..20 (oryginalna krzywa Tetris / LCD)
const MAX_SPEED: int = 20
const SPEED_INTERVALS: Array[float] = [
	0.80, 0.72, 0.64, 0.57, 0.50,
	0.44, 0.38, 0.33, 0.28, 0.24,
	0.20, 0.17, 0.14, 0.12, 0.10,
	0.085, 0.072, 0.060, 0.050, 0.042,
]

const LOCK_DELAY_SEC: float = 0.35
const MAX_LOCK_RESETS: int = 12
const LINES_PER_SPEED_UP: int = 10

var state: State = State.MENU
var board: Array = [] # ROWS x COLS (0 = off, 1 = on)

var current_piece: int = 2
var current_rot: int = 0
var current_pos: Vector2i = Vector2i(3, 0)
var next_piece: int = 5

var score: int = 0
var lines_cleared: int = 0
var speed: int = 1
var initial_speed: int = 1
var level: int = 1
var session_mode: String = GameState.MODE_RETROLCD
var retrolcd_progress: int = 0 # 0..99% dla trybu Standard RetroLCD
var gb_next_lines_threshold: int = 10 # Progi linii dla trybu Game Boy / NES
var new_record: bool = false

var _bag: Array[int] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _fall_timer: float = 0.0
var _lock_timer: float = 0.0
var _is_grounded: bool = false
var _lock_resets: int = 0
var _clearing_rows: Array[int] = []
var _clear_timer: float = 0.0
var _clear_blink_on: bool = true

var _gameover_row: int = ROWS - 1
var _gameover_phase: int = 0 # 0 = fill up, 1 = wipe down
var _gameover_timer: float = 0.0

var _reset_row: int = ROWS - 1
var _reset_phase: int = 0 # 0 = fill up, 1 = wipe down
var _reset_timer: float = 0.0

var _menu_anim_timer: float = 0.0
var _menu_piece_y: int = 11


func _ready() -> void:
	_rng.randomize()
	speed = GameState.start_speed
	level = GameState.start_level
	_init_empty_board()
	if not restore_saved_session():
		_setup_menu_demo_board()


func save_current_session() -> void:
	if state != State.PLAYING and state != State.PAUSED and state != State.LINE_CLEAR:
		return
	GameState.save_session({
		"board": board,
		"current_piece": current_piece,
		"current_rot": current_rot,
		"pos_x": current_pos.x,
		"pos_y": current_pos.y,
		"next_piece": next_piece,
		"bag": _bag,
		"score": score,
		"lines_cleared": lines_cleared,
		"speed": speed,
		"initial_speed": initial_speed,
		"level": level,
		"session_mode": session_mode,
		"retrolcd_progress": retrolcd_progress,
		"gb_next_lines_threshold": gb_next_lines_threshold,
	})


func restore_saved_session() -> bool:
	var d := GameState.load_session()
	if d.is_empty() or not d.has("board"):
		return false
	var saved_board = d["board"]
	if not (saved_board is Array) or saved_board.size() != ROWS:
		return false
	board.clear()
	for r in range(ROWS):
		var src_row = saved_board[r]
		if not (src_row is Array) or src_row.size() != COLS:
			_init_empty_board()
			return false
		var row: Array[int] = []
		row.resize(COLS)
		for c in range(COLS):
			row[c] = 1 if int(src_row[c]) != 0 else 0
		board.append(row)

	current_piece = clampi(int(d.get("current_piece", 2)), 0, SHAPES.size() - 1)
	current_rot = int(d.get("current_rot", 0)) % 4
	current_pos = Vector2i(int(d.get("pos_x", 3)), int(d.get("pos_y", 0)))
	next_piece = clampi(int(d.get("next_piece", 5)), 0, SHAPES.size() - 1)
	_bag.clear()
	var saved_bag = d.get("bag", [])
	if saved_bag is Array:
		for item in saved_bag:
			_bag.append(clampi(int(item), 0, SHAPES.size() - 1))
	score = maxi(0, int(d.get("score", 0)))
	lines_cleared = maxi(0, int(d.get("lines_cleared", 0)))
	speed = clampi(int(d.get("speed", GameState.start_speed)), 1, MAX_SPEED)
	initial_speed = clampi(int(d.get("initial_speed", speed)), 1, MAX_SPEED)
	level = clampi(int(d.get("level", GameState.start_level)), 1, 10)
	var sm := str(d.get("session_mode", GameState.MODE_RETROLCD))
	if sm == "normal":
		sm = GameState.MODE_RETROLCD
	session_mode = sm if (sm in [GameState.MODE_RETROLCD, GameState.MODE_GAMEBOY, GameState.MODE_CHILL]) else GameState.MODE_RETROLCD
	retrolcd_progress = clampi(int(d.get("retrolcd_progress", 0)), 0, 99)
	gb_next_lines_threshold = maxi(10, int(d.get("gb_next_lines_threshold", _compute_gb_first_threshold(initial_speed))))
	new_record = false
	_clearing_rows.clear()
	# Wznow w stanie PAUSED, zeby gracz zobaczyl plansze i sam kliknal START!
	state = State.PAUSED
	state_changed.emit()
	return true


func _init_empty_board() -> void:
	board.clear()
	for _r in range(ROWS):
		var row: Array[int] = []
		row.resize(COLS)
		row.fill(0)
		board.append(row)


func _setup_menu_demo_board() -> void:
	_init_empty_board()
	# Klasyczny wzor "welcome" u dolu ekranu jak na starych konsolkach Brick Game
	var pattern: Array[String] = [
		"1110000011",
		"1111000111",
		"1111101111",
		"1111111011",
		"1101111111",
	]
	var start_r := ROWS - pattern.size()
	for i in range(pattern.size()):
		for c in range(COLS):
			board[start_r + i][c] = 1 if pattern[i][c] == "1" else 0
	current_piece = 2 # T
	current_rot = 2
	current_pos = Vector2i(3, 10)
	next_piece = 5 # J
	_menu_piece_y = 10


func _process(delta: float) -> void:
	# Ogranicz delta przy ewentualnym skoku klatki, zeby nic nie przeskakiwalo
	var dt := minf(delta, 0.05)
	match state:
		State.MENU:
			_menu_anim_timer += dt
			if _menu_anim_timer >= 0.75:
				_menu_anim_timer = 0.0
				_menu_piece_y = 10 if _menu_piece_y == 11 else 11
				current_pos = Vector2i(3, _menu_piece_y)
				state_changed.emit()

		State.PLAYING:
			# Obsluga Lock Delay (0.35s po dotknieciu dna, niezbedne na predkosciach 15-20!)
			if _is_grounded:
				if _can_place(current_piece, current_rot, current_pos + Vector2i(0, 1)):
					_is_grounded = false
					_lock_timer = 0.0
				else:
					_lock_timer += dt
					if _lock_timer >= LOCK_DELAY_SEC:
						_lock_piece()
						return
			else:
				_fall_timer += dt
				var interval := get_fall_interval()
				while _fall_timer >= interval and state == State.PLAYING and not _is_grounded:
					_fall_timer -= interval
					if _can_place(current_piece, current_rot, current_pos + Vector2i(0, 1)):
						current_pos.y += 1
						state_changed.emit()
						# Sprawdz czy wlasnie dotknal dna -> uruchom Lock Delay
						if not _can_place(current_piece, current_rot, current_pos + Vector2i(0, 1)):
							_is_grounded = true
							_lock_timer = 0.0
					else:
						_is_grounded = true
						_lock_timer = 0.0

		State.LINE_CLEAR:
			# Klasyczne, wyrazne miganie usuwanych linii (~0.80s, 4 pelne migniecia jak w oryginale!)
			_clear_timer += dt
			var prev_blink := _clear_blink_on
			_clear_blink_on = int(_clear_timer / 0.10) % 2 == 0
			if _clear_blink_on != prev_blink:
				state_changed.emit()
			if _clear_timer >= 0.78:
				_finish_line_clear()

		State.GAMEOVER_ANIM:
			_gameover_timer += dt
			if _gameover_timer >= 0.032:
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
			# Klasyczna kurtyna LCD przy RESET: wypelnienie od dolu do gory, potem wyczyszczenie z gory na dol!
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
						_setup_menu_demo_board()
				state_changed.emit()


func get_drop_interval(speed_level: int) -> float:
	var idx := clampi(speed_level - 1, 0, SPEED_INTERVALS.size() - 1)
	return SPEED_INTERVALS[idx]


func get_fall_interval() -> float:
	return get_drop_interval(speed)


func _compute_gb_first_threshold(start_spd: int) -> int:
	# Klasyczny prog startowy NES / Game Boy (initial level):
	# min(poziom * 10 + 10, max(100, poziom * 10 - 50)) dla 0-based level = start_spd - 1
	var lvl0 := maxi(0, start_spd - 1)
	return mini(lvl0 * 10 + 10, maxi(100, lvl0 * 10 - 50))


func get_speed_up_percent() -> int:
	if session_mode == GameState.MODE_CHILL:
		return -1
	if speed >= MAX_SPEED:
		return 100
	if session_mode == GameState.MODE_GAMEBOY:
		# Procent do najblizszego progu linii w trybie Game Boy / NES
		var prev_th := 0 if speed == initial_speed else (gb_next_lines_threshold - LINES_PER_SPEED_UP)
		var span := maxi(1, gb_next_lines_threshold - prev_th)
		var done := clampi(lines_cleared - prev_th, 0, span)
		return int(floor(float(done) * 100.0 / float(span)))
	# Tryb Standard RetroLCD (pasek 0%..99%)
	return clampi(retrolcd_progress, 0, 99)


func get_display_hi_score() -> int:
	var mode_to_check := session_mode if state != State.MENU else GameState.speed_mode
	var stored := GameState.get_top_score(mode_to_check)
	return maxi(stored, score if state != State.MENU else 0)


func start_new_game() -> void:
	session_mode = GameState.speed_mode
	speed = clampi(GameState.start_speed, 1, MAX_SPEED)
	initial_speed = speed
	level = GameState.start_level
	score = 0
	lines_cleared = 0
	retrolcd_progress = 0
	gb_next_lines_threshold = _compute_gb_first_threshold(initial_speed)
	new_record = false
	_bag.clear()
	_fall_timer = 0.0
	_lock_timer = 0.0
	_is_grounded = false
	_lock_resets = 0
	_clearing_rows.clear()
	_init_empty_board()

	# Handicap startowy: LEVEL 1 = pusta plansza (0 wierszy), LEVEL 2..10 = 1..9 dolnych wierszy
	var handicap_rows := clampi(level - 1, 0, 9)
	if handicap_rows > 0:
		for r in range(ROWS - handicap_rows, ROWS):
			var filled := 0
			for c in range(COLS):
				var bit := 1 if _rng.randf() < 0.52 else 0
				board[r][c] = bit
				filled += bit
			# Upewnij sie ze wiersz nie jest pelny ani pusty
			if filled >= COLS - 1:
				board[r][_rng.randi_range(0, COLS - 1)] = 0
				board[r][_rng.randi_range(0, COLS - 1)] = 0
			elif filled == 0:
				board[r][_rng.randi_range(0, COLS - 1)] = 1

	next_piece = _draw_next_piece_id()
	_spawn_piece()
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
	lines_cleared = 0
	new_record = false
	_clearing_rows.clear()
	GameState.clear_session()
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
		save_current_session()
		state_changed.emit()


func _draw_next_piece_id() -> int:
	if GameState.piece_algo == GameState.ALGO_RANDOM:
		return _rng.randi_range(0, SHAPES.size() - 1)
	# Oficjalny algorytm 7-Bag
	if _bag.is_empty():
		_bag = [0, 1, 2, 3, 4, 5, 6]
		for i in range(_bag.size() - 1, 0, -1):
			var j := _rng.randi_range(0, i)
			var tmp := _bag[i]
			_bag[i] = _bag[j]
			_bag[j] = tmp
	return _bag.pop_back()


func _spawn_piece() -> void:
	current_piece = next_piece
	next_piece = _draw_next_piece_id()
	current_rot = 0
	current_pos = Vector2i(3, 0)
	_fall_timer = 0.0
	_lock_timer = 0.0
	_is_grounded = false
	_lock_resets = 0

	# Jesli klocek koliduje od razu, sprobuj 1 wiersz wyzej (dla I-klocka)
	if not _can_place(current_piece, current_rot, current_pos):
		if _can_place(current_piece, current_rot, current_pos + Vector2i(0, -1)):
			current_pos.y -= 1
		else:
			_trigger_game_over()


func _trigger_game_over() -> void:
	GameState.clear_session()
	new_record = GameState.record_score(score, lines_cleared, level, speed, session_mode)
	state = State.GAMEOVER_ANIM
	_gameover_phase = 0
	_gameover_row = ROWS - 1
	_gameover_timer = 0.0
	GameState.sfx.play_gameover()
	GameState.vibrate(65)
	state_changed.emit()


func get_piece_cells(piece_id: int, rot: int, pos: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var shape_rots: Array = SHAPES[piece_id]
	var offsets: Array = shape_rots[rot % 4]
	for off in offsets:
		cells.append(pos + off)
	return cells


func get_current_cells() -> Array[Vector2i]:
	return get_piece_cells(current_piece, current_rot, current_pos)


func get_ghost_cells() -> Array[Vector2i]:
	if state != State.PLAYING:
		return []
	var ghost_pos := current_pos
	while _can_place(current_piece, current_rot, ghost_pos + Vector2i(0, 1)):
		ghost_pos.y += 1
	return get_piece_cells(current_piece, current_rot, ghost_pos)


func get_next_piece_cells() -> Array[Vector2i]:
	var shape_rots: Array = SHAPES[next_piece]
	var out: Array[Vector2i] = []
	for off in shape_rots[0]:
		out.append(off)
	return out


func _can_place(piece_id: int, rot: int, pos: Vector2i) -> bool:
	var cells := get_piece_cells(piece_id, rot, pos)
	for c in cells:
		if c.x < 0 or c.x >= COLS or c.y >= ROWS:
			return false
		if c.y >= 0 and board[c.y][c.x] != 0:
			return false
	return true


func _step_down(from_player: bool) -> bool:
	if _can_place(current_piece, current_rot, current_pos + Vector2i(0, 1)):
		current_pos.y += 1
		_is_grounded = not _can_place(current_piece, current_rot, current_pos + Vector2i(0, 1))
		if _is_grounded:
			_lock_timer = 0.0
		if from_player:
			score += 1
			GameState.sfx.play_soft_drop()
			GameState.vibrate(14, 0.45)
		state_changed.emit()
		return true
	else:
		if from_player:
			# Gracz dociska w dol na dnie -> przyspiesz lock
			_lock_piece()
		else:
			_is_grounded = true
		return false


func _reset_lock_delay_if_grounded() -> void:
	if _is_grounded and _lock_resets < MAX_LOCK_RESETS:
		_lock_timer = 0.0
		_lock_resets += 1


func _add_retrolcd_speedup(delta_pct: int) -> void:
	if session_mode != GameState.MODE_RETROLCD or speed >= MAX_SPEED:
		return
	retrolcd_progress += delta_pct
	while retrolcd_progress >= 100 and speed < MAX_SPEED:
		retrolcd_progress -= 100
		speed += 1
		GameState.sfx.play_level_up()


func _lock_piece() -> void:
	var cells := get_current_cells()
	for c in cells:
		if c.y >= 0 and c.y < ROWS and c.x >= 0 and c.x < COLS:
			board[c.y][c.x] = 1

	# Sprawdz pelne wiersze
	_clearing_rows.clear()
	for r in range(ROWS):
		var full := true
		for c in range(COLS):
			if board[r][c] == 0:
				full = false
				break
		if full:
			_clearing_rows.append(r)

	if not _clearing_rows.is_empty():
		state = State.LINE_CLEAR
		_clear_timer = 0.0
		_clear_blink_on = true
		GameState.sfx.play_clear(_clearing_rows.size())
		GameState.vibrate(55 if _clearing_rows.size() >= 4 else 36)
		state_changed.emit()
	else:
		_add_retrolcd_speedup(2)
		GameState.sfx.play_lock()
		_spawn_piece()
		save_current_session()
		state_changed.emit()


func _finish_line_clear() -> void:
	var count := _clearing_rows.size()
	# Usun pelne wiersze i wstaw puste u gory
	_clearing_rows.sort()
	for i in range(_clearing_rows.size() - 1, -1, -1):
		board.remove_at(_clearing_rows[i])
	for _i in range(count):
		var empty_row: Array[int] = []
		empty_row.resize(COLS)
		empty_row.fill(0)
		board.push_front(empty_row)
	_clearing_rows.clear()

	# Punktacja klasyczna
	var base_pts := 0
	match count:
		1: base_pts = 100
		2: base_pts = 300
		3: base_pts = 700
		_: base_pts = 1500
	score += base_pts + (speed - 1) * count * 20

	lines_cleared += count

	if session_mode == GameState.MODE_GAMEBOY and speed < MAX_SPEED:
		while lines_cleared >= gb_next_lines_threshold and speed < MAX_SPEED:
			speed += 1
			gb_next_lines_threshold += LINES_PER_SPEED_UP
			GameState.sfx.play_level_up()
	elif session_mode == GameState.MODE_RETROLCD and speed < MAX_SPEED:
		_add_retrolcd_speedup(2 + count * 10)

	state = State.PLAYING
	_spawn_piece()
	save_current_session()
	state_changed.emit()


# =============================================================================
# AKCJE STEROWANIA
# =============================================================================

func action_left() -> void:
	if state == State.MENU:
		GameState.start_speed = MAX_SPEED if GameState.start_speed <= 1 else GameState.start_speed - 1
		speed = GameState.start_speed
		GameState.save_settings()
		GameState.sfx.play_btn()
		GameState.vibrate(14, 0.50)
		state_changed.emit()
		return
	if state != State.PLAYING:
		return
	if _can_place(current_piece, current_rot, current_pos + Vector2i(-1, 0)):
		current_pos.x -= 1
		_reset_lock_delay_if_grounded()
		GameState.sfx.play_move()
		GameState.vibrate(16, 0.55)
		state_changed.emit()


func action_right() -> void:
	if state == State.MENU:
		GameState.start_speed = 1 if GameState.start_speed >= MAX_SPEED else GameState.start_speed + 1
		speed = GameState.start_speed
		GameState.save_settings()
		GameState.sfx.play_btn()
		GameState.vibrate(16, 0.55)
		state_changed.emit()
		return
	if state != State.PLAYING:
		return
	if _can_place(current_piece, current_rot, current_pos + Vector2i(1, 0)):
		current_pos.x += 1
		_reset_lock_delay_if_grounded()
		GameState.sfx.play_move()
		GameState.vibrate(16, 0.55)
		state_changed.emit()


func action_down() -> void:
	if state == State.MENU:
		GameState.start_level = 10 if GameState.start_level <= 1 else GameState.start_level - 1
		level = GameState.start_level
		GameState.save_settings()
		GameState.sfx.play_btn()
		GameState.vibrate(10)
		state_changed.emit()
		return
	if state != State.PLAYING:
		return
	_fall_timer = 0.0
	_step_down(true)


func action_up() -> void:
	if state == State.MENU:
		GameState.start_level = 1 if GameState.start_level >= 10 else GameState.start_level + 1
		level = GameState.start_level
		GameState.save_settings()
		GameState.sfx.play_btn()
		GameState.vibrate(10)
		state_changed.emit()
		return
	if state != State.PLAYING:
		return
	# Jesli Szybki zrzut (Hard Drop) jest wylaczony w opcjach, Gora nic nie robi (zero przypadkowych zrzutow!)
	if GameState.quick_down_enabled:
		action_hard_drop()


func action_hard_drop() -> void:
	if state != State.PLAYING:
		return
	var dropped := 0
	while _can_place(current_piece, current_rot, current_pos + Vector2i(0, 1)):
		current_pos.y += 1
		dropped += 1
	score += dropped * 2
	GameState.sfx.play_hard_drop()
	GameState.vibrate(20)
	_lock_piece()


func action_rotate(dir: int = 1) -> void:
	if state == State.MENU or state == State.GAMEOVER_DONE:
		start_new_game()
		return
	if state != State.PLAYING:
		return
	var new_rot := (current_rot + dir + 4) % 4
	# Wall-kick offsets dla przyjemnego obrotu przy scianach
	var kicks: Array[Vector2i] = [
		Vector2i(0, 0),
		Vector2i(-1, 0),
		Vector2i(1, 0),
		Vector2i(-2, 0),
		Vector2i(2, 0),
		Vector2i(0, -1),
	]
	for k in kicks:
		if _can_place(current_piece, new_rot, current_pos + k):
			current_rot = new_rot
			current_pos += k
			_reset_lock_delay_if_grounded()
			GameState.sfx.play_rotate()
			GameState.vibrate(24)
			state_changed.emit()
			return


func is_row_clearing(row_idx: int) -> bool:
	return state == State.LINE_CLEAR and row_idx in _clearing_rows


func is_clear_blink_visible() -> bool:
	return _clear_blink_on
