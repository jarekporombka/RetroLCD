# RetroLCD - Copyright (C) 2026 Jarek Porombka (GNU GPLv3)
# If you use or enjoy this source code, feel free to buy me a coffee! :)
# https://ko-fi.com/jarekporombka | https://paypal.me/jarekporombka

class_name OptionsOverlay
extends Control

## Panel Ustawien, Skinow, Rekordow, Zasad i O grze w czystym stylu listy z HogDrop.
## Zero reklam — spojna estetyka, te same ikony (Speaker, Vibrate, Flag, Coffee) i sekcja wsparcia.

signal closed

enum View {
	HUB,
	SKINS,
	GAMEPLAY,
	AUDIO,
	SCORES,
	LANGUAGE,
	RULES,
	ABOUT,
}

var _current_view: View = View.HUB
var _scores_game_filter: String = GameState.GAME_TETRIS
var _scores_mode_filter: String = GameState.MODE_NORMAL
var _confirm_clear_scores: bool = false

var _safe_margin: MarginContainer
var _content_host: VBoxContainer
var _hogworks_logo_tex: Texture2D


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	if ResourceLoader.exists("res://assets/pictures/hogworks_logo.png"):
		_hogworks_logo_tex = load("res://assets/pictures/hogworks_logo.png")
	_build_shell()
	GameState.scores_changed.connect(_refresh_if_open)
	GameState.settings_changed.connect(_refresh_if_open)


func open(_tab: String = "hub") -> void:
	_scores_game_filter = GameState.active_game
	_scores_mode_filter = GameState.speed_mode
	_confirm_clear_scores = false
	visible = true
	_show_view(View.HUB)


func close_overlay() -> void:
	visible = false
	closed.emit()


func handle_back() -> void:
	if _current_view == View.HUB:
		close_overlay()
	else:
		_show_view(View.HUB)


func _refresh_if_open() -> void:
	if visible:
		_show_view(_current_view)


func _build_shell() -> void:
	var bg := ColorRect.new()
	bg.color = UIStyle.BG_WARM
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_safe_margin = MarginContainer.new()
	_safe_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UIStyle.apply_safe_margins(_safe_margin, 64, 48, 36)
	add_child(_safe_margin)

	_content_host = VBoxContainer.new()
	_content_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content_host.add_theme_constant_override("separation", 22)
	_safe_margin.add_child(_content_host)


func _clear_content() -> void:
	for child in _content_host.get_children():
		_content_host.remove_child(child)
		child.queue_free()


func _show_view(view: View) -> void:
	_current_view = view
	_clear_content()
	match view:
		View.HUB:
			_build_hub_view()
		View.SKINS:
			_build_skins_view()
		View.GAMEPLAY:
			_build_gameplay_view()
		View.AUDIO:
			_build_audio_view()
		View.SCORES:
			_build_scores_view()
		View.LANGUAGE:
			_build_language_view()
		View.RULES:
			_build_rules_view()
		View.ABOUT:
			_build_about_view()
	# Stala stopka studia HogWorks na dole kazdego ekranu menu (poza ekranem "O grze")
	if view != View.ABOUT:
		if view == View.AUDIO or view == View.LANGUAGE:
			var spacer := Control.new()
			spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
			spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_content_host.add_child(spacer)
		_add_studio_footer()


# =============================================================================
# 1. GLOWNA LISTA USTAWIEN (HUB — JAK W HOGDROP)
# =============================================================================

func _build_hub_view() -> void:
	_add_header(I18n.tr_key("settings_title"), true)

	var scroll := _make_touch_scroll()
	_content_host.add_child(scroll)

	var card := _make_card()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(card)
	var vbox := _make_card_vbox(card, 24, 16)

	var skin := GameState.get_skin()
	var skin_sub := I18n.tr_key(skin["name_key"])
	_add_hub_tile(vbox, I18n.tr_key("tile_skins_title"), skin_sub, View.SKINS, "")

	var mode_txt := _mode_label(GameState.speed_mode)
	var gameplay_sub := ""
	if GameState.active_game == GameState.GAME_SNAKE:
		var wall_txt := I18n.tr_key("walls_solid") if GameState.snake_walls_solid else I18n.tr_key("walls_wrap")
		gameplay_sub = "SNAKE  •  %s  •  %s" % [mode_txt, wall_txt]
	else:
		var algo_txt := I18n.tr_key("algo_bag7") if GameState.piece_algo == GameState.ALGO_BAG7 else I18n.tr_key("algo_random")
		gameplay_sub = "TETRIS  •  %s  •  %s" % [mode_txt, algo_txt]
	_add_hub_tile(vbox, I18n.tr_key("tile_gameplay_title"), gameplay_sub, View.GAMEPLAY, "")

	var snd_txt := I18n.tr_key("on") if GameState.sound_enabled else I18n.tr_key("off")
	var vib_txt := I18n.tr_key("on") if GameState.vibration_enabled else I18n.tr_key("off")
	_add_hub_tile(vbox, I18n.tr_key("tile_audio_title"), I18n.tr_key("tile_audio_sub") % [snd_txt, vib_txt], View.AUDIO, "")

	var best := maxi(
		GameState.get_top_score(GameState.MODE_RETROLCD, GameState.active_game),
		maxi(
			GameState.get_top_score(GameState.MODE_GAMEBOY, GameState.active_game),
			GameState.get_top_score(GameState.MODE_CHILL, GameState.active_game)
		)
	)
	var game_label := "SNAKE" if GameState.active_game == GameState.GAME_SNAKE else "TETRIS"
	_add_hub_tile(vbox, "%s (%s)" % [I18n.tr_key("tile_scores_title"), game_label], I18n.tr_key("tile_scores_sub") % best, View.SCORES, "")

	_add_hub_tile(vbox, I18n.tr_key("tile_lang_title"), I18n.current_language_name(), View.LANGUAGE, GameState.language)

	_add_hub_tile(vbox, I18n.tr_key("tile_rules_title"), I18n.tr_key("tile_rules_sub"), View.RULES, "")

	# Stopka u dolu jak w HogDrop: [ O grze ] + [ PayPal | Ko-fi + Postaw mi kawe ]
	_add_hogdrop_footer()


