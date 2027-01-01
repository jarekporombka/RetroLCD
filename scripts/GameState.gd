# RetroLCD - Copyright (C) 2026 Jarek Porombka (GNU GPLv3)
# If you use or enjoy this source code, feel free to buy me a coffee! :)
# https://ko-fi.com/jarekporombka | https://paypal.me/jarekporombka

extends Node

## Centralny stan aplikacji RetroLCD (Autoload).
## Zarzadza ustawieniami, skinami, dzwiekiem, wibracjami oraz tabela wynikow.

const SETTINGS_PATH: String = "user://retrolcd_settings.cfg"
const SCORES_PATH: String = "user://retrolcd_scores.json"
const SAVE_PATH_TETRIS: String = "user://retrolcd_save.json"
const SAVE_PATH_SNAKE: String = "user://retrolcd_snake_save.json"
const MAX_SCORES_PER_MODE: int = 5

const GAME_TETRIS: String = "tetris"
const GAME_SNAKE: String = "snake"

const MODE_CHILL: String = "chill"
const MODE_RETROLCD: String = "retrolcd"
const MODE_GAMEBOY: String = "gameboy"
const MODE_NORMAL: String = MODE_RETROLCD # Alias wstecznej kompatybilnosci

const ALGO_BAG7: String = "bag7"
const ALGO_RANDOM: String = "random"

signal settings_changed
signal skin_changed
signal scores_changed

var skin_id: String = "gb_gray"
var active_game: String = GAME_TETRIS
var sound_enabled: bool = true
var quick_down_enabled: bool = false
var snake_walls_solid: bool = true
var vibration_enabled: bool = true
var gesture_enabled: bool = false
var ghost_enabled: bool = false
var speed_mode: String = MODE_NORMAL
var piece_algo: String = ALGO_BAG7
var language: String = "pl"

var start_speed: int = 1 # 1..20 (Tetris) / 1..10 (Snake)
var start_level: int = 1 # 1..10 (1 = pusta plansza, 2..10 = 1..9 wierszy/przeszkod)

# High scores per gra i tryb
var high_scores: Dictionary = {
	MODE_RETROLCD: [],
	MODE_GAMEBOY: [],
	MODE_CHILL: [],
	"snake_retrolcd": [],
	"snake_gameboy": [],
	"snake_chill": [],
}

var sfx: SoundManager


func _ready() -> void:
	sfx = SoundManager.new()
	add_child(sfx)
	language = _detect_system_language()
	load_settings()
	load_scores()


func _detect_system_language() -> String:
	var sys_lang := OS.get_locale_language().to_lower()
	if sys_lang == "pl":
		return "pl"
	if sys_lang == "de":
		return "de"
	return "en"


func get_skin() -> Dictionary:
	return SkinCatalog.get_skin_by_id(skin_id)


func set_skin(new_id: String) -> void:
	if skin_id == new_id:
		return
	skin_id = new_id
	save_settings()
	skin_changed.emit()
	settings_changed.emit()


func vibrate(ms: int = 24, amplitude: float = 0.75) -> void:
	if not vibration_enabled:
		return
	if OS.has_feature("mobile") or OS.get_name() == "Android" or OS.get_name() == "iOS":
		Input.vibrate_handheld(maxi(12, ms), clampf(amplitude, 0.1, 1.0))


func get_score_bucket(game_id: String, mode: String = "") -> String:
	var m := speed_mode if mode.is_empty() else mode
	if game_id == GAME_SNAKE:
		return "snake_" + m
	return m


func get_top_score(mode: String = "", game_id: String = GAME_TETRIS) -> int:
	var key := get_score_bucket(game_id, mode)
	var arr: Array = high_scores.get(key, [])
	if arr.is_empty():
		return 0
	return int(arr[0].get("score", 0))


func record_score(score_val: int, lines_val: int, level_val: int, speed_val: int, mode: String = "", game_id: String = GAME_TETRIS) -> bool:
	if score_val <= 0:
		return false
	var key := get_score_bucket(game_id, mode)
	if not high_scores.has(key):
		high_scores[key] = []
	var arr: Array = high_scores[key]
	var prev_top := get_top_score(mode, game_id)
	arr.append({
		"score": score_val,
		"lines": lines_val,
		"level": level_val,
		"speed": speed_val,
	})
	arr.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("score", 0)) > int(b.get("score", 0))
	)
	if arr.size() > MAX_SCORES_PER_MODE:
		arr.resize(MAX_SCORES_PER_MODE)
	high_scores[key] = arr
	save_scores()
	scores_changed.emit()
	return score_val > prev_top


