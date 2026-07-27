# SPDX-FileCopyrightText: 2026 Júlia Rosell Saldaña
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Mimotchi
# Copyright (C) 2026 Júlia Rosell Saldaña
#
# Aquest programa és programari lliure: el podeu redistribuir i modificar
# segons els termes de la Llicència Pública General de GNU, versió 3 o
# posterior, publicada per la Free Software Foundation. Es distribueix
# amb l'esperança que sigui útil, però SENSE CAP GARANTIA. Vegeu COPYING.

extends Control

const CreatureView := preload("res://scripts/ui/creature_view.gd")

const ACTIONS := [
	{"id": "status", "key": "action.status"},
	{"id": "feed", "key": "action.feed"},
	{"id": "play", "key": "action.play"},
	{"id": "teach", "key": "action.teach"},
	{"id": "talk", "key": "action.talk"},
	{"id": "care", "key": "action.care"},
	{"id": "discipline", "key": "action.discipline"},
	{"id": "observe", "key": "action.observe"},
	{"id": "archive", "key": "action.archive"},
]

const ICON_PATHS := {
	"action.status": "res://art/ui/actions/status.png",
	"action.feed": "res://art/ui/actions/feed.png",
	"action.play": "res://art/ui/actions/play.png",
	"action.teach": "res://art/ui/actions/teach.png",
	"action.talk": "res://art/ui/actions/talk.png",
	"action.care": "res://art/ui/actions/care.png",
	"action.discipline": "res://art/ui/actions/discipline.png",
	"action.observe": "res://art/ui/actions/observe.png",
	"action.archive": "res://art/ui/actions/archive.png",
	"action.door": "res://art/ui/actions/door.png",
	"menu.save": "res://art/ui/actions/save.png",
	"menu.load": "res://art/ui/actions/load.png",
	"menu.language": "res://art/ui/actions/lang.png",
	"menu.tutorial": "res://art/ui/actions/teach.png",
	"menu.sound_enabled": "res://art/ui/actions/status.png",
	"menu.sound_muted": "res://art/ui/actions/debug.png",
	"menu.reset": "res://art/ui/actions/load.png",
	"menu.quit": "res://art/ui/actions/door.png"
}

var title_label: Label
var dialogue_label: Label
var action_area: VBoxContainer
var creature_view: CreatureView
var dialogue_scroll: ScrollContainer
var action_scroll: ScrollContainer
var menu_panel: PanelContainer
var save_panel: PanelContainer
var load_panel: PanelContainer
var language_panel: PanelContainer
var tutorial_panel: PanelContainer
var first_run_panel: PanelContainer
var first_language_panel: PanelContainer
var reset_panel: PanelContainer
var quit_panel: PanelContainer
var save_path_edit: LineEdit
var load_path_edit: LineEdit
var pending_choice: Dictionary = {}
var active_activity: Dictionary = {}
var active_minigame: Dictionary = {}
var dialogue_model: Dictionary = {}
var current_panel := ""
var current_event: Dictionary = {}
var continue_key := ""
var minigame_sequence: Array = []
var minigame_input: Array = []
var touch_scroll_index := -1
var touch_scroll_target: ScrollContainer
var mouse_scroll_target: ScrollContainer
var show_first_run_reminder := false
var show_first_language := false

func _ready() -> void:
	_bootstrap()
	_build_ui()
	_connect_signals()
	_refresh_all()
	if show_first_language:
		call_deferred("_show_first_language_popup")
	elif show_first_run_reminder:
		call_deferred("_show_first_run_popup")

func _bootstrap() -> void:
	LocalizationManager.reload()
	DataRegistry.reload()
	var loaded := SaveManager.load_save()
	if loaded.is_empty():
		GameState.new_game()
	else:
		GameState.load_from_save(loaded)
		OfflineSimulator.apply_elapsed()
	LocalizationManager.set_locale(str(GameState.settings.get("locale", "ca")))
	AudioManager.set_muted(bool(GameState.settings.get("audio_muted", false)))
	show_first_run_reminder = not bool(GameState.settings.get("tutorial_seen", false))
	# Una partida que ja existia però encara no havia triat idioma explícitament
	# no ha de rebre el selector si ja ha passat el tutorial: seria una molèstia.
	show_first_language = not bool(GameState.settings.get("locale_chosen", false)) \
		and show_first_run_reminder

func _connect_signals() -> void:
	GameState.state_changed.connect(_refresh_all)
	LocalizationManager.locale_changed.connect(_refresh_language)

func _build_ui() -> void:
	var root_style := StyleBoxFlat.new()
	root_style.bg_color = Color("#0b0d10")

	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("#151a1f")
	panel_style.border_color = Color("#7fb7aa")
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(0)

	var main_panel := PanelContainer.new()
	main_panel.add_theme_stylebox_override("panel", panel_style)
	main_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	main_panel.offset_left = 4
	main_panel.offset_top = 4
	main_panel.offset_right = -4
	main_panel.offset_bottom = -4
	add_child(main_panel)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 3)
	main_panel.add_child(layout)

	var top_bar := HBoxContainer.new()
	top_bar.custom_minimum_size = Vector2(0, 22)
	layout.add_child(top_bar)

	title_label = Label.new()
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.add_theme_color_override("font_color", Color("#ecf2e8"))
	title_label.add_theme_font_size_override("font_size", 10)
	top_bar.add_child(title_label)

	var menu_button := Button.new()
	menu_button.text = ""
	menu_button.icon = load("res://art/ui/actions/menu.png")
	menu_button.custom_minimum_size = Vector2(28, 20)
	menu_button.pressed.connect(_toggle_menu)
	top_bar.add_child(menu_button)

	var separator_a := ColorRect.new()
	separator_a.color = Color("#7fb7aa")
	separator_a.custom_minimum_size = Vector2(0, 1)
	layout.add_child(separator_a)

	var room := PanelContainer.new()
	room.add_theme_stylebox_override("panel", _room_style())
	room.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(room)

	var room_stack := VBoxContainer.new()
	room_stack.add_theme_constant_override("separation", 1)
	room.add_child(room_stack)

	creature_view = CreatureView.new()
	creature_view.custom_minimum_size = Vector2(0, 104)
	creature_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	room_stack.add_child(creature_view)

	dialogue_scroll = ScrollContainer.new()
	dialogue_scroll.custom_minimum_size = Vector2(0, 36)
	dialogue_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dialogue_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dialogue_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	room_stack.add_child(dialogue_scroll)
	dialogue_label = Label.new()
	dialogue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue_label.add_theme_font_size_override("font_size", 9)
	dialogue_label.add_theme_color_override("font_color", Color("#ecf2e8"))
	dialogue_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dialogue_scroll.add_child(dialogue_label)

	var separator_b := ColorRect.new()
	separator_b.color = Color("#7fb7aa")
	separator_b.custom_minimum_size = Vector2(0, 1)
	layout.add_child(separator_b)

	action_scroll = ScrollContainer.new()
	action_scroll.custom_minimum_size = Vector2(0, 72)
	action_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	action_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	layout.add_child(action_scroll)

	action_area = VBoxContainer.new()
	action_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_area.add_theme_constant_override("separation", 2)
	action_scroll.add_child(action_area)

	menu_panel = PanelContainer.new()
	menu_panel.visible = false
	menu_panel.add_theme_stylebox_override("panel", panel_style)
	menu_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	menu_panel.offset_left = -136
	menu_panel.offset_top = 28
	menu_panel.offset_right = -8
	menu_panel.offset_bottom = 198
	add_child(menu_panel)
	_build_menu()
	_build_popups()

