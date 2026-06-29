extends Control

## Menú principal EchoRed — dificultad + selección de clase (migrado de Ursina).

const GAME_SCENE := "res://scenes/TestLevel.tscn"

const COLOR_RED := Color(1.0, 0.0, 0.0, 0.85)
const COLOR_RED_DIM := Color(1.0, 0.0, 0.0, 0.55)
const COLOR_GOLD := Color(1.0, 0.78, 0.0, 1.0)
const COLOR_PANEL := Color(0.0, 0.0, 0.0, 0.75)

const DIFFICULTY_IMAGES := {
	"Fácil": "res://assets/menu/easy_mode.png",
	"Normal": "res://assets/menu/normal_mode.png",
	"Difícil": "res://assets/menu/hard_mode.png",
}

@onready var _difficulty_screen: Control = $DifficultyScreen
@onready var _weapon_screen: Control = $WeaponScreen

var _difficulty_index: int = 1
var _class_hover: int = 0
var _class_selected: int = -1

var _difficulty_cards: Array[Control] = []
var _class_rows: Array[Control] = []
var _detail_label: RichTextLabel
var _weapon_icon_row: HBoxContainer


func _ready() -> void:
	_build_difficulty_ui()
	_build_weapon_ui()
	_show_difficulty()


func _unhandled_input(event: InputEvent) -> void:
	if _difficulty_screen.visible:
		_handle_difficulty_input(event)
	elif _weapon_screen.visible:
		_handle_weapon_input(event)


func _handle_difficulty_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_left"):
		_difficulty_index = (_difficulty_index - 1 + GameState.DIFFICULTIES.size()) % GameState.DIFFICULTIES.size()
		_refresh_difficulty_cards()
	elif event.is_action_pressed("ui_right"):
		_difficulty_index = (_difficulty_index + 1) % GameState.DIFFICULTIES.size()
		_refresh_difficulty_cards()
	elif event.is_action_pressed("ui_accept"):
		GameState.difficulty = GameState.DIFFICULTIES[_difficulty_index]
		_show_weapon()


func _handle_weapon_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_up"):
		_class_hover = (_class_hover - 1 + GameState.WEAPON_CLASSES.size()) % GameState.WEAPON_CLASSES.size()
		_refresh_weapon_selection()
	elif event.is_action_pressed("ui_down"):
		_class_hover = (_class_hover + 1) % GameState.WEAPON_CLASSES.size()
		_refresh_weapon_selection()
	elif event.is_action_pressed("ui_accept"):
		_class_selected = _class_hover
		GameState.apply_weapon_class(_class_selected)
		get_tree().change_scene_to_file(GAME_SCENE)


func _show_difficulty() -> void:
	_difficulty_screen.visible = true
	_weapon_screen.visible = false
	_refresh_difficulty_cards()


func _show_weapon() -> void:
	_difficulty_screen.visible = false
	_weapon_screen.visible = true
	_class_hover = 0
	_class_selected = -1
	_refresh_weapon_selection()


func _build_difficulty_ui() -> void:
	var bg := TextureRect.new()
	bg.texture = load("res://assets/menu/background_menu.png")
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_difficulty_screen.add_child(bg)

	var overlay := ColorRect.new()
	overlay.color = Color(0.0, 0.0, 0.0, 0.45)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_difficulty_screen.add_child(overlay)

	_add_title_block(_difficulty_screen, "SELECCIONA DIFICULTAD", "[ TACTICAL ENGAGEMENT PARAMETERS ]", 0.12)

	var cards := HBoxContainer.new()
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	cards.add_theme_constant_override("separation", 28)
	cards.set_anchors_preset(Control.PRESET_CENTER)
	cards.offset_top = -20.0
	_difficulty_screen.add_child(cards)

	for i in GameState.DIFFICULTIES.size():
		var diff_name: String = GameState.DIFFICULTIES[i]
		var card := _make_difficulty_card(diff_name, DIFFICULTY_IMAGES[diff_name])
		cards.add_child(card)
		_difficulty_cards.append(card)

	var hint := Label.new()
	hint.text = "← / → : CAMBIAR    ENTER : CONFIRMAR"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 18)
	hint.add_theme_color_override("font_color", Color(0.65, 0.65, 0.65))
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.offset_bottom = -36.0
	_difficulty_screen.add_child(hint)