func _add_hub_tile(parent: VBoxContainer, title: String, sub: String, target: View, flag_code: String) -> void:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, 124)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_filter = Control.MOUSE_FILTER_PASS
	UIStyle.style_button(
		btn,
		UIStyle.BTN_NEUTRAL,
		UIStyle.BTN_NEUTRAL_HOVER,
		UIStyle.BTN_NEUTRAL_PRESSED,
		UIStyle.TITLE_DARK,
		22,
		UIStyle.BTN_NEUTRAL_BORDER,
		2,
		32
	)
	btn.pressed.connect(func() -> void:
		GameState.sfx.play_btn()
		GameState.vibrate(12)
		_show_view(target)
	)
	parent.add_child(btn)

	var pad := MarginContainer.new()
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 24)
	pad.add_theme_constant_override("margin_right", 24)
	btn.add_child(pad)

	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.alignment = BoxContainer.ALIGNMENT_CENTER
	text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_col.add_theme_constant_override("separation", 4)
	pad.add_child(text_col)

	var title_row := HBoxContainer.new()
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_row.add_theme_constant_override("separation", 14)
	text_col.add_child(title_row)

	var t_lbl := Label.new()
	t_lbl.text = title
	t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t_lbl.add_theme_font_size_override("font_size", 34)
	t_lbl.add_theme_color_override("font_color", UIStyle.TITLE_DARK)
	title_row.add_child(t_lbl)

	if not flag_code.is_empty():
		var flag := FlagIcon.new()
		flag.country_code = flag_code
		flag.custom_minimum_size = Vector2(60, 38)
		title_row.add_child(flag)

	var s_lbl := Label.new()
	s_lbl.text = sub
	s_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s_lbl.add_theme_font_size_override("font_size", 24)
	s_lbl.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
	text_col.add_child(s_lbl)


func _add_hogdrop_footer() -> void:
	var footer_row := HBoxContainer.new()
	footer_row.alignment = BoxContainer.ALIGNMENT_CENTER
	footer_row.add_theme_constant_override("separation", 14)
	_content_host.add_child(footer_row)

	var about_btn := Button.new()
	about_btn.text = I18n.tr_key("btn_about")
	about_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	about_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	about_btn.size_flags_stretch_ratio = 0.52
	about_btn.custom_minimum_size = Vector2(0, 114)
	about_btn.focus_mode = Control.FOCUS_NONE
	UIStyle.style_button(
		about_btn,
		UIStyle.CARD_BG,
		Color.WHITE,
		UIStyle.BTN_NEUTRAL,
		UIStyle.TITLE_DARK,
		22,
		UIStyle.CARD_BORDER,
		2,
		28
	)
	about_btn.pressed.connect(func() -> void:
		GameState.sfx.play_btn()
		GameState.vibrate(12)
		_show_view(View.ABOUT)
	)
	footer_row.add_child(about_btn)

	var support_frame := _make_support_frame(false)
	support_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	support_frame.size_flags_stretch_ratio = 1.48
	footer_row.add_child(support_frame)


# =============================================================================
# 2. SKINY I OBUDOWA (TYP 1: BRICK + TYP 2: GAME BOX)
# =============================================================================

func _build_skins_view() -> void:
	_add_header(I18n.tr_key("tile_skins_title"), false)

	var scroll := _make_touch_scroll()
	_content_host.add_child(scroll)

	var outer := VBoxContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_theme_constant_override("separation", 20)
	scroll.add_child(outer)

	_add_skin_section_card(outer, I18n.tr_key("opt_skins_title"), SkinCatalog.get_skins_by_style(SkinCatalog.STYLE_BRICK))
	_add_skin_section_card(outer, I18n.tr_key("opt_skins_gameboy"), SkinCatalog.get_skins_by_style(SkinCatalog.STYLE_GAMEBOY))