func _build_menu() -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	menu_panel.add_child(box)
	box.add_child(_small_button("menu.save", func(): _save_now()))
	box.add_child(_small_button("menu.load", func(): _load_now()))
	box.add_child(_small_button("menu.language", func(): _show_language_popup()))
	box.add_child(_small_button("menu.tutorial", func(): _show_tutorial_popup()))
	box.add_child(_small_button("menu.legacy", func(): _open_legacy()))
	box.add_child(_small_button(_sound_menu_key(), func(): _toggle_sound()))
	box.add_child(_small_button("menu.reset", func(): _show_reset_popup()))
	box.add_child(_small_button("menu.quit", func(): _show_quit_popup()))

func _rebuild_menu() -> void:
	for child in menu_panel.get_children():
		menu_panel.remove_child(child)
		child.free()
	_build_menu()

func _build_popups() -> void:
	save_panel = _build_save_load_popup(true)
	load_panel = _build_save_load_popup(false)
	language_panel = _build_language_popup()
	tutorial_panel = _build_tutorial_popup()
	first_run_panel = _build_first_run_popup()
	first_language_panel = _build_first_language_popup()
	reset_panel = _build_confirm_popup("ui.reset_title", "ui.reset_help", "menu.reset", _reset_game)
	quit_panel = _build_confirm_popup("ui.quit_title", "ui.quit_help", "menu.quit", _quit_game)

func _rebuild_popups() -> void:
	var old_save_text := save_path_edit.text if save_path_edit != null else ""
	var old_load_text := load_path_edit.text if load_path_edit != null else ""
	for panel in [save_panel, load_panel, language_panel, tutorial_panel, first_run_panel, first_language_panel, reset_panel, quit_panel]:
		if panel != null:
			remove_child(panel)
			# queue_free() i no free(): aquesta funció es crida des del botó
			# d'idioma, que viu DINS d'un d'aquests panells. Alliberar-lo de
			# cop mentre el seu senyal encara s'està emetent fa que Godot
			# es queixi d'alliberar un objecte bloquejat.
			panel.queue_free()
	_build_popups()
	if not old_save_text.is_empty():
		save_path_edit.text = old_save_text
	if not old_load_text.is_empty():
		load_path_edit.text = old_load_text

func _build_save_load_popup(is_save: bool) -> PanelContainer:
	var panel := _popup_panel(Vector2(292, 0), Vector2(-146, -62), Vector2(146, 62))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	panel.add_child(box)

	var title := Label.new()
	title.text = LocalizationManager.text("ui.save_title" if is_save else "ui.load_title")
	title.add_theme_font_size_override("font_size", 10)
	title.add_theme_color_override("font_color", Color("#ecf2e8"))
	box.add_child(title)

	var help := Label.new()
	help.text = LocalizationManager.text("ui.save_help" if is_save else "ui.load_help")
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.add_theme_font_size_override("font_size", 7)
	help.add_theme_color_override("font_color", Color("#b9cbc5"))
	box.add_child(help)

	var edit := LineEdit.new()
	edit.text = SaveManager.save_path if not SaveManager.save_path.is_empty() else SaveManager.get_default_save_path()
	edit.placeholder_text = SaveManager.DEFAULT_SAVE_NAME
	edit.custom_minimum_size = Vector2(0, 18)
	edit.add_theme_font_size_override("font_size", 7)
	box.add_child(edit)
	if is_save:
		save_path_edit = edit
	else:
		load_path_edit = edit

	var quick_row := HBoxContainer.new()
	quick_row.add_theme_constant_override("separation", 2)
	box.add_child(quick_row)
	quick_row.add_child(_tiny_button("ui.path.internal", func(): edit.text = SaveManager.get_default_save_path()))
	quick_row.add_child(_tiny_button("ui.path.documents", func(): edit.text = _documents_save_path()))

	var button_row := HBoxContainer.new()
	button_row.add_theme_constant_override("separation", 3)
	box.add_child(button_row)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button_row.add_child(spacer)
	var confirm_callback := func():
		if is_save:
			_on_save_popup_confirmed()
		else:
			_on_load_popup_confirmed()
	button_row.add_child(_tiny_button("menu.save" if is_save else "menu.load", confirm_callback))
	button_row.add_child(_tiny_button("ui.cancel", _hide_popups))
	return panel