func _build_weapon_ui() -> void:
	var bg := TextureRect.new()
	bg.texture = load("res://assets/menu/background_menu_armero.png")
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_weapon_screen.add_child(bg)

	var overlay := ColorRect.new()
	overlay.color = Color(0.12, 0.0, 0.0, 0.35)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_weapon_screen.add_child(overlay)

	_add_title_block(_weapon_screen, "SELECCIONAR CLASE DE ARMA", "[ TACTICAL LOADOUT SELECTION ]", 0.08)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 40)
	body.set_anchors_preset(Control.PRESET_FULL_RECT)
	body.offset_left = 80.0
	body.offset_top = 130.0
	body.offset_right = -80.0
	body.offset_bottom = -80.0
	_weapon_screen.add_child(body)

	var left_panel := _make_panel("CLASES DISPONIBLES")
	left_panel.custom_minimum_size = Vector2(420, 0)
	body.add_child(left_panel)

	var class_list := VBoxContainer.new()
	class_list.add_theme_constant_override("separation", 10)
	class_list.set_anchors_preset(Control.PRESET_FULL_RECT)
	class_list.offset_left = 16.0
	class_list.offset_top = 52.0
	class_list.offset_right = -16.0
	class_list.offset_bottom = -16.0
	left_panel.add_child(class_list)

	for i in GameState.WEAPON_CLASSES.size():
		var row := _make_class_row(GameState.WEAPON_CLASSES[i]["name"])
		class_list.add_child(row)
		row.set_meta("class_index", i)
		_class_rows.append(row)

	var right_panel := _make_panel("DETALLES DE LA CLASE")
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right_panel)

	_detail_label = RichTextLabel.new()
	_detail_label.fit_content = true
	_detail_label.bbcode_enabled = true
	_detail_label.scroll_active = false
	_detail_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_detail_label.offset_left = 20.0
	_detail_label.offset_top = 56.0
	_detail_label.offset_right = -20.0
	_detail_label.offset_bottom = -120.0
	right_panel.add_child(_detail_label)

	_weapon_icon_row = HBoxContainer.new()
	_weapon_icon_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_weapon_icon_row.add_theme_constant_override("separation", 48)
	_weapon_icon_row.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_weapon_icon_row.offset_bottom = -24.0
	right_panel.add_child(_weapon_icon_row)

	var hint := Label.new()
	hint.text = "↑ / ↓ : NAVEGAR    ENTER : CONFIRMAR"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 18)
	hint.add_theme_color_override("font_color", Color(0.65, 0.65, 0.65))
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.offset_bottom = -24.0
	_weapon_screen.add_child(hint)


func _add_title_block(parent: Control, title: String, subtitle: String, _top_ratio: float) -> void:
	var block := VBoxContainer.new()
	block.alignment = BoxContainer.ALIGNMENT_CENTER
	block.set_anchors_preset(Control.PRESET_CENTER_TOP)
	block.offset_top = 48.0
	parent.add_child(block)

	var title_bg := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.0, 0.0, 0.0, 0.85)
	style.border_color = COLOR_RED
	style.set_border_width_all(2)
	style.content_margin_left = 24
	style.content_margin_right = 24
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	title_bg.add_theme_stylebox_override("panel", style)
	block.add_child(title_bg)

	var texts := VBoxContainer.new()
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	title_bg.add_child(texts)

	var title_lbl := Label.new()
	title_lbl.text = title
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 32)
	title_lbl.add_theme_color_override("font_color", Color.WHITE)
	texts.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = subtitle
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.add_theme_font_size_override("font_size", 14)
	sub_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.7))
	texts.add_child(sub_lbl)


func _make_difficulty_card(label: String, image_path: String) -> Control:
	var root := VBoxContainer.new()
	root.alignment = BoxContainer.ALIGNMENT_CENTER

	var border := PanelContainer.new()
	var border_style := StyleBoxFlat.new()
	border_style.bg_color = COLOR_RED_DIM
	border_style.set_border_width_all(3)
	border_style.border_color = COLOR_RED
	border.add_theme_stylebox_override("panel", border_style)
	root.add_child(border)

	var tex := TextureRect.new()
	tex.custom_minimum_size = Vector2(220, 260)
	tex.texture = load(image_path)
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	border.add_child(tex)

	var name_bg := PanelContainer.new()
	var name_style := StyleBoxFlat.new()
	name_style.bg_color = Color(0.0, 0.0, 0.0, 0.8)
	name_bg.add_theme_stylebox_override("panel", name_style)
	root.add_child(name_bg)

	var name_lbl := Label.new()
	name_lbl.text = label.to_upper()
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.add_theme_font_size_override("font_size", 20)
	name_lbl.add_theme_color_override("font_color", Color.WHITE)
	name_bg.add_child(name_lbl)

	return root