func _add_skin_section_card(parent: VBoxContainer, title: String, skins: Array[Dictionary]) -> void:
	var card := _make_card()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(card)
	var vbox := _make_card_vbox(card, 26, 18)

	var head := HBoxContainer.new()
	vbox.add_child(head)

	var lbl := Label.new()
	lbl.text = title
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 32)
	lbl.add_theme_color_override("font_color", UIStyle.TITLE_DARK)
	head.add_child(lbl)

	for s in skins:
		if s["id"] == GameState.skin_id:
			var cur := Label.new()
			cur.text = I18n.tr_key(s["name_key"])
			cur.add_theme_font_size_override("font_size", 26)
			cur.add_theme_color_override("font_color", UIStyle.ACCENT_GREEN)
			head.add_child(cur)
			break

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 22)
	vbox.add_child(grid)

	for s in skins:
		var sid: String = s["id"]
		var is_active: bool = (sid == GameState.skin_id)

		var item_box := VBoxContainer.new()
		item_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item_box.alignment = BoxContainer.ALIGNMENT_CENTER
		item_box.add_theme_constant_override("separation", 6)
		grid.add_child(item_box)

		var center := CenterContainer.new()
		item_box.add_child(center)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(128, 128)
		btn.focus_mode = Control.FOCUS_NONE
		btn.text = "✓" if is_active else ""
		btn.add_theme_font_size_override("font_size", 48)
		btn.add_theme_color_override("font_color", Color.WHITE)

		var sb := StyleBoxFlat.new()
		sb.bg_color = s["swatch_color"]
		sb.border_color = UIStyle.TITLE_DARK if is_active else s["swatch_accent"]
		sb.set_border_width_all(8 if is_active else 4)
		sb.set_corner_radius_all(64)
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_stylebox_override("hover", sb)
		btn.add_theme_stylebox_override("pressed", sb)
		btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		btn.pressed.connect(func() -> void:
			GameState.sfx.play_btn()
			GameState.vibrate(14)
			GameState.set_skin(sid)
		)
		center.add_child(btn)

		var name_lbl := Label.new()
		name_lbl.text = I18n.tr_key(s["name_key"])
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_lbl.add_theme_font_size_override("font_size", 20)
		name_lbl.add_theme_color_override("font_color", UIStyle.TITLE_DARK if is_active else UIStyle.TEXT_MUTED)
		item_box.add_child(name_lbl)


# =============================================================================
# 3. ROZGRYWKA (TRYB TEMPA, ALGORYTM, SZYBKI ZRZUT, GESTY, GHOST)
# =============================================================================

func _build_gameplay_view() -> void:
	var is_snake := (GameState.active_game == GameState.GAME_SNAKE)
	var game_tag := "SNAKE" if is_snake else "TETRIS"
	_add_header("%s (%s)" % [I18n.tr_key("tile_gameplay_title"), game_tag], false)

	var scroll := _make_touch_scroll()
	_content_host.add_child(scroll)

	var card := _make_card()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(card)
	var vbox := _make_card_vbox(card, 28, 18)

	# Speed-Up: Bez Speed-Up / RetroLCD / Game Boy (w Tetrisie 3 opcje, w Snake'u 2)
	var mode_choices: Array = [
		[GameState.MODE_CHILL, I18n.tr_key("mode_chill")],
		[GameState.MODE_RETROLCD, I18n.tr_key("mode_retrolcd")],
	]
	if not is_snake:
		mode_choices.append([GameState.MODE_GAMEBOY, I18n.tr_key("mode_gameboy")])
	_add_choice_section(
		vbox,
		I18n.tr_key("opt_mode"),
		mode_choices,
		GameState.speed_mode if (not is_snake or GameState.speed_mode != GameState.MODE_GAMEBOY) else GameState.MODE_RETROLCD,
		func(val: String) -> void:
			GameState.speed_mode = val
			GameState.save_settings()
			GameState.settings_changed.emit()
	)

	if is_snake:
		# TYLKO opcje dla SNAKE
		_add_choice_section(
			vbox,
			I18n.tr_key("opt_snake_walls"),
			[
				["solid", I18n.tr_key("walls_solid")],
				["wrap", I18n.tr_key("walls_wrap")],
			],
			"solid" if GameState.snake_walls_solid else "wrap",
			func(val: String) -> void:
				GameState.snake_walls_solid = (val == "solid")
				GameState.save_settings()
				GameState.settings_changed.emit()
		)
	else:
		# TYLKO opcje dla TETRISA
		_add_choice_section(
			vbox,
			I18n.tr_key("opt_algo"),
			[
				[GameState.ALGO_BAG7, I18n.tr_key("algo_bag7")],
				[GameState.ALGO_RANDOM, I18n.tr_key("algo_random")],
			],
			GameState.piece_algo,
			func(val: String) -> void:
				GameState.piece_algo = val
				GameState.save_settings()
				GameState.settings_changed.emit()
		)

		_add_toggle_button(vbox, I18n.tr_key("opt_quick_down") % (I18n.tr_key("on") if GameState.quick_down_enabled else I18n.tr_key("off")), GameState.quick_down_enabled, func() -> void:
			GameState.quick_down_enabled = not GameState.quick_down_enabled
			GameState.save_settings()
			GameState.settings_changed.emit()
		)
		_add_toggle_button(vbox, I18n.tr_key("opt_gesture") % (I18n.tr_key("on") if GameState.gesture_enabled else I18n.tr_key("off")), GameState.gesture_enabled, func() -> void:
			GameState.gesture_enabled = not GameState.gesture_enabled
			GameState.save_settings()
			GameState.settings_changed.emit()
		)
		_add_toggle_button(vbox, I18n.tr_key("opt_ghost") % (I18n.tr_key("on") if GameState.ghost_enabled else I18n.tr_key("off")), GameState.ghost_enabled, func() -> void:
			GameState.ghost_enabled = not GameState.ghost_enabled
			GameState.save_settings()
			GameState.settings_changed.emit()
		)