func _build_language_popup() -> PanelContainer:
	var locales := LocalizationManager.sorted_locales()
	var height := 22 + locales.size() * 20
	var panel := _popup_panel(Vector2(132, 0), Vector2(6, -height / 2.0), Vector2(146, height / 2.0))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	panel.add_child(box)

	var title := Label.new()
	title.text = LocalizationManager.text("menu.language")
	title.add_theme_font_size_override("font_size", 9)
	title.add_theme_color_override("font_color", Color("#ecf2e8"))
	box.add_child(title)

	# Es llisten els idiomes realment carregats: afegir un .po a LANG/ ha de
	# bastar per veure'l aquí, sense tocar codi.
	for locale in locales:
		box.add_child(_locale_button(locale))
	return panel


## Popup de primera arrencada per triar idioma.
##
## Ha de sortir ABANS del recordatori de tutorial: aquell text explica com es
## juga, i llegir-lo en una llengua que no entens no serveix de res.
##
## El títol i el cos són bilingües a tots els catàlegs a propòsit. Quan aquest
## popup apareix, la persona encara no ha triat res i el joc està en la llengua
## que hagi endevinat el sistema operatiu.
func _build_first_language_popup() -> PanelContainer:
	var locales := LocalizationManager.sorted_locales()
	var height := 56 + locales.size() * 20
	var panel := _popup_panel(Vector2(224, 0), Vector2(-112, -height / 2.0), Vector2(112, height / 2.0))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)

	var title := Label.new()
	title.text = LocalizationManager.text("first_language.title")
	title.add_theme_font_size_override("font_size", 10)
	title.add_theme_color_override("font_color", Color("#ecf2e8"))
	box.add_child(title)

	var body := Label.new()
	body.text = LocalizationManager.text("first_language.body")
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 7)
	body.add_theme_color_override("font_color", Color("#d7e5df"))
	box.add_child(body)

	for locale in locales:
		box.add_child(_locale_button(locale, true))
	return panel


## Botó d'un idioma. L'etiqueta és el nom NATIU de la llengua i no passa per
## traducció: «Català» s'ha de llegir igual tant si el joc està en català com
## en anglès, perquè és l'única pista que té qui encara no ha triat.
func _locale_button(locale: String, first_run := false) -> Button:
	var button := _small_button("", func(): _choose_locale(locale, first_run))
	button.text = LocalizationManager.native_name(locale)
	return button


func _choose_locale(locale: String, first_run: bool) -> void:
	if not first_run:
		_set_locale(locale)
		return
	# La marca es posa ABANS: _set_locale ja desa la partida, i així no cal
	# escriure el fitxer dues vegades seguides.
	GameState.settings["locale_chosen"] = true
	show_first_language = false
	_set_locale(locale)
	# Idioma triat: ara sí que té sentit el recordatori del tutorial, que
	# explica com es juga i seria inútil en una llengua que no s'entén.
	if show_first_run_reminder:
		call_deferred("_show_first_run_popup")

func _build_confirm_popup(title_key: String, help_key: String, confirm_key: String, callback: Callable) -> PanelContainer:
	var panel := _popup_panel(Vector2(212, 0), Vector2(-106, -46), Vector2(106, 46))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	panel.add_child(box)

	var title := Label.new()
	title.text = LocalizationManager.text(title_key)
	title.add_theme_font_size_override("font_size", 10)
	title.add_theme_color_override("font_color", Color("#ecf2e8"))
	box.add_child(title)

	var help := Label.new()
	help.text = LocalizationManager.text(help_key)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.add_theme_font_size_override("font_size", 7)
	help.add_theme_color_override("font_color", Color("#b9cbc5"))
	box.add_child(help)

	var button_row := HBoxContainer.new()
	button_row.add_theme_constant_override("separation", 3)
	box.add_child(button_row)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button_row.add_child(spacer)
	button_row.add_child(_tiny_button(confirm_key, callback))
	button_row.add_child(_tiny_button("ui.cancel", _hide_popups))
	return panel

func _build_tutorial_popup() -> PanelContainer:
	var panel := _popup_panel(Vector2(292, 0), Vector2(-146, -108), Vector2(146, 108))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)

	var title := Label.new()
	title.text = LocalizationManager.text("tutorial.title")
	title.add_theme_font_size_override("font_size", 10)
	title.add_theme_color_override("font_color", Color("#ecf2e8"))
	box.add_child(title)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 166)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	box.add_child(scroll)

	var text := Label.new()
	text.text = LocalizationManager.text("tutorial.body")
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_font_size_override("font_size", 7)
	text.add_theme_color_override("font_color", Color("#d7e5df"))
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(text)

	var button_row := HBoxContainer.new()
	button_row.add_theme_constant_override("separation", 3)
	box.add_child(button_row)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button_row.add_child(spacer)
	button_row.add_child(_tiny_button("ui.ok", _hide_popups))
	return panel

func _build_first_run_popup() -> PanelContainer:
	var panel := _popup_panel(Vector2(248, 0), Vector2(-124, -56), Vector2(124, 56))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)

	var title := Label.new()
	title.text = LocalizationManager.text("first_run.title")
	title.add_theme_font_size_override("font_size", 10)
	title.add_theme_color_override("font_color", Color("#ecf2e8"))
	box.add_child(title)

	var body := Label.new()
	body.text = LocalizationManager.text("first_run.body")
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 7)
	body.add_theme_color_override("font_color", Color("#d7e5df"))
	box.add_child(body)

	var button_row := HBoxContainer.new()
	button_row.add_theme_constant_override("separation", 3)
	box.add_child(button_row)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button_row.add_child(spacer)
	button_row.add_child(_tiny_button("menu.tutorial", func():
		_mark_tutorial_seen()
		_show_tutorial_popup()
	))
	button_row.add_child(_tiny_button("ui.continue", func():
		_mark_tutorial_seen()
		_hide_popups()
	))
	return panel

