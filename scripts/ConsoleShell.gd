# RetroLCD - Copyright (C) 2026 Jarek Porombka (GNU GPLv3)
# If you use or enjoy this source code, feel free to buy me a coffee! :)
# https://ko-fi.com/jarekporombka | https://paypal.me/jarekporombka

class_name ConsoleShell
extends Control

## Obudowa konsolki RetroLCD:
## - Pelnoekranowe czyste grafiki skinow (TextureRect bez modulate: Color(1, 1, 1, 1), bez nakladek)
## - Obsluga dwoch zestawow przyciskow:
##   * Classic Brick: 4 okragle zolte przyciski D-Pad, zolte A/B, czerwony RESET, zielone systemowe, GAMES
##   * Gameboy style: 5-stanowy D-Pad (zolty lub czarny: NEUTRAL / LEFT / RIGHT / UP / DOWN),
##     przyciski A/B z literami (zolte lub bordowe) oraz przyciski systemowe z reset_game.png

signal button_triggered(action: String)
signal button_released(action: String)

const DAS_DELAY: float = 0.17
const DAS_REPEAT_LR: float = 0.055
const DAS_REPEAT_DOWN: float = 0.048

# Okno ekranu LCD — identyczne dla wszystkich skinow!
const LCD_X: float = 0.068
const LCD_Y: float = 0.089
const LCD_W: float = 0.864
const LCD_H: float = 0.503

const LCD_BEVEL_W: float = 22.0

var _shell_tex: TextureRect
var _labels_node: Control # Napis RetroLCD, strzalki (dla Brick) i podpisy przyciskow

# Przyciski TextureButton (wspolne pozycje dla wszystkich skinow)
var _buttons: Dictionary = {} # action -> TextureButton
var _game_btn: TextureButton
var _game_btn_label: Label # Etykieta "GAMES" na gladkim przycisku z reset_game.png w trybie Gameboy
var _game_btn_rect: Rect2 = Rect2()

# D-Pad dla Gameboy style (1 TextureRect przelaczany miedzy 5 stanami + 4 strefy dotyku)
var _gb_dpad_tex: TextureRect
var _gb_dpad_zones: Dictionary = {} # "up"/"down"/"left"/"right" -> TextureButton (przezroczyste strefy)
var _gb_dpad_textures: Dictionary = {} # "neutral"/"left"/"right"/"up"/"down" -> Texture2D

var _is_gameboy_style: bool = false
var _pad_center: Vector2 = Vector2.ZERO
var _pad_spread: float = 0.0
var _label_positions: Dictionary = {}

var _tex_cache: Dictionary = {}
var _pressed: Dictionary = {}

var _held_dir: String = ""
var _das_timer: float = 0.0
var _das_repeating: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP

	# 1. Czysta warstwa grafiki skina obudowy (modulate = Color(1, 1, 1, 1), bez zadnych nakladek)
	_shell_tex = TextureRect.new()
	_shell_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shell_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shell_tex.stretch_mode = TextureRect.STRETCH_SCALE
	_shell_tex.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_shell_tex.self_modulate = Color(1.0, 1.0, 1.0, 1.0)
	_shell_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shell_tex)

	# 2. Napis RetroLCD, strzalki (Brick) i podpisy pod przyciskami
	_labels_node = Control.new()
	_labels_node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_labels_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_labels_node.draw.connect(_draw_labels_and_decor)
	add_child(_labels_node)

	# 3. D-Pad 5-stanowy dla Gameboy style (widoczny tylko przy skinach Gameboy style)
	_build_gb_dpad()

	# 4. Wszystkie przyciski TextureButton (modulate = Color(1, 1, 1, 1))
	_build_buttons()
	_build_game_button()

	GameState.skin_changed.connect(_apply_skin_texture)
	GameState.settings_changed.connect(_redraw_all)
	resized.connect(_update_layout)

	_apply_skin_texture()