# =============================================================================
# 4. DZWIEK I WIBRACJE (Z IKONAMI SPEAKER & VIBRATE JAK W HOGDROP!)
# =============================================================================

func _build_audio_view() -> void:
	_add_header(I18n.tr_key("tile_audio_title"), false)

	var card := _make_card()
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_content_host.add_child(card)
	var vbox := _make_card_vbox(card, 28, 20)

	# Dzwiek z ikona SpeakerIcon
	var snd_btn := Button.new()
	snd_btn.custom_minimum_size = Vector2(0, 112)
	snd_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	snd_btn.focus_mode = Control.FOCUS_NONE
	_apply_choice_style(snd_btn, GameState.sound_enabled)
	snd_btn.pressed.connect(func() -> void:
		GameState.sound_enabled = not GameState.sound_enabled
		GameState.save_settings()
		if GameState.sound_enabled:
			GameState.sfx.play_btn()
		GameState.vibrate(12)
		GameState.settings_changed.emit()
	)
	vbox.add_child(snd_btn)

	var snd_row := HBoxContainer.new()
	snd_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	snd_row.alignment = BoxContainer.ALIGNMENT_CENTER
	snd_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	snd_row.add_theme_constant_override("separation", 22)
	snd_btn.add_child(snd_row)

	var snd_lbl := Label.new()
	snd_lbl.text = I18n.tr_key("opt_sound") % (I18n.tr_key("on") if GameState.sound_enabled else I18n.tr_key("off"))
	snd_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	snd_lbl.add_theme_font_size_override("font_size", 34)
	snd_lbl.add_theme_color_override("font_color", Color.WHITE if GameState.sound_enabled else UIStyle.TEXT_MAIN)
	snd_row.add_child(snd_lbl)

	var spk_icon := SpeakerIcon.new()
	spk_icon.is_on = GameState.sound_enabled
	spk_icon.icon_color = Color.WHITE if GameState.sound_enabled else UIStyle.TITLE_DARK
	spk_icon.custom_minimum_size = Vector2(58, 54)
	snd_row.add_child(spk_icon)

	# Wibracje z ikona VibrateIcon
	var vib_btn := Button.new()
	vib_btn.custom_minimum_size = Vector2(0, 112)
	vib_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vib_btn.focus_mode = Control.FOCUS_NONE
	_apply_choice_style(vib_btn, GameState.vibration_enabled)
	vib_btn.pressed.connect(func() -> void:
		GameState.vibration_enabled = not GameState.vibration_enabled
		GameState.save_settings()
		GameState.sfx.play_btn()
		if GameState.vibration_enabled:
			GameState.vibrate(25)
		GameState.settings_changed.emit()
	)
	vbox.add_child(vib_btn)

	var vib_row := HBoxContainer.new()
	vib_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vib_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vib_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vib_row.add_theme_constant_override("separation", 22)
	vib_btn.add_child(vib_row)

	var vib_lbl := Label.new()
	vib_lbl.text = I18n.tr_key("opt_vibrate") % (I18n.tr_key("on") if GameState.vibration_enabled else I18n.tr_key("off"))
	vib_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vib_lbl.add_theme_font_size_override("font_size", 34)
	vib_lbl.add_theme_color_override("font_color", Color.WHITE if GameState.vibration_enabled else UIStyle.TEXT_MAIN)
	vib_row.add_child(vib_lbl)

	var vib_icon := VibrateIcon.new()
	vib_icon.is_on = GameState.vibration_enabled
	vib_icon.icon_color = Color.WHITE if GameState.vibration_enabled else UIStyle.TITLE_DARK
	vib_icon.custom_minimum_size = Vector2(60, 56)
	vib_row.add_child(vib_icon)


# =============================================================================
# 5. REKORDY (TOP 10 DLA NORMAL I CHILL)
# =============================================================================