func _popup_panel(min_size: Vector2, offset_start: Vector2, offset_end: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.visible = false
	panel.custom_minimum_size = min_size
	panel.add_theme_stylebox_override("panel", _popup_style())
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = offset_start.x
	panel.offset_top = offset_start.y
	panel.offset_right = offset_end.x
	panel.offset_bottom = offset_end.y
	add_child(panel)
	return panel

func _documents_save_path() -> String:
	var docs := OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	if docs.is_empty():
		return SaveManager.get_default_save_path()
	return docs.path_join(SaveManager.DEFAULT_SAVE_NAME)

func _show_actions() -> void:
	current_panel = "actions"
	current_event = {}
	active_activity = {}
	active_minigame = {}
	continue_key = ""
	minigame_sequence = []
	minigame_input = []
	_clear_action_area()
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 2)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_area.add_child(grid)

	for action in ACTIONS:
		var button := _action_button(action["key"])
		button.pressed.connect(_on_action_pressed.bind(str(action["id"])))
		grid.add_child(button)

	var door_row := HBoxContainer.new()
	action_area.add_child(door_row)
	var spacer_left := Control.new()
	spacer_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	door_row.add_child(spacer_left)
	var door_button := _action_button("action.door")
	door_button.custom_minimum_size = Vector2(104, 17)
	door_button.pressed.connect(_on_action_pressed.bind("door"))
	door_row.add_child(door_button)
	var spacer_right := Control.new()
	spacer_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	door_row.add_child(spacer_right)

func _show_event(event: Dictionary) -> void:
	current_panel = "event"
	current_event = event
	active_activity = {}
	active_minigame = {}
	continue_key = ""
	_clear_action_area()
	var params: Dictionary = event.get("_params", {})
	_set_dialogue_raw("%s\n%s" % [
		LocalizationManager.text(event.get("presentation_key", ""), params),
		LocalizationManager.text(event.get("prompt_key", ""), params)
	])
	var grid := GridContainer.new()
	grid.columns = 1
	grid.add_theme_constant_override("v_separation", 2)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_area.add_child(grid)
	for choice in event.get("choices", []):
		var button := _action_button(choice.get("label_key", ""))
		button.pressed.connect(_on_choice_pressed.bind(str(choice.get("id", ""))))
		grid.add_child(button)

func _show_reasons(choice: Dictionary) -> void:
	current_panel = "reasons"
	current_event = NarrativeDirector.active_event
	active_activity = {}
	active_minigame = {}
	continue_key = ""
	_clear_action_area()
	_set_dialogue_key("ui.reason_prompt")
	for reason_id in choice.get("reason_options", []):
		var button := _action_button("reason.%s" % reason_id)
		button.pressed.connect(_commit_pending_choice.bind(str(reason_id)))
		action_area.add_child(button)

	var no_reason := _action_button("ui.no_reason")
	no_reason.pressed.connect(_commit_pending_choice.bind(""))
	action_area.add_child(no_reason)

func _on_action_pressed(action_id: String) -> void:
	AudioManager.play_action(action_id)
	_pulse_feedback(action_id)
	if creature_view != null:
		creature_view.set_activity(action_id)
	# La inversió s'avança a l'acció: quan Mimotchi té una regla prou
	# consolidada, no espera que li demanis res per aplicar-la.
	var inversion := InversionDirector.select()
	if not inversion.is_empty():
		_show_inversion(inversion)
		return
	var result := NarrativeDirector.start_action(action_id)
	_handle_result(result, action_id)


## Escena d'inversió: Mimotchi aplica al jugador una regla que li va ensenyar
## ell, citant un episodi real de la partida.
func _show_inversion(inversion: Dictionary) -> void:
	current_panel = "inversion"
	current_event = inversion
	active_activity = {}
	active_minigame = {}
	continue_key = ""
	_clear_action_area()
	AudioManager.play_ui("callback")
	_pulse_feedback("callback")

	var presented := InversionDirector.presentation(inversion)
	_set_dialogue_raw("%s\n\n%s" % [presented["presentation"], presented["prompt"]])

	for response in inversion.get("responses", []):
		var button := _action_button(str(response.get("label_key", "")))
		button.pressed.connect(_on_inversion_response.bind(str(response.get("id", ""))))
		action_area.add_child(button)


func _on_inversion_response(response_id: String) -> void:
	var chosen := {}
	for response in current_event.get("responses", []):
		if str(response.get("id", "")) == response_id:
			chosen = response
			break
	if chosen.is_empty():
		return
	InversionDirector.resolve(current_event, chosen)
	SaveManager.save_game(GameState.to_save_dict())
	_set_dialogue_key(str(chosen.get("outcome_key", "")))
	_pulse_feedback(_inversion_feedback(chosen))
	AudioManager.play_voice(_inversion_voice(chosen), -5.0)
	_show_single_continue("ui.callback_ack")


## L'efecte visual i la veu depenen de com ha anat, no de si ha passat.
func _inversion_feedback(response: Dictionary) -> String:
	var result := str(response.get("reciprocity_result", ""))
	if result.begins_with("player_rejected") or result.begins_with("player_overrode"):
		return "error"
	if result.begins_with("player_named") or result.begins_with("player_accepted_care"):
		return "success"
	return "choice"


func _inversion_voice(response: Dictionary) -> String:
	var result := str(response.get("reciprocity_result", ""))
	if result.begins_with("player_named"):
		return "repair"
	if result.begins_with("player_rejected") or result.begins_with("player_overrode"):
		return "tense"
	return "curious"


## Escena de llegat: què deixa aquesta criatura a la següent.
func _show_legacy(legacy: Dictionary) -> void:
	current_panel = "legacy"
	current_event = {}
	active_activity = {}
	active_minigame = {}
	continue_key = ""
	_clear_action_area()
	AudioManager.play_ui("confirm")

	var lines := [LocalizationManager.text("legacy.title",
		{"name": str(legacy.get("creature_name", "Mimotchi")).to_upper()})]
	lines.append_array(GenerationManager.legacy_lines(legacy))
	_set_dialogue_raw("\n\n".join(lines))

	var begin := _action_button("legacy.begin_next")
	begin.pressed.connect(_on_begin_next_generation)
	action_area.add_child(begin)
	var stay := _action_button("legacy.stay")
	stay.pressed.connect(_show_actions)
	action_area.add_child(stay)


## Obre el llegat. Si la generació encara no s'ha tancat, es tanca ara: el
## llegat és el que aquesta criatura deixa, i no es pot destil·lar abans.
func _open_legacy() -> void:
	menu_panel.visible = false
	var legacy: Dictionary = GameState.generation.get("pending_legacy", {})
	if legacy.is_empty():
		legacy = GenerationManager.close_generation()
		SaveManager.save_game(GameState.to_save_dict())
	_show_legacy(legacy)