func _build_gb_dpad() -> void:
	_gb_dpad_tex = TextureRect.new()
	_gb_dpad_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_gb_dpad_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_gb_dpad_tex.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_gb_dpad_tex.self_modulate = Color(1.0, 1.0, 1.0, 1.0)
	_gb_dpad_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gb_dpad_tex.visible = false
	add_child(_gb_dpad_tex)

	for dir: String in ["up", "down", "left", "right"]:
		var z := TextureButton.new()
		z.focus_mode = Control.FOCUS_NONE
		z.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		z.visible = false
		z.button_down.connect(_on_gb_dpad_down.bind(dir))
		z.button_up.connect(_on_gb_dpad_up.bind(dir))
		add_child(z)
		_gb_dpad_zones[dir] = z


func _build_buttons() -> void:
	for act: String in ["up", "down", "left", "right", "b", "a", "reset", "sound", "start", "options"]:
		var btn := TextureButton.new()
		btn.modulate = Color(1.0, 1.0, 1.0, 1.0)
		btn.self_modulate = Color(1.0, 1.0, 1.0, 1.0)
		btn.ignore_texture_size = true
		btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		btn.focus_mode = Control.FOCUS_NONE
		btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		btn.button_down.connect(_on_btn_down.bind(act, btn))
		btn.button_up.connect(_on_btn_up.bind(act, btn))
		add_child(btn)
		_buttons[act] = btn


func _build_game_button() -> void:
	_game_btn = TextureButton.new()
	_game_btn.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_game_btn.self_modulate = Color(1.0, 1.0, 1.0, 1.0)
	_game_btn.ignore_texture_size = true
	_game_btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	_game_btn.focus_mode = Control.FOCUS_NONE
	_game_btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	_game_btn.button_down.connect(_on_game_btn_down)
	_game_btn.button_up.connect(_on_game_btn_up)
	add_child(_game_btn)

	_game_btn_label = Label.new()
	_game_btn_label.text = "GAMES"
	_game_btn_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_game_btn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_game_btn_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_game_btn_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game_btn_label.add_theme_color_override("font_color", Color("#F0F2F5"))
	_game_btn_label.visible = false
	_game_btn.add_child(_game_btn_label)


func _on_gb_dpad_down(dir: String) -> void:
	_pressed[dir] = true
	_update_gb_dpad_visual(dir)
	GameState.vibrate(20, 0.70)
	if dir in ["left", "right", "down"]:
		_held_dir = dir
		_das_timer = 0.0
		_das_repeating = false
	button_triggered.emit(dir)


func _on_gb_dpad_up(dir: String) -> void:
	_pressed[dir] = false
	var fallback_dir := ""
	for d: String in ["left", "right", "up", "down"]:
		if bool(_pressed.get(d, false)):
			fallback_dir = d
			break
	_update_gb_dpad_visual(fallback_dir)
	if _held_dir == dir:
		_held_dir = ""
		_das_repeating = false
	button_released.emit(dir)


func _update_gb_dpad_visual(active_dir: String) -> void:
	if not _is_gameboy_style or _gb_dpad_tex == null:
		return
	var key := active_dir if (not active_dir.is_empty() and _gb_dpad_textures.has(active_dir)) else "neutral"
	_gb_dpad_tex.texture = _gb_dpad_textures.get(key, null)


func _on_btn_down(act: String, btn: TextureButton) -> void:
	btn.pivot_offset = btn.size * 0.5
	btn.scale = Vector2(0.96, 0.96)
	_pressed[act] = true
	GameState.vibrate(20, 0.70)
	if act in ["left", "right", "down"]:
		_held_dir = act
		_das_timer = 0.0
		_das_repeating = false
	button_triggered.emit(act)


func _on_btn_up(act: String, btn: TextureButton) -> void:
	btn.scale = Vector2(1.0, 1.0)
	_pressed[act] = false
	if _held_dir == act:
		_held_dir = ""
		_das_repeating = false
	button_released.emit(act)