func _build_scores_view() -> void:
	# Pokazuj TYLKO rekordy aktualnie wlaczonej gry (Tetris lub Snake)!
	var active_g := GameState.active_game
	var game_tag := "SNAKE" if active_g == GameState.GAME_SNAKE else "TETRIS"
	_add_header("%s (%s)" % [I18n.tr_key("tile_scores_title"), game_tag], false)

	var scroll := _make_touch_scroll()
	_content_host.add_child(scroll)

	var card := _make_card()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(card)
	var vbox := _make_card_vbox(card, 26, 14)

	var score_modes: Array = [
		[GameState.MODE_CHILL, I18n.tr_key("mode_chill")],
		[GameState.MODE_RETROLCD, I18n.tr_key("mode_retrolcd")],
	]
	if active_g != GameState.GAME_SNAKE:
		score_modes.append([GameState.MODE_GAMEBOY, I18n.tr_key("mode_gameboy")])
	if active_g == GameState.GAME_SNAKE and _scores_mode_filter == GameState.MODE_GAMEBOY:
		_scores_mode_filter = GameState.MODE_RETROLCD
	_add_choice_section(
		vbox,
		I18n.tr_key("opt_mode"),
		score_modes,
		_scores_mode_filter,
		func(val: String) -> void:
			_scores_mode_filter = val
			_show_view(View.SCORES)
	)

	var bucket_key := GameState.get_score_bucket(active_g, _scores_mode_filter)
	var arr: Array = GameState.high_scores.get(bucket_key, [])
	var medal_colors := [Color("#C98A00"), Color("#6C7A86"), Color("#A65B2B")]

	for i in range(GameState.MAX_SCORES_PER_MODE):
		var row := HBoxContainer.new()
		row.custom_minimum_size = Vector2(0, 62)
		row.add_theme_constant_override("separation", 14)
		vbox.add_child(row)

		var rank_lbl := Label.new()
		rank_lbl.custom_minimum_size = Vector2(68, 0)
		rank_lbl.text = "#%d" % (i + 1)
		rank_lbl.add_theme_font_size_override("font_size", 32)
		rank_lbl.add_theme_color_override("font_color", medal_colors[i] if i < 3 else UIStyle.TEXT_MUTED)
		row.add_child(rank_lbl)

		var info_lbl := Label.new()
		info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_lbl.add_theme_font_size_override("font_size", 28)

		var score_lbl := Label.new()
		score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		score_lbl.add_theme_font_size_override("font_size", 34)

		if i < arr.size():
			var entry: Dictionary = arr[i]
			var fmt_key := "scores_snake_info" if active_g == GameState.GAME_SNAKE else "scores_lines"
			info_lbl.text = I18n.tr_key(fmt_key) % [int(entry.get("lines", 0)), int(entry.get("speed", 1))]
			info_lbl.add_theme_color_override("font_color", UIStyle.TEXT_MAIN)
			score_lbl.text = str(int(entry.get("score", 0)))
			score_lbl.add_theme_color_override("font_color", UIStyle.ACCENT_GREEN if i == 0 else UIStyle.TITLE_DARK)
		else:
			info_lbl.text = I18n.tr_key("scores_empty")
			info_lbl.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
			score_lbl.text = "0"
			score_lbl.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)

		row.add_child(info_lbl)
		row.add_child(score_lbl)

		var sep := ColorRect.new()
		sep.color = UIStyle.CARD_BORDER
		sep.custom_minimum_size = Vector2(0, 2)
		vbox.add_child(sep)

	if not _confirm_clear_scores:
		var clr_btn := Button.new()
		clr_btn.text = I18n.tr_key("scores_clear")
		clr_btn.custom_minimum_size = Vector2(0, 76)
		clr_btn.focus_mode = Control.FOCUS_NONE
		UIStyle.style_button(clr_btn, Color("#F3DFDC"), Color("#ECD0CC"), Color("#E0BEB9"), UIStyle.ACCENT_RED, 18, Color("#DCA9A2"), 2, 28)
		clr_btn.pressed.connect(func() -> void:
			_confirm_clear_scores = true
			_show_view(View.SCORES)
		)
		vbox.add_child(clr_btn)
	else:
		var c_lbl := Label.new()
		c_lbl.text = I18n.tr_key("scores_clear_confirm")
		c_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c_lbl.add_theme_font_size_override("font_size", 28)
		c_lbl.add_theme_color_override("font_color", UIStyle.ACCENT_RED)
		vbox.add_child(c_lbl)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 14)
		vbox.add_child(hbox)

		var yes_btn := Button.new()
		yes_btn.text = I18n.tr_key("btn_yes")
		yes_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		yes_btn.custom_minimum_size = Vector2(0, 72)
		UIStyle.style_button(yes_btn, UIStyle.ACCENT_RED, UIStyle.ACCENT_RED_HOVER, UIStyle.ACCENT_RED.darkened(0.15), Color.WHITE, 18, Color.TRANSPARENT, 0, 28)
		yes_btn.pressed.connect(func() -> void:
			GameState.clear_scores(GameState.active_game)
			_confirm_clear_scores = false
			_show_view(View.SCORES)
		)
		hbox.add_child(yes_btn)

		var no_btn := Button.new()
		no_btn.text = I18n.tr_key("btn_no")
		no_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		no_btn.custom_minimum_size = Vector2(0, 72)
		UIStyle.style_button(no_btn, UIStyle.BTN_NEUTRAL, UIStyle.BTN_NEUTRAL_HOVER, UIStyle.BTN_NEUTRAL_PRESSED, UIStyle.TITLE_DARK, 18, UIStyle.BTN_NEUTRAL_BORDER, 2, 28)
		no_btn.pressed.connect(func() -> void:
			_confirm_clear_scores = false
			_show_view(View.SCORES)
		)
		hbox.add_child(no_btn)