func _on_begin_next_generation() -> void:
	GenerationManager.begin_next_generation()
	SaveManager.save_game(GameState.to_save_dict())
	_refresh_all()
	_show_actions()

func _on_choice_pressed(choice_id: String) -> void:
	AudioManager.play_ui("choice")
	_pulse_feedback("choice")
	var choice := DataRegistry.get_choice(str(NarrativeDirector.active_event.get("id", "")), choice_id)
	if choice.get("reason_options", []).is_empty():
		_handle_result(NarrativeDirector.commit_choice(choice_id, ""))
		return
	pending_choice = choice
	_show_reasons(choice)

func _commit_pending_choice(reason_id: String) -> void:
	if pending_choice.is_empty():
		return
	AudioManager.play_ui("confirm")
	_pulse_feedback("choice")
	var choice_id := str(pending_choice.get("id", ""))
	pending_choice = {}
	if creature_view != null:
		creature_view.set_activity("feed")
	_handle_result(NarrativeDirector.commit_choice(choice_id, reason_id), "feed")

func _show_activity_choices(menu: Dictionary) -> void:
	current_panel = "activity"
	current_event = {}
	active_activity = menu
	active_minigame = {}
	continue_key = ""
	_clear_action_area()
	_set_dialogue_key(menu.get("prompt_key", "action.generic.message"))
	var grid := GridContainer.new()
	grid.columns = 1
	grid.add_theme_constant_override("v_separation", 2)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_area.add_child(grid)
	for choice in menu.get("choices", []):
		var button := _action_button(choice.get("label_key", ""))
		button.pressed.connect(_on_activity_choice_pressed.bind(str(choice.get("id", ""))))
		grid.add_child(button)

func _show_sequence_game(game: Dictionary, reset_input := true) -> void:
	current_panel = "minigame"
	current_event = {}
	active_activity = {}
	active_minigame = game
	continue_key = ""
	if reset_input:
		minigame_sequence = game.get("sequence", []).duplicate()
		minigame_input = []
	_clear_action_area()
	_render_sequence_game_dialogue()

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 2)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_area.add_child(grid)

	for token in game.get("tokens", []):
		var token_id := str(token.get("id", ""))
		if token_id.is_empty():
			continue
		var button := _action_button(str(token.get("label_key", token_id)))
		button.custom_minimum_size = Vector2(0, 22)
		if str(game.get("mode", "")) == "sort" and minigame_input.has(token_id):
			button.disabled = true
		button.pressed.connect(_on_sequence_token_pressed.bind(token_id))
		grid.add_child(button)

	var utility_row := HBoxContainer.new()
	utility_row.add_theme_constant_override("separation", 3)
	action_area.add_child(utility_row)
	utility_row.add_child(_tiny_button(str(game.get("clear_key", "minigame.pattern.clear")), _clear_sequence_input))
	utility_row.add_child(_tiny_button(str(game.get("leave_key", "minigame.pattern.leave")), _leave_sequence_game))

func _on_sequence_token_pressed(token_id: String) -> void:
	if active_minigame.is_empty():
		return
	minigame_input.append(token_id)
	AudioManager.play_token(token_id, minigame_input.size(), minigame_sequence.size())
	_pulse_feedback("token")
	if minigame_input.size() < minigame_sequence.size():
		_show_sequence_game(active_minigame, false)
		return

	var success := minigame_input == minigame_sequence
	AudioManager.play_minigame_result(success)
	_pulse_feedback("success" if success else "failure")
	var result := NarrativeDirector.commit_minigame(
		str(active_minigame.get("id", "")),
		minigame_sequence,
		minigame_input
	)
	active_minigame = {}
	minigame_sequence = []
	minigame_input = []
	if creature_view != null:
		creature_view.set_activity("play")
	_handle_result(result, "play")

func _clear_sequence_input() -> void:
	AudioManager.play_ui("cancel")
	_pulse_feedback("failure")
	minigame_input = []
	_show_sequence_game(active_minigame, false)

func _leave_sequence_game() -> void:
	AudioManager.play_ui("cancel")
	var left_key := str(active_minigame.get("left_key", "minigame.pattern.left"))
	active_minigame = {}
	minigame_sequence = []
	minigame_input = []
	_set_dialogue_key(left_key)
	_show_actions()

func _render_sequence_game_dialogue() -> void:
	if active_minigame.is_empty():
		return
	dialogue_model = {"mode": "minigame"}
	var sequence_text := _tokens_to_text(minigame_sequence)
	var input_text := _tokens_to_text(minigame_input)
	if input_text.is_empty():
		input_text = LocalizationManager.text(str(active_minigame.get("empty_input_key", "minigame.pattern.input.empty")))
	dialogue_label.text = "%s\n%s" % [
		LocalizationManager.text(str(active_minigame.get("prompt_key", "minigame.pattern.prompt")), {"sequence": sequence_text}),
		LocalizationManager.text(str(active_minigame.get("input_key", "minigame.pattern.input")), {"input": input_text})
	]

func _tokens_to_text(token_ids: Array) -> String:
	var label_keys := _minigame_token_label_keys()
	var labels := []
	for token_id in token_ids:
		var label_key := str(label_keys.get(str(token_id), str(token_id)))
		labels.append(LocalizationManager.text(label_key))
	return " · ".join(labels)

func _minigame_token_label_keys() -> Dictionary:
	var labels := {}
	for token in active_minigame.get("tokens", []):
		labels[str(token.get("id", ""))] = str(token.get("label_key", token.get("id", "")))
	return labels

func _on_activity_choice_pressed(choice_id: String) -> void:
	var activity_id := str(active_activity.get("id", ""))
	if activity_id.is_empty():
		return
	AudioManager.play_ui("choice")
	_pulse_feedback("choice")
	if creature_view != null:
		creature_view.set_activity(activity_id)
	_handle_result(NarrativeDirector.commit_activity_choice(activity_id, choice_id), activity_id)