func _on_game_btn_down() -> void:
	_game_btn.pivot_offset = _game_btn.size * 0.5
	_game_btn.scale = Vector2(0.96, 0.96)
	_pressed["game"] = true
	GameState.vibrate(20, 0.70)
	button_triggered.emit("game")


func _on_game_btn_up() -> void:
	_game_btn.scale = Vector2(1.0, 1.0)
	_pressed["game"] = false
	button_released.emit("game")


func _load_tex(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if not _tex_cache.has(path) and ResourceLoader.exists(path):
		_tex_cache[path] = load(path)
	return _tex_cache.get(path, null)


## Zwraca dokladny prostokat wnetrza ekranu LCD (taki sam dla wszystkich skinow).
func get_lcd_rect() -> Rect2:
	return Rect2(
		floorf(size.x * LCD_X),
		floorf(size.y * LCD_Y),
		floorf(size.x * LCD_W),
		floorf(size.y * LCD_H)
	)


func _apply_skin_texture() -> void:
	var skin := GameState.get_skin()
	_shell_tex.texture = _load_tex(str(skin.get("shell_tex", "")))
	_shell_tex.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_shell_tex.self_modulate = Color(1.0, 1.0, 1.0, 1.0)

	_is_gameboy_style = (str(skin.get("style", SkinCatalog.STYLE_BRICK)) == SkinCatalog.STYLE_GAMEBOY)

	if _is_gameboy_style:
		# 1. D-Pad 5-stanowy (zolty dla gameboy(1), czarny dla pozostalych)
		var dpad_set := str(skin.get("dpad_set", "black"))
		var dp_prefix := "res://assets/buttons/gb/dpad_%s_" % dpad_set
		_gb_dpad_textures = {
			"neutral": _load_tex(dp_prefix + "neutral.png"),
			"left": _load_tex(dp_prefix + "left.png"),
			"right": _load_tex(dp_prefix + "right.png"),
			"up": _load_tex(dp_prefix + "up.png"),
			"down": _load_tex(dp_prefix + "down.png"),
		}
		_gb_dpad_tex.visible = true
		_update_gb_dpad_visual("")
		for dir: String in ["up", "down", "left", "right"]:
			(_buttons[dir] as TextureButton).visible = false
			(_gb_dpad_zones[dir] as TextureButton).visible = true

		# 2. Przyciski A i B (bordowe dla gameboy(4), zolte dla pozostalych)
		var ab_set := str(skin.get("ab_set", "yellow"))
		var btn_a: TextureButton = _buttons["a"]
		btn_a.texture_normal = _load_tex("res://assets/buttons/gb/ab_%s_a_normal.png" % ab_set)
		btn_a.texture_pressed = _load_tex("res://assets/buttons/gb/ab_%s_a_pressed.png" % ab_set)
		var btn_b: TextureButton = _buttons["b"]
		btn_b.texture_normal = _load_tex("res://assets/buttons/gb/ab_%s_b_normal.png" % ab_set)
		btn_b.texture_pressed = _load_tex("res://assets/buttons/gb/ab_%s_b_pressed.png" % ab_set)

		# 3. Przyciski systemowe i GAMES z reset_game.png
		var btn_reset: TextureButton = _buttons["reset"]
		btn_reset.texture_normal = _load_tex("res://assets/buttons/gb/sys_red_normal.png")
		btn_reset.texture_pressed = _load_tex("res://assets/buttons/gb/sys_red_pressed.png")
		var sys_gn := _load_tex("res://assets/buttons/gb/sys_green_normal.png")
		var sys_gp := _load_tex("res://assets/buttons/gb/sys_green_pressed.png")
		for act: String in ["sound", "start", "options"]:
			var sb: TextureButton = _buttons[act]
			sb.texture_normal = sys_gn
			sb.texture_pressed = sys_gp
		_game_btn.texture_normal = _load_tex("res://assets/buttons/gb/sys_games_normal.png")
		_game_btn.texture_pressed = _load_tex("res://assets/buttons/gb/sys_games_pressed.png")
		_game_btn_label.visible = false
	else:
		# Classic Brick: dotychczasowe przyciski 3D bez zmian
		_gb_dpad_tex.visible = false
		for dir: String in ["up", "down", "left", "right"]:
			(_buttons[dir] as TextureButton).visible = true
			(_gb_dpad_zones[dir] as TextureButton).visible = false

		var yellow_n := _load_tex("res://assets/buttons/btn_yellow_normal.png")
		var yellow_p := _load_tex("res://assets/buttons/btn_yellow_pressed.png")
		for act: String in ["up", "down", "left", "right", "b", "a"]:
			var yb: TextureButton = _buttons[act]
			yb.texture_normal = yellow_n
			yb.texture_pressed = yellow_p

		var btn_reset: TextureButton = _buttons["reset"]
		btn_reset.texture_normal = _load_tex("res://assets/buttons/btn_red_normal.png")
		btn_reset.texture_pressed = _load_tex("res://assets/buttons/btn_red_pressed.png")
		var green_n := _load_tex("res://assets/buttons/btn_green_normal.png")
		var green_p := _load_tex("res://assets/buttons/btn_green_pressed.png")
		for act: String in ["sound", "start", "options"]:
			var gb: TextureButton = _buttons[act]
			gb.texture_normal = green_n
			gb.texture_pressed = green_p

		_game_btn.texture_normal = _load_tex("res://assets/buttons/btn_games_normal.png")
		_game_btn.texture_pressed = _load_tex("res://assets/buttons/btn_games_pressed.png")
		_game_btn_label.visible = false

	_update_layout()
	_redraw_all()


func _update_layout() -> void:
	var w := size.x
	var h := size.y
	if w <= 10.0 or h <= 10.0:
		return

	# 1. Przyciski w dolnej sekcji
	var deck_top := h * (0.622 if _is_gameboy_style else 0.692)
	var deck_h := h - deck_top
	var unit := minf(w, (h - h * 0.692) * 1.68)

	var dir_sz := clampf(unit * 0.168, 96.0, 198.0)
	var spread := dir_sz * 0.72
	var sys_sz := clampf(unit * 0.088, 54.0, 102.0)
	var ab_sz := clampf(dir_sz * 1.08, 108.0, 212.0)
	var sys_acts: Array[String] = ["reset", "sound", "start", "options"]
	_label_positions.clear()

	if _is_gameboy_style:
		# Gameboy style:
		# - 5 przyciskow w jednym zwartym rzedzie pod pozioma bruzda:
		#   GAMES | RESET | SOUND | PAUSE/START | OPTIONS (z podpisami pod spodem)
		var sys_y := h * 0.676
		var sys_x0 := w * 0.145
		var sys_x1 := w * 0.855
		var gb_sys_acts: Array[String] = ["game", "reset", "sound", "start", "options"]
		for i in range(5):
			var t := float(i) / 4.0
			var pos := Vector2(lerpf(sys_x0, sys_x1, t), sys_y)
			var act: String = gb_sys_acts[i]
			if act == "game":
				var gw := floorf(sys_sz * 1.38)
				var gh := floorf(sys_sz)
				_game_btn_rect = Rect2(floorf(pos.x - gw * 0.5), floorf(pos.y - gh * 0.5), gw, gh)
				if _game_btn != null:
					_game_btn.position = _game_btn_rect.position
					_game_btn.size = _game_btn_rect.size
					_game_btn.pivot_offset = _game_btn_rect.size * 0.5
			else:
				_place_btn(act, pos, sys_sz)
			_label_positions[act] = Vector2(pos.x, pos.y + sys_sz * 0.5 + 18.0)

		# - D-Pad po lewej
		_pad_center = Vector2(w * 0.255, h * 0.834)
		_pad_spread = spread
		var dpad_side := floorf(dir_sz * 2.46)
		_gb_dpad_tex.position = Vector2(floorf(_pad_center.x - dpad_side * 0.5), floorf(_pad_center.y - dpad_side * 0.5))
		_gb_dpad_tex.size = Vector2(dpad_side, dpad_side)

		var arm_w := floorf(dpad_side * 0.36)
		var arm_l := floorf(dpad_side * 0.42)
		_place_zone("up", Rect2(_pad_center.x - arm_w * 0.5, _pad_center.y - dpad_side * 0.5, arm_w, arm_l))
		_place_zone("down", Rect2(_pad_center.x - arm_w * 0.5, _pad_center.y + dpad_side * 0.5 - arm_l, arm_w, arm_l))
		_place_zone("left", Rect2(_pad_center.x - dpad_side * 0.5, _pad_center.y - arm_w * 0.5, arm_l, arm_w))
		_place_zone("right", Rect2(_pad_center.x + dpad_side * 0.5 - arm_l, _pad_center.y - arm_w * 0.5, arm_l, arm_w))

		# - Przyciski B i A po prawej (czysto nad glosnikiem!)
		var b_pos := Vector2(w * 0.640, h * 0.818)
		var a_pos := Vector2(w * 0.840, h * 0.760)
		_place_btn("b", b_pos, ab_sz)
		_place_btn("a", a_pos, ab_sz)
	else:
		# Classic Brick: bez zmian!
		_pad_center = Vector2(w * 0.275, deck_top + deck_h * 0.50)
		_pad_spread = spread

		_place_btn("up", _pad_center + Vector2(0, -spread), dir_sz)
		_place_btn("down", _pad_center + Vector2(0, spread), dir_sz)
		_place_btn("left", _pad_center + Vector2(-spread, 0), dir_sz)
		_place_btn("right", _pad_center + Vector2(spread, 0), dir_sz)

		var sys_y := deck_top + deck_h * 0.14
		var sys_x0 := w * 0.555
		var sys_x1 := w * 0.915
		for i in range(4):
			var t := float(i) / 3.0
			var pos := Vector2(lerpf(sys_x0, sys_x1, t), sys_y)
			_place_btn(sys_acts[i], pos, sys_sz)
			_label_positions[sys_acts[i]] = Vector2(pos.x, pos.y + sys_sz * 0.5 + 18.0)

		var b_pos := Vector2(w * 0.655, deck_top + deck_h * 0.66)
		var a_pos := Vector2(w * 0.855, deck_top + deck_h * 0.48)
		_place_btn("b", b_pos, ab_sz)
		_place_btn("a", a_pos, ab_sz)
		_label_positions["b"] = Vector2(b_pos.x, b_pos.y + ab_sz * 0.5 + 24.0)
		_label_positions["a"] = Vector2(a_pos.x, a_pos.y + ab_sz * 0.5 + 24.0)

		# Przycisk GAMES w lewym gornym rogu nad ekranem LCD (tylko w Classic Brick)
		var outer_bezel := get_lcd_rect().grow(LCD_BEVEL_W)
		var top_zone_h := maxf(56.0, outer_bezel.position.y)
		var header_cy := floorf(top_zone_h * 0.46)
		var g_h := clampf(minf(h * 0.038, top_zone_h * 0.48), 42.0, 72.0)
		var g_w := floorf(g_h * (320.0 / 166.0))
		_game_btn_rect = Rect2(
			floorf(outer_bezel.position.x),
			floorf(header_cy - g_h * 0.5),
			g_w,
			floorf(g_h)
		)
		if _game_btn != null:
			_game_btn.position = _game_btn_rect.position
			_game_btn.size = _game_btn_rect.size
			_game_btn.pivot_offset = _game_btn_rect.size * 0.5

	_redraw_all()


func _place_btn(act: String, center: Vector2, side: float) -> void:
	var pos := Vector2(floorf(center.x - side * 0.5), floorf(center.y - side * 0.5))
	var sz := Vector2(floorf(side), floorf(side))
	var btn: TextureButton = _buttons[act]
	btn.position = pos
	btn.size = sz
	btn.pivot_offset = sz * 0.5


func _place_zone(dir: String, rect: Rect2) -> void:
	var z: TextureButton = _gb_dpad_zones[dir]
	z.position = Vector2(floorf(rect.position.x), floorf(rect.position.y))
	z.size = Vector2(floorf(rect.size.x), floorf(rect.size.y))


func _redraw_all() -> void:
	queue_redraw()
	if _labels_node != null:
		_labels_node.queue_redraw()


func _process(delta: float) -> void:
	if _held_dir.is_empty():
		return
	if not bool(_pressed.get(_held_dir, false)):
		_held_dir = ""
		return
	_das_timer += delta
	var repeat_rate := DAS_REPEAT_DOWN if _held_dir == "down" else DAS_REPEAT_LR
	if not _das_repeating:
		if _das_timer >= DAS_DELAY:
			_das_timer -= DAS_DELAY
			_das_repeating = true
			button_triggered.emit(_held_dir)
	else:
		if _das_timer >= repeat_rate:
			_das_timer -= repeat_rate
			button_triggered.emit(_held_dir)


func clear_all_pressed() -> void:
	_pressed.clear()
	_held_dir = ""
	_das_repeating = false
	for act: String in _buttons.keys():
		(_buttons[act] as TextureButton).scale = Vector2(1.0, 1.0)
	if _game_btn != null:
		_game_btn.scale = Vector2(1.0, 1.0)
	_update_gb_dpad_visual("")
	_redraw_all()


func _draw_labels_and_decor() -> void:
	var w := size.x
	var h := size.y
	if w <= 10.0 or h <= 10.0:
		return

	var skin := GameState.get_skin()
	var lbl_col: Color = skin.get("label_col", Color("#F4F8FC"))
	var font := ThemeDB.fallback_font
	var outer_bezel := get_lcd_rect().grow(LCD_BEVEL_W)

	# 1. Napis RetroLCD
	var cx := w * 0.5
	var title_txt := "RetroLCD"
	if _is_gameboy_style:
		# Gameboy style: sam czysty napis RetroLCD w przerwie miedzy fabrycznymi liniami ramki nad ekranem!
		var gb_title_col := lbl_col if skin["id"] in ["gb_black", "gb_atomic"] else Color("#181C20")
		var gb_cy := floorf(h * float(skin.get("title_y", 0.064)))
		var gb_fs := int(clampf(w * 0.032, 16.0, 34.0))
		var gb_sz := font.get_string_size(title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, gb_fs)
		var gb_asc := font.get_ascent(gb_fs)
		var gb_pos := Vector2(cx - gb_sz.x * 0.5, gb_cy + gb_asc * 0.34)
		_labels_node.draw_string(font, gb_pos, title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, gb_fs, gb_title_col)
		_labels_node.draw_string(font, gb_pos + Vector2(1.0, 0.0), title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, gb_fs, gb_title_col)
		_labels_node.draw_string(font, gb_pos + Vector2(0.5, 0.5), title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, gb_fs, gb_title_col)
	else:
		# Classic Brick: "— — — RetroLCD — — —" w gornej belce, wyrownany pionowo z przyciskiem GAMES
		var bezel_col := Color("#111111")
		var top_zone_h := maxf(56.0, outer_bezel.position.y)
		var header_cy := floorf(top_zone_h * 0.46)
		var title_fs := int(clampf(w * 0.036, 20.0, 38.0))
		var t_sz := font.get_string_size(title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, title_fs)
		var t_ascent := font.get_ascent(title_fs)
		var t_pos := Vector2(cx - t_sz.x * 0.5, header_cy + t_ascent * 0.36)
		_labels_node.draw_string(font, t_pos, title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, title_fs, bezel_col)
		_labels_node.draw_string(font, t_pos + Vector2(1.2, 0.0), title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, title_fs, bezel_col)
		_labels_node.draw_string(font, t_pos + Vector2(0.6, 0.6), title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, title_fs, bezel_col)

		var dash_w := 4.0
		var gap_txt := 14.0
		var dash_gap := clampf(w * 0.011, 8.0, 14.0)
		var avail_left := (cx - t_sz.x * 0.5 - gap_txt) - (_game_btn_rect.end.x + 22.0)
		var dash_len := clampf((avail_left - dash_gap * 2.0) / 3.0, 10.0, clampf(w * 0.022, 14.0, 26.0))
		if dash_len >= 8.0:
			for i in range(3):
				var lx_end := (cx - t_sz.x * 0.5 - gap_txt) - float(i) * (dash_len + dash_gap)
				var lx_start := lx_end - dash_len
				_labels_node.draw_line(Vector2(lx_start, header_cy), Vector2(lx_end, header_cy), bezel_col, dash_w, true)
				var rx_start := (cx + t_sz.x * 0.5 + gap_txt) + float(i) * (dash_len + dash_gap)
				var rx_end := rx_start + dash_len
				_labels_node.draw_line(Vector2(rx_start, header_cy), Vector2(rx_end, header_cy), bezel_col, dash_w, true)

	# 2. 4 strzalki w srodku krzyzaka (tylko dla Classic Brick — Gameboy D-Pad ma wlasne strzalki!)
	if not _is_gameboy_style:
		var c := _pad_center
		var sz := clampf(_pad_spread * 0.175, 11.0, 24.0)
		var g := sz * 0.38
		var arr_col := Color(lbl_col.r, lbl_col.g, lbl_col.b, 0.92)
		_labels_node.draw_colored_polygon(PackedVector2Array([
			c + Vector2(0, -sz - g), c + Vector2(-sz * 0.65, -g), c + Vector2(sz * 0.65, -g)
		]), arr_col)
		_labels_node.draw_colored_polygon(PackedVector2Array([
			c + Vector2(0, sz + g), c + Vector2(-sz * 0.65, g), c + Vector2(sz * 0.65, g)
		]), arr_col)
		_labels_node.draw_colored_polygon(PackedVector2Array([
			c + Vector2(-sz - g, 0), c + Vector2(-g, -sz * 0.65), c + Vector2(-g, sz * 0.65)
		]), arr_col)
		_labels_node.draw_colored_polygon(PackedVector2Array([
			c + Vector2(sz + g, 0), c + Vector2(g, -sz * 0.65), c + Vector2(g, sz * 0.65)
		]), arr_col)

	# 3. Podpisy pod przyciskami systemowymi (zawsze) oraz B i A (tylko dla Brick — w Gameboy litery sa na przyciskach)
	var sys_fs := int(clampf(w * 0.022, 14.0, 24.0))
	var sys_labels := {
		"game": "GAMES",
		"reset": "RESET",
		"sound": "SOUND",
		"start": "PAUSE\nSTART",
		"options": "OPTIONS",
	}
	for k: String in sys_labels.keys():
		if _label_positions.has(k):
			_draw_multiline(_labels_node, font, _label_positions[k], sys_labels[k], sys_fs, lbl_col)

	if not _is_gameboy_style:
		var ab_fs := int(clampf(w * 0.036, 20.0, 38.0))
		if _label_positions.has("b"):
			_draw_multiline(_labels_node, font, _label_positions["b"], "B", ab_fs, lbl_col)
		if _label_positions.has("a"):
			_draw_multiline(_labels_node, font, _label_positions["a"], "A", ab_fs, lbl_col)


func _draw_multiline(node: Control, font: Font, top_center: Vector2, text: String, font_size: int, col: Color) -> void:
	var lines := text.split("\n")
	for i in range(lines.size()):
		var line: String = lines[i]
		var sz := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var pos := Vector2(top_center.x - sz.x * 0.5, top_center.y + float(i) * (float(font_size) * 1.15))
		node.draw_string(font, pos, line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)
		node.draw_string(font, pos + Vector2(0.8, 0.0), line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)