# =============================================================================
# 6. JEZYK (Z FLAGAMI PL / EN / DE JAK W HOGDROP!)
# =============================================================================

func _build_language_view() -> void:
	_add_header(I18n.tr_key("tile_lang_title"), false)

	var card := _make_card()
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_content_host.add_child(card)
	var vbox := _make_card_vbox(card, 28, 18)

	var langs := [
		{"code": "de", "label": "Deutsch"},
		{"code": "en", "label": "English"},
		{"code": "pl", "label": "Polski"},
	]
	for item in langs:
		var code: String = item["code"]
		var is_sel: bool = (GameState.language == code)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 104)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.focus_mode = Control.FOCUS_NONE
		_apply_choice_style(btn, is_sel)
		btn.pressed.connect(func() -> void:
			GameState.language = code
			GameState.save_settings()
			GameState.sfx.play_btn()
			GameState.vibrate(12)
			GameState.settings_changed.emit()
		)
		vbox.add_child(btn)

		var row := HBoxContainer.new()
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 20)
		btn.add_child(row)

		var flag := FlagIcon.new()
		flag.country_code = code
		flag.custom_minimum_size = Vector2(74, 48)
		row.add_child(flag)

		var lbl := Label.new()
		lbl.text = item["label"]
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", 34)
		lbl.add_theme_color_override("font_color", Color.WHITE if is_sel else UIStyle.TEXT_MAIN)
		row.add_child(lbl)


# =============================================================================
# 7. ZASADY I STEROWANIE
# =============================================================================

func _build_rules_view() -> void:
	_add_header(I18n.tr_key("tile_rules_title"), false)

	var scroll := _make_touch_scroll()
	_content_host.add_child(scroll)

	var card := _make_card()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(card)
	var vbox := _make_card_vbox(card, 30, 18)

	for i in range(1, 4):
		var t := Label.new()
		t.text = I18n.tr_key("rules_t%d" % i)
		t.add_theme_font_size_override("font_size", 32)
		t.add_theme_color_override("font_color", UIStyle.TITLE_DARK)
		vbox.add_child(t)

		var b := Label.new()
		b.text = I18n.tr_key("rules_b%d" % i)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_theme_font_size_override("font_size", 26)
		b.add_theme_color_override("font_color", UIStyle.TEXT_MAIN)
		vbox.add_child(b)


# =============================================================================
# 8. O GRZE (ABOUT — DOKLADNIE JAK W HOGDROP!)
# =============================================================================

func _build_about_view() -> void:
	_add_header(I18n.tr_key("about_title"), false)

	var scroll := _make_touch_scroll()
	_content_host.add_child(scroll)

	var card := _make_card()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(card)
	var vbox := _make_card_vbox(card, 28, 22)

	# Gora karty: HBox (odstep 26 px) — po lewej duzy okragly stempel 248x248, po prawej metadane 28 px
	var top_hbox := HBoxContainer.new()
	top_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	top_hbox.add_theme_constant_override("separation", 26)
	vbox.add_child(top_hbox)

	if _hogworks_logo_tex != null:
		var logo := TextureRect.new()
		logo.texture = _hogworks_logo_tex
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.custom_minimum_size = Vector2(248, 248)
		logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top_hbox.add_child(logo)

	var meta_lbl := Label.new()
	meta_lbl.text = I18n.tr_key("about_meta")
	meta_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	meta_lbl.add_theme_font_size_override("font_size", 28)
	meta_lbl.add_theme_color_override("font_color", UIStyle.TITLE_DARK)
	top_hbox.add_child(meta_lbl)

	# Krotki 1-2 zdaniowy opis gry
	var desc_lbl := Label.new()
	desc_lbl.text = I18n.tr_key("about_desc")
	desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.add_theme_font_size_override("font_size", 25)
	desc_lbl.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
	vbox.add_child(desc_lbl)

	# Wiersz z 2 przyciskami obok siebie (wysokosc 70 px, czcionka 25 px, odstep 14 px):
	# 1) Mosiezny przycisk hogworks.de (#C28E36)  2) Neutralny GitHub (RetroLCD)
	var links_row := HBoxContainer.new()
	links_row.add_theme_constant_override("separation", 14)
	vbox.add_child(links_row)

	var web_btn := Button.new()
	web_btn.text = I18n.tr_key("website_link")
	web_btn.custom_minimum_size = Vector2(0, 70)
	web_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	web_btn.focus_mode = Control.FOCUS_NONE
	UIStyle.style_tactile_button(
		web_btn,
		Color("#C28E36"),
		Color("#D19D44"),
		Color("#A37528"),
		Color.WHITE,
		16,
		25
	)
	web_btn.pressed.connect(func() -> void:
		OS.shell_open("https://hogworks.de")
	)
	links_row.add_child(web_btn)

	var source_btn := Button.new()
	source_btn.text = I18n.tr_key("source_code_link")
	source_btn.custom_minimum_size = Vector2(0, 70)
	source_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	source_btn.focus_mode = Control.FOCUS_NONE
	UIStyle.style_button(
		source_btn,
		UIStyle.BTN_NEUTRAL,
		UIStyle.BTN_NEUTRAL_HOVER,
		UIStyle.BTN_NEUTRAL_PRESSED,
		UIStyle.TITLE_DARK,
		16,
		UIStyle.BTN_NEUTRAL_BORDER,
		2,
		25
	)
	source_btn.pressed.connect(func() -> void:
		OS.shell_open("https://github.com/jarekporombka/RetroLCD")
	)
	links_row.add_child(source_btn)

	# Ramka wsparcia na dole: naglowek + 2 srednie przyciski dotykowe 220x64 (PayPal | Ko-fi)
	vbox.add_child(_make_support_frame(true))