func _handle_result(result: Dictionary, source_action_id := "") -> void:
	match str(result.get("type", "")):
		"event":
			AudioManager.play_ui("event")
			AudioManager.play_voice("curious", -5.0)
			_pulse_feedback("event")
			_show_event(result.get("event", {}))
		"choice_menu":
			_show_activity_choices(result)
		"pattern_game":
			_show_sequence_game(result)
		"sort_game":
			_show_sequence_game(result)
		"path_game":
			_show_sequence_game(result)
		"outcome":
			var consequence_key := str(result.get("consequence_key", ""))
			if not consequence_key.begins_with("consequence.minigame."):
				AudioManager.play_outcome(result.get("effect_deltas", {}), consequence_key)
				_pulse_feedback(_feedback_from_outcome(result.get("effect_deltas", {}), consequence_key))
			_set_dialogue_outcome(
				result.get("text_key", ""),
				result.get("params", {}),
				result.get("effect_deltas", {}),
				consequence_key
			)
			_show_actions()
		"callback":
			AudioManager.play_ui("callback")
			AudioManager.play_voice("secret", -5.0)
			_pulse_feedback("callback")
			_set_dialogue_key(result.get("text_key", ""), result.get("params", {}))
			_show_single_continue("ui.callback_ack")
		"raw_message":
			if source_action_id in ["archive", "status"]:
				_pulse_feedback(source_action_id)
				_set_dialogue_action(source_action_id)
			else:
				_set_dialogue_raw(str(result.get("text", "")))
			_show_actions()
		_:
			if source_action_id in ["archive", "status"]:
				_set_dialogue_action(source_action_id)
			else:
				_set_dialogue_key(result.get("text_key", ""), result.get("params", {}))
			_show_actions()
	_refresh_title()

func _show_single_continue(key: String) -> void:
	current_panel = "continue"
	continue_key = key
	_clear_action_area()
	var button := _action_button(key)
	button.pressed.connect(func():
		AudioManager.play_ui("confirm")
		_pulse_feedback("choice")
		_show_actions()
	)
	action_area.add_child(button)

func _refresh_all() -> void:
	if title_label == null:
		return
	_refresh_title()
	if dialogue_label.text.is_empty():
		_set_dialogue_key(GameState.narrative.get("last_outcome_key", "ui.welcome"))
	if current_panel.is_empty() or current_panel == "actions":
		_show_actions()

func _refresh_language(_locale := "") -> void:
	if title_label == null:
		return
	_refresh_title()
	if menu_panel != null:
		_rebuild_menu()
	_rebuild_popups()
	match current_panel:
		"event":
			if not current_event.is_empty():
				_show_event(current_event)
		"reasons":
			if not pending_choice.is_empty():
				_show_reasons(pending_choice)
		"activity":
			if not active_activity.is_empty():
				_show_activity_choices(active_activity)
		"minigame":
			if not active_minigame.is_empty():
				_show_sequence_game(active_minigame, false)
		"continue":
			_rerender_dialogue()
			if not continue_key.is_empty():
				_show_single_continue(continue_key)
		_:
			_rerender_dialogue()
			_show_actions()

func _set_dialogue_key(key, params: Dictionary = {}) -> void:
	dialogue_model = {
		"mode": "key",
		"key": str(key),
		"params": params.duplicate(true)
	}
	_rerender_dialogue()

func _set_dialogue_outcome(key, params: Dictionary = {}, effect_deltas: Dictionary = {}, consequence_key := "") -> void:
	dialogue_model = {
		"mode": "outcome",
		"key": str(key),
		"params": params.duplicate(true),
		"effect_deltas": effect_deltas.duplicate(true),
		"consequence_key": consequence_key
	}
	_rerender_dialogue()

func _set_dialogue_raw(text: String) -> void:
	dialogue_model = {
		"mode": "raw",
		"text": text
	}
	dialogue_label.text = text

func _set_dialogue_action(action_id: String) -> void:
	dialogue_model = {
		"mode": "action",
		"action_id": action_id
	}
	_rerender_dialogue()

func _rerender_dialogue() -> void:
	match str(dialogue_model.get("mode", "")):
		"key":
			dialogue_label.text = LocalizationManager.text(
				dialogue_model.get("key", ""),
				dialogue_model.get("params", {})
			)
		"outcome":
			_render_outcome_dialogue()
		"action":
			_render_action_dialogue(str(dialogue_model.get("action_id", "")))
		"raw":
			dialogue_label.text = str(dialogue_model.get("text", ""))
		_:
			dialogue_label.text = LocalizationManager.text(GameState.narrative.get("last_outcome_key", "ui.welcome"))

func _render_outcome_dialogue() -> void:
	var lines := [
		LocalizationManager.text(dialogue_model.get("key", ""), dialogue_model.get("params", {}))
	]
	var effects := _format_effects(dialogue_model.get("effect_deltas", {}))
	if not effects.is_empty():
		lines.append(LocalizationManager.text("effects.line", {"effects": effects}))
	var consequence_key := str(dialogue_model.get("consequence_key", ""))
	if not consequence_key.is_empty():
		lines.append(LocalizationManager.text("consequence.line", {
			"consequence": LocalizationManager.text(consequence_key)
		}))
	dialogue_label.text = "\n".join(lines)

func _format_effects(effect_deltas: Dictionary) -> String:
	var parts := []
	for key in effect_deltas.keys():
		var value := float(effect_deltas[key])
		if is_zero_approx(value):
			continue
		var sign := "+" if value > 0.0 else ""
		parts.append("%s %s%d" % [
			LocalizationManager.text("state.%s" % key, {}, str(key)),
			sign,
			int(value)
		])
	return ", ".join(parts)

func _render_action_dialogue(action_id: String) -> void:
	if not (action_id in ["archive", "status"]):
		return
	var result := NarrativeDirector.start_action(action_id)
	if str(result.get("type", "")) == "raw_message":
		dialogue_label.text = str(result.get("text", ""))
	else:
		dialogue_label.text = LocalizationManager.text(result.get("text_key", ""), result.get("params", {}))