func _make_panel(title: String) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = COLOR_PANEL
	style.border_color = COLOR_RED_DIM
	style.set_border_width_all(2)
	panel.add_theme_stylebox_override("panel", style)

	var title_lbl := Label.new()
	title_lbl.text = title
	title_lbl.add_theme_font_size_override("font_size", 18)
	title_lbl.add_theme_color_override("font_color", Color(1.0, 0.2, 0.2))
	title_lbl.position = Vector2(16, 12)
	panel.add_child(title_lbl)
	return panel


func _make_class_row(loadout_name: String) -> PanelContainer:
	var row := PanelContainer.new()
	row.custom_minimum_size = Vector2(0, 44)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1.0, 1.0, 1.0, 0.08)
	style.border_color = COLOR_RED_DIM
	style.set_border_width_all(1)
	row.add_theme_stylebox_override("panel", style)

	var lbl := Label.new()
	lbl.text = loadout_name
	lbl.add_theme_font_size_override("font_size", 17)
	lbl.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))
	lbl.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	lbl.offset_left = 14.0
	row.add_child(lbl)
	return row


func _refresh_difficulty_cards() -> void:
	for i in _difficulty_cards.size():
		var card := _difficulty_cards[i]
		var border := card.get_child(0) as PanelContainer
		if border == null:
			continue
		var style := border.get_theme_stylebox("panel") as StyleBoxFlat
		if style == null:
			continue
		var selected := i == _difficulty_index
		style.border_color = COLOR_RED if selected else COLOR_RED_DIM
		style.bg_color = Color(1.0, 0.0, 0.0, 0.25) if selected else COLOR_RED_DIM
		card.scale = Vector2(1.08, 1.08) if selected else Vector2.ONE


func _refresh_weapon_selection() -> void:
	var active := _class_hover
	for i in _class_rows.size():
		var row := _class_rows[i]
		var style := row.get_theme_stylebox("panel") as StyleBoxFlat
		if style == null:
			continue
		var is_hover := i == active and _class_selected < 0
		var is_selected := i == _class_selected
		if is_selected:
			style.bg_color = Color(1.0, 0.84, 0.0, 0.25)
			style.border_color = COLOR_GOLD
			_set_row_text_color(row, COLOR_GOLD)
		elif is_hover:
			style.bg_color = Color(1.0, 0.0, 0.0, 0.22)
			style.border_color = COLOR_RED
			_set_row_text_color(row, COLOR_RED)
		else:
			style.bg_color = Color(1.0, 1.0, 1.0, 0.08)
			style.border_color = COLOR_RED_DIM
			_set_row_text_color(row, Color(0.85, 0.85, 0.85))

	var data: Dictionary = GameState.WEAPON_CLASSES[active]
	_detail_label.text = "[b][font_size=22]%s[/font_size][/b]\n\n%s" % [
		data["name"],
		data["description"],
	]
	_refresh_weapon_icons(data["weapons"])


func _set_row_text_color(row: PanelContainer, col: Color) -> void:
	for child in row.get_children():
		if child is Label:
			(child as Label).add_theme_color_override("font_color", col)


func _refresh_weapon_icons(weapon_names: Array) -> void:
	for child in _weapon_icon_row.get_children():
		child.queue_free()
	for weapon_name in weapon_names:
		var col := VBoxContainer.new()
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		_weapon_icon_row.add_child(col)

		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(96, 96)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var path: String = GameState.WEAPON_ICON_PATHS.get(weapon_name, "")
		if path != "":
			icon.texture = load(path)
		col.add_child(icon)

		var sep := ColorRect.new()
		sep.custom_minimum_size = Vector2(120, 2)
		sep.color = Color(1.0, 0.0, 0.0, 0.55)
		col.add_child(sep)

		var lbl := Label.new()
		lbl.text = weapon_name
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 16)
		lbl.add_theme_color_override("font_color", Color.WHITE)
		col.add_child(lbl)