func _add_studio_footer() -> void:
	var is_land := size.x > size.y
	var btn_h := 62 if is_land else 80
	var logo_sz := 56 if is_land else 72
	var txt_fs := 23 if is_land else 26

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_host.add_child(center)

	var btn := Button.new()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(520, btn_h)
	btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.pressed.connect(func() -> void:
		GameState.sfx.play_btn()
		GameState.vibrate(12)
		OS.shell_open("https://hogworks.de")
	)
	center.add_child(btn)

	var hbox := HBoxContainer.new()
	hbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 14)
	btn.add_child(hbox)

	if _hogworks_logo_tex != null:
		var stamp := TextureRect.new()
		stamp.texture = _hogworks_logo_tex
		stamp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		stamp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		stamp.custom_minimum_size = Vector2(logo_sz, logo_sz)
		stamp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(stamp)

	var lbl := Label.new()
	lbl.text = "by HogWorks  •  hogworks.de"
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", txt_fs)
	lbl.add_theme_color_override("font_color", UIStyle.TITLE_DARK)
	hbox.add_child(lbl)


# =============================================================================
# WSPOLNE KOMPONENTY (KARTY, NAGLOWEK, RAMKA PAYPAL / KO-FI)
# =============================================================================

func _add_header(title: String, back_closes: bool) -> void:
	# Klasyczna belka okna w stylu Commodore C64 OS (turkusowa belka + czarna ramka + kwadratowy przycisk powrotu!)
	var header_panel := PanelContainer.new()
	header_panel.add_theme_stylebox_override("panel", UIStyle.make_panel(UIStyle.HEADER_BG, UIStyle.CARD_BORDER, 4, 3, 1))
	_content_host.add_child(header_panel)

	var h_pad := MarginContainer.new()
	h_pad.add_theme_constant_override("margin_left", 14)
	h_pad.add_theme_constant_override("margin_right", 18)
	h_pad.add_theme_constant_override("margin_top", 10)
	h_pad.add_theme_constant_override("margin_bottom", 10)
	header_panel.add_child(h_pad)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	h_pad.add_child(row)

	var back_btn := Button.new()
	back_btn.text = I18n.tr_key("btn_back")
	back_btn.custom_minimum_size = Vector2(204, 70)
	back_btn.focus_mode = Control.FOCUS_NONE
	UIStyle.style_button(
		back_btn,
		UIStyle.CARD_BG,
		Color.WHITE,
		UIStyle.BTN_NEUTRAL,
		UIStyle.TITLE_DARK,
		4,
		UIStyle.CARD_BORDER,
		3,
		28
	)
	back_btn.pressed.connect(func() -> void:
		GameState.sfx.play_btn()
		GameState.vibrate(14, 0.55)
		if back_closes:
			close_overlay()
		else:
			_show_view(View.HUB)
	)
	row.add_child(back_btn)

	var title_lbl := Label.new()
	title_lbl.text = "===  %s  ===" % title.to_upper()
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 34)
	title_lbl.add_theme_color_override("font_color", Color.WHITE)
	row.add_child(title_lbl)


func _make_card() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UIStyle.make_panel(UIStyle.CARD_BG, UIStyle.CARD_BORDER, 26, 2, 5))
	return panel


func _make_card_vbox(card: PanelContainer, pad_px: int, sep: int) -> VBoxContainer:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", pad_px)
	margin.add_theme_constant_override("margin_right", pad_px)
	margin.add_theme_constant_override("margin_top", pad_px)
	margin.add_theme_constant_override("margin_bottom", pad_px)
	card.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", sep)
	margin.add_child(vbox)
	return vbox


func _make_touch_scroll() -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	return scroll


func _apply_choice_style(btn: Button, selected: bool) -> void:
	if selected:
		UIStyle.style_tactile_button(btn, UIStyle.ACCENT_GREEN, UIStyle.ACCENT_GREEN_HOVER, UIStyle.ACCENT_GREEN.darkened(0.15), Color.WHITE, 6, 30)
	else:
		UIStyle.style_button(btn, UIStyle.BTN_NEUTRAL, UIStyle.BTN_NEUTRAL_HOVER, UIStyle.BTN_NEUTRAL_PRESSED, UIStyle.TEXT_MAIN, 6, UIStyle.BTN_NEUTRAL_BORDER, 3, 30)