func _refresh_title() -> void:
	title_label.text = "%s · %s %02d · %s" % [
		"MIMOTCHI",
		LocalizationManager.text("ui.day").to_upper(),
		int(GameState.creature.get("age_days", 1)),
		LocalizationManager.text("time.period.%s" % GameClock.get_period()).to_upper()
	]

func _pulse_feedback(kind: String) -> void:
	if creature_view != null:
		creature_view.pulse_effect(kind)

func _feedback_from_outcome(effect_deltas: Dictionary, consequence_key: String) -> String:
	if consequence_key.contains("door"):
		return "door"
	if consequence_key.contains("archive"):
		return "archive"
	if consequence_key.contains("success") or consequence_key.contains("repair") or consequence_key.contains("fulfilled") or consequence_key.contains("shared") or consequence_key.contains("respected"):
		return "success"
	if consequence_key.contains("failure") or consequence_key.contains("blocked") or consequence_key.contains("overridden") or consequence_key.contains("covered") or consequence_key.contains("avoided"):
		return "failure"

	var mood := 0.0
	for key in effect_deltas.keys():
		var value := float(effect_deltas[key])
		match str(key):
			"hunger", "fear", "resentment":
				mood -= value
			"health", "comfort", "trust", "attachment", "curiosity", "openness", "reciprocity", "repair_confidence", "autonomy":
				mood += value
			_:
				mood += value * 0.25
	if mood < -0.5:
		return "failure"
	if mood > 0.5:
		return "success"
	return "choice"

func _sound_menu_key() -> String:
	return "menu.sound_muted" if AudioManager.is_muted() else "menu.sound_enabled"

func _toggle_menu() -> void:
	AudioManager.play_ui("click")
	_hide_popups()
	menu_panel.visible = not menu_panel.visible

func _toggle_sound() -> void:
	var next_muted := not AudioManager.is_muted()
	AudioManager.set_muted(next_muted)
	GameState.settings["audio_muted"] = next_muted
	SaveManager.save_game(GameState.to_save_dict())
	if not next_muted:
		AudioManager.play_ui("confirm")
	_pulse_feedback("choice")
	_rebuild_menu()

func _save_now() -> void:
	menu_panel.visible = false
	if save_path_edit != null and save_path_edit.text.strip_edges().is_empty():
		save_path_edit.text = SaveManager.save_path
	_show_only_popup(save_panel)

func _load_now() -> void:
	menu_panel.visible = false
	if load_path_edit != null and load_path_edit.text.strip_edges().is_empty():
		load_path_edit.text = SaveManager.save_path
	_show_only_popup(load_panel)

func _on_save_popup_confirmed() -> void:
	var path := save_path_edit.text.strip_edges()
	if path.is_empty():
		path = SaveManager.get_default_save_path()
	var save_path := _ensure_sav_extension(path)
	if SaveManager.save_game(GameState.to_save_dict(), save_path):
		AudioManager.play_save(true)
		_pulse_feedback("save")
		_set_dialogue_key("ui.saved_to", {"path": save_path})
	else:
		AudioManager.play_save(false)
		_pulse_feedback("failure")
		_set_dialogue_key("ui.save_failed", {"path": save_path})
	_hide_popups()
	_show_actions()

func _on_load_popup_confirmed() -> void:
	var path := load_path_edit.text.strip_edges()
	if path.is_empty():
		path = SaveManager.get_default_save_path()
	var loaded := SaveManager.load_save(path)
	if loaded.is_empty():
		AudioManager.play_save(false)
		_pulse_feedback("failure")
		_set_dialogue_key("ui.load_failed", {"path": path})
	else:
		GameState.load_from_save(loaded)
		OfflineSimulator.apply_elapsed()
		AudioManager.set_muted(bool(GameState.settings.get("audio_muted", false)))
		AudioManager.play_save(true)
		_pulse_feedback("load")
		_set_dialogue_key("ui.loaded_from", {"path": path})
	_hide_popups()
	_show_actions()

func _ensure_sav_extension(path: String) -> String:
	if path.get_extension().to_lower() == "sav":
		return path
	return "%s.sav" % path

func _set_locale(locale: String) -> void:
	GameState.settings["locale"] = locale
	LocalizationManager.set_locale(locale)
	SaveManager.save_game(GameState.to_save_dict())
	AudioManager.play_ui("confirm")
	_pulse_feedback("choice")
	menu_panel.visible = false
	_hide_popups()

func _show_language_popup() -> void:
	menu_panel.visible = false
	_show_only_popup(language_panel)

func _show_tutorial_popup() -> void:
	menu_panel.visible = false
	_mark_tutorial_seen()
	AudioManager.play_ui("event")
	_pulse_feedback("archive")
	_show_only_popup(tutorial_panel)

func _show_first_language_popup() -> void:
	menu_panel.visible = false
	_show_only_popup(first_language_panel)


func _show_first_run_popup() -> void:
	menu_panel.visible = false
	_pulse_feedback("choice")
	_show_only_popup(first_run_panel)

func _mark_tutorial_seen() -> void:
	if bool(GameState.settings.get("tutorial_seen", false)):
		return
	GameState.settings["tutorial_seen"] = true
	SaveManager.save_game(GameState.to_save_dict())

func _show_reset_popup() -> void:
	menu_panel.visible = false
	_show_only_popup(reset_panel)

func _show_quit_popup() -> void:
	menu_panel.visible = false
	_show_only_popup(quit_panel)

func _show_only_popup(panel: PanelContainer) -> void:
	if save_panel != null:
		save_panel.visible = false
	if load_panel != null:
		load_panel.visible = false
	if language_panel != null:
		language_panel.visible = false
	if tutorial_panel != null:
		tutorial_panel.visible = false
	if first_run_panel != null:
		first_run_panel.visible = false
	if first_language_panel != null:
		first_language_panel.visible = false
	if reset_panel != null:
		reset_panel.visible = false
	if quit_panel != null:
		quit_panel.visible = false
	if panel != null:
		panel.visible = true