func clear_scores(game_id: String = "") -> void:
	if game_id == GAME_SNAKE:
		high_scores["snake_retrolcd"] = []
		high_scores["snake_gameboy"] = []
		high_scores["snake_chill"] = []
	elif game_id == GAME_TETRIS:
		high_scores[MODE_RETROLCD] = []
		high_scores[MODE_GAMEBOY] = []
		high_scores[MODE_CHILL] = []
	else:
		high_scores = {
			MODE_RETROLCD: [],
			MODE_GAMEBOY: [],
			MODE_CHILL: [],
			"snake_retrolcd": [],
			"snake_gameboy": [],
			"snake_chill": [],
		}
	save_scores()
	scores_changed.emit()


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("visual", "skin_id", skin_id)
	cfg.set_value("gameplay", "active_game", active_game)
	cfg.set_value("gameplay", "quick_down_enabled", quick_down_enabled)
	cfg.set_value("gameplay", "snake_walls_solid", snake_walls_solid)
	cfg.set_value("gameplay", "gesture_enabled", gesture_enabled)
	cfg.set_value("gameplay", "ghost_enabled", ghost_enabled)
	cfg.set_value("gameplay", "speed_mode", speed_mode)
	cfg.set_value("gameplay", "piece_algo", piece_algo)
	cfg.set_value("gameplay", "start_speed", start_speed)
	cfg.set_value("gameplay", "start_level", start_level)
	cfg.set_value("app", "sound_enabled", sound_enabled)
	cfg.set_value("app", "vibration_enabled", vibration_enabled)
	cfg.set_value("app", "language", language)
	cfg.save(SETTINGS_PATH)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	skin_id = str(cfg.get_value("visual", "skin_id", "gb_gray"))
	var ag := str(cfg.get_value("gameplay", "active_game", GAME_TETRIS))
	active_game = ag if (ag == GAME_TETRIS or ag == GAME_SNAKE) else GAME_TETRIS
	quick_down_enabled = bool(cfg.get_value("gameplay", "quick_down_enabled", false))
	snake_walls_solid = bool(cfg.get_value("gameplay", "snake_walls_solid", true))
	gesture_enabled = bool(cfg.get_value("gameplay", "gesture_enabled", false))
	ghost_enabled = bool(cfg.get_value("gameplay", "ghost_enabled", false))
	var sm := str(cfg.get_value("gameplay", "speed_mode", MODE_RETROLCD))
	if sm == "normal":
		sm = MODE_RETROLCD
	speed_mode = sm if (sm in [MODE_RETROLCD, MODE_GAMEBOY, MODE_CHILL]) else MODE_RETROLCD
	var pa := str(cfg.get_value("gameplay", "piece_algo", ALGO_BAG7))
	piece_algo = pa if (pa == ALGO_BAG7 or pa == ALGO_RANDOM) else ALGO_BAG7
	start_speed = clampi(int(cfg.get_value("gameplay", "start_speed", 1)), 1, 20)
	start_level = clampi(int(cfg.get_value("gameplay", "start_level", 1)), 1, 10)
	sound_enabled = bool(cfg.get_value("app", "sound_enabled", true))
	vibration_enabled = bool(cfg.get_value("app", "vibration_enabled", true))
	var lang := str(cfg.get_value("app", "language", language))
	if lang in ["pl", "en", "de"]:
		language = lang


func save_scores() -> void:
	var f := FileAccess.open(SCORES_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(high_scores))
	f.close()


func load_scores() -> void:
	if not FileAccess.file_exists(SCORES_PATH):
		return
	var f := FileAccess.open(SCORES_PATH, FileAccess.READ)
	if f == null:
		return
	var text := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(text)
	if parsed is Dictionary:
		# Migracja starych kluczy "normal" -> "retrolcd"
		if parsed.has("normal") and not parsed.has(MODE_RETROLCD):
			parsed[MODE_RETROLCD] = parsed["normal"]
		if parsed.has("snake_normal") and not parsed.has("snake_retrolcd"):
			parsed["snake_retrolcd"] = parsed["snake_normal"]
		for key in [MODE_RETROLCD, MODE_GAMEBOY, MODE_CHILL, "snake_retrolcd", "snake_gameboy", "snake_chill"]:
			if parsed.has(key) and parsed[key] is Array:
				var arr: Array = parsed[key]
				if arr.size() > MAX_SCORES_PER_MODE:
					arr.resize(MAX_SCORES_PER_MODE)
				high_scores[key] = arr


func _get_save_path(game_id: String) -> String:
	return SAVE_PATH_SNAKE if game_id == GAME_SNAKE else SAVE_PATH_TETRIS


func save_session(data: Dictionary, game_id: String = GAME_TETRIS) -> void:
	var f := FileAccess.open(_get_save_path(game_id), FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.close()


func load_session(game_id: String = GAME_TETRIS) -> Dictionary:
	var path := _get_save_path(game_id)
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var text := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed
	return {}


func clear_session(game_id: String = GAME_TETRIS) -> void:
	var path := _get_save_path(game_id)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