func _mode_label(mode: String) -> String:
	match mode:
		GameState.MODE_CHILL: return I18n.tr_key("mode_chill")
		GameState.MODE_GAMEBOY: return I18n.tr_key("mode_gameboy")
		_: return I18n.tr_key("mode_retrolcd")


func _add_choice_section(parent: VBoxContainer, title: String, choices: Array, active_val: String, on_select: Callable) -> void:
	var lbl := Label.new()
	lbl.text = title
	lbl.add_theme_font_size_override("font_size", 30)
	lbl.add_theme_color_override("font_color", UIStyle.TITLE_DARK)
	parent.add_child(lbl)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 14)
	parent.add_child(hbox)

	for ch in choices:
		var val: String = ch[0]
		var txt: String = ch[1]
		var is_sel: bool = (val == active_val)
		var btn := Button.new()
		btn.text = txt
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 86)
		btn.focus_mode = Control.FOCUS_NONE
		_apply_choice_style(btn, is_sel)
		btn.pressed.connect(func() -> void:
			GameState.sfx.play_btn()
			GameState.vibrate(12)
			on_select.call(val)
		)
		hbox.add_child(btn)


func _add_toggle_button(parent: VBoxContainer, text: String, active: bool, on_press: Callable) -> void:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(0, 92)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.focus_mode = Control.FOCUS_NONE
	_apply_choice_style(btn, active)
	btn.pressed.connect(func() -> void:
		GameState.sfx.play_btn()
		GameState.vibrate(12)
		on_press.call()
	)
	parent.add_child(btn)


func _make_support_frame(tactile: bool) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel", UIStyle.make_panel(UIStyle.CARD_BG, UIStyle.CARD_BORDER, 22, 2, 4))

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_top", 12)
	pad.add_theme_constant_override("margin_bottom", 8)
	pad.add_theme_constant_override("margin_left", 14)
	pad.add_theme_constant_override("margin_right", 14)
	frame.add_child(pad)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10 if tactile else 6)
	pad.add_child(vbox)

	if tactile:
		var cap_top := Label.new()
		cap_top.text = I18n.tr_key("support_caption")
		cap_top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cap_top.add_theme_font_size_override("font_size", 24)
		cap_top.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
		vbox.add_child(cap_top)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14 if tactile else 12)
	vbox.add_child(row)

	var paypal_btn := Button.new()
	paypal_btn.text = "PayPal"
	if tactile:
		paypal_btn.custom_minimum_size = Vector2(220, 64)
	else:
		paypal_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		paypal_btn.custom_minimum_size = Vector2(0, 66)
	paypal_btn.focus_mode = Control.FOCUS_NONE
	if tactile:
		UIStyle.style_tactile_button(paypal_btn, Color("#2B6CB0"), Color("#357CC8"), Color("#22568E"), Color.WHITE, 16, 26)
	else:
		UIStyle.style_button(paypal_btn, Color("#2B6CB0"), Color("#357CC8"), Color("#22568E"), Color.WHITE, 16, Color("#1E4E82"), 2, 26)
	paypal_btn.pressed.connect(func() -> void:
		OS.shell_open("https://paypal.me/jarekporombka")
	)
	row.add_child(paypal_btn)

	var kofi_btn := Button.new()
	if tactile:
		kofi_btn.custom_minimum_size = Vector2(220, 64)
	else:
		kofi_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		kofi_btn.custom_minimum_size = Vector2(0, 66)
	kofi_btn.focus_mode = Control.FOCUS_NONE
	if tactile:
		UIStyle.style_tactile_button(kofi_btn, Color("#FF5E5B"), Color("#FF7370"), Color("#E04845"), Color.WHITE, 16, 26)
	else:
		UIStyle.style_button(kofi_btn, Color("#FF5E5B"), Color("#FF7370"), Color("#E04845"), Color.WHITE, 16, Color("#C93B38"), 2, 26)
	kofi_btn.pressed.connect(func() -> void:
		OS.shell_open("https://ko-fi.com/jarekporombka")
	)
	row.add_child(kofi_btn)

	var kofi_inner := HBoxContainer.new()
	kofi_inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	kofi_inner.alignment = BoxContainer.ALIGNMENT_CENTER
	kofi_inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kofi_inner.add_theme_constant_override("separation", 8)
	kofi_btn.add_child(kofi_inner)

	var kofi_icon := CoffeeIcon.new()
	kofi_icon.custom_minimum_size = Vector2(32, 32)
	kofi_inner.add_child(kofi_icon)

	var kofi_lbl := Label.new()
	kofi_lbl.text = "Ko-fi"
	kofi_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kofi_lbl.add_theme_font_size_override("font_size", 26)
	kofi_lbl.add_theme_color_override("font_color", Color.WHITE)
	kofi_inner.add_child(kofi_lbl)

	if not tactile:
		var cap := Label.new()
		cap.text = I18n.tr_key("support_caption")
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cap.add_theme_font_size_override("font_size", 22)
		cap.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
		vbox.add_child(cap)

	return frame