func _hide_popups() -> void:
	if save_panel != null:
		save_panel.visible = false
	if load_panel != null:
		load_panel.visible = false
	if language_panel != null:
		language_panel.visible = false
	if tutorial_panel != null:
		tutorial_panel.visible = false
	if first_run_panel != null:
		first_run_panel.visible = false
	if first_language_panel != null:
		first_language_panel.visible = false
	if reset_panel != null:
		reset_panel.visible = false
	if quit_panel != null:
		quit_panel.visible = false

func _reset_game() -> void:
	var locale := str(GameState.settings.get("locale", "ca"))
	var audio_muted := bool(GameState.settings.get("audio_muted", false))
	var tutorial_seen := bool(GameState.settings.get("tutorial_seen", true))
	# Reiniciar la partida no és reiniciar les preferències: qui ja ha triat
	# idioma no ha de tornar a triar-lo cada vegada que comença de nou.
	var locale_chosen := bool(GameState.settings.get("locale_chosen", true))
	NarrativeDirector.active_event = {}
	pending_choice = {}
	active_activity = {}
	active_minigame = {}
	minigame_sequence = []
	minigame_input = []
	GameState.new_game()
	GameState.settings["locale"] = locale
	GameState.settings["audio_muted"] = audio_muted
	GameState.settings["tutorial_seen"] = tutorial_seen
	GameState.settings["locale_chosen"] = locale_chosen
	AudioManager.set_muted(audio_muted)
	if LocalizationManager.current_locale != locale:
		LocalizationManager.set_locale(locale)
	if creature_view != null:
		creature_view.set_activity("reset")
		creature_view.pulse_effect("reset")
	AudioManager.play("reset")
	AudioManager.play_voice("sleepy", -5.0)
	SaveManager.save_game(GameState.to_save_dict())
	_hide_popups()
	_set_dialogue_key("ui.reset_done")
	_show_actions()

func _quit_game() -> void:
	AudioManager.play_ui("cancel")
	# En quines condicions marxa el jugador és la meitat de la informació que
	# caldrà per interpretar-ne el retorn. Es desa abans de guardar.
	AbsenceInterpreter.record_departure()
	SaveManager.save_game(GameState.to_save_dict())
	get_tree().quit()


func _notification(what: int) -> void:
	# Tancar la finestra amb la creu també és marxar. Sense això, l'única
	# absència ben registrada seria la de qui fa servir el botó Sortir.
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		AbsenceInterpreter.record_departure()
		SaveManager.save_game(GameState.to_save_dict())

func _clear_action_area() -> void:
	for child in action_area.get_children():
		child.queue_free()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			touch_scroll_target = _scroll_target_at(touch.position)
			touch_scroll_index = touch.index if touch_scroll_target != null else -1
		elif touch.index == touch_scroll_index:
			touch_scroll_target = null
			touch_scroll_index = -1
		return

	if event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == touch_scroll_index and touch_scroll_target != null:
			_drag_scroll_content(touch_scroll_target, drag.relative.y)
			get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseButton:
		var mouse_button := event as InputEventMouseButton
		if mouse_button.button_index == MOUSE_BUTTON_LEFT:
			mouse_scroll_target = _scroll_target_at(mouse_button.position) if mouse_button.pressed else null
		return

	if event is InputEventMouseMotion and mouse_scroll_target != null:
		var motion := event as InputEventMouseMotion
		if (motion.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			_drag_scroll_content(mouse_scroll_target, motion.relative.y)
			get_viewport().set_input_as_handled()
		else:
			mouse_scroll_target = null

func _scroll_target_at(position: Vector2) -> ScrollContainer:
	var popup_scroll := _popup_scroll_target_at(position)
	if popup_scroll != null:
		return popup_scroll
	if action_scroll != null and action_scroll.is_inside_tree() and action_scroll.get_global_rect().has_point(position):
		return action_scroll
	if dialogue_scroll != null and dialogue_scroll.is_inside_tree() and dialogue_scroll.get_global_rect().has_point(position):
		return dialogue_scroll
	return null

func _popup_scroll_target_at(position: Vector2) -> ScrollContainer:
	for panel in [tutorial_panel, first_run_panel, save_panel, load_panel, language_panel, reset_panel, quit_panel]:
		if panel == null or not panel.visible:
			continue
		var scroll := _find_scroll_at(panel, position)
		if scroll != null:
			return scroll
	return null

func _find_scroll_at(node: Node, position: Vector2) -> ScrollContainer:
	if node is ScrollContainer:
		var scroll := node as ScrollContainer
		if scroll.is_inside_tree() and scroll.get_global_rect().has_point(position):
			return scroll
	for child in node.get_children():
		var found := _find_scroll_at(child, position)
		if found != null:
			return found
	return null

func _drag_scroll_content(target: ScrollContainer, delta_y: float) -> void:
	target.scroll_vertical = maxi(0, target.scroll_vertical - int(round(delta_y)))

func _action_button(key: String) -> Button:
	var button := Button.new()
	button.text = LocalizationManager.text(key).to_upper()
	button.custom_minimum_size = Vector2(0, 17)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 7)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_apply_button_icon(button, key)
	return button

func _small_button(key: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = LocalizationManager.text(key)
	button.custom_minimum_size = Vector2(0, 17)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 8)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_apply_button_icon(button, key)
	button.pressed.connect(func():
		AudioManager.play_ui("click")
		callback.call()
	)
	return button

func _tiny_button(key: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = LocalizationManager.text(key).to_upper()
	button.custom_minimum_size = Vector2(0, 16)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 7)
	button.pressed.connect(func():
		AudioManager.play_ui("click")
		callback.call()
	)
	return button

func _apply_button_icon(button: Button, key: String) -> void:
	var path := str(ICON_PATHS.get(key, ""))
	if path.is_empty():
		return
	var texture := load(path) as Texture2D
	if texture != null:
		button.icon = texture
		button.expand_icon = false

func _room_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#10151a")
	style.border_color = Color("#2f4953")
	style.set_border_width_all(1)
	style.set_corner_radius_all(0)
	return style

func _popup_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#151a1f")
	style.border_color = Color("#7fb7aa")
	style.set_border_width_all(1)
	style.set_corner_radius_all(0)
	style.set_content_margin_all(6)
	return style
