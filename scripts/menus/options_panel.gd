class_name OptionsPanel
extends PanelContainer
## Painel de Opções (menu principal e pausa): volume de música e efeitos,
## tela cheia e resolução. Cada mudança aplica na hora e grava em user://settings.cfg.

signal closed

var music_slider: HSlider
var sfx_slider: HSlider
var fullscreen_check: Button
var resolution_option: OptionButton
var tips_check: Button


func _init() -> void:
	add_theme_stylebox_override("panel", UiStyle.box(UiStyle.WOOD_800, UiStyle.BORDER_CREAM, 4, 22, 28))
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	var settings := get_node_or_null("/root/Settings")
	var box := UiStyle.column(12)
	add_child(box)
	var title := UiStyle.label("Opções", 36, UiStyle.GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	_section(box, "Áudio")
	music_slider = _slider_row(box, "Música", settings.music_volume if settings else 0.8)
	sfx_slider = _slider_row(box, "Efeitos", settings.sfx_volume if settings else 0.8)
	_section(box, "Vídeo")
	var row := _row(box, "Tela cheia")
	fullscreen_check = _toggle(settings.fullscreen if settings else false, "Ligada", "Desligada")
	row.add_child(fullscreen_check)
	var res_row := _row(box, "Resolução")
	resolution_option = OptionButton.new()
	resolution_option.custom_minimum_size = Vector2(230, 46)
	resolution_option.add_theme_font_size_override("font_size", 20)
	for r in (settings.RESOLUTIONS if settings else [Vector2i(1280, 720)]):
		resolution_option.add_item("%d × %d" % [r.x, r.y])
	resolution_option.selected = settings.resolution_index if settings else 0
	res_row.add_child(resolution_option)
	_section(box, "Ajuda")
	var tips_row := _row(box, "Dicas na tela")
	tips_check = _toggle(settings.tips if settings else true, "Ligadas", "Desligadas")
	tips_row.add_child(tips_check)
	var back := UiStyle.button("Voltar", 220, 22, "PrimaryButton")
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(back)
	music_slider.value_changed.connect(func(v: float) -> void: _change("music_volume", v))
	sfx_slider.value_changed.connect(func(v: float) -> void: _change("sfx_volume", v))
	fullscreen_check.toggled.connect(func(on: bool) -> void: _change("fullscreen", on))
	resolution_option.item_selected.connect(func(i: int) -> void: _change("resolution_index", i))
	tips_check.toggled.connect(func(on: bool) -> void: _change("tips", on))
	back.pressed.connect(close)
	back.grab_focus.call_deferred()


## Botão liga/desliga com o estado escrito.
func _toggle(on: bool, text_on: String, text_off: String) -> Button:
	var b := UiStyle.button("", 230, 20)
	b.custom_minimum_size.y = 46
	b.toggle_mode = true
	b.button_pressed = on
	var update := func(value: bool) -> void: b.text = ("✓ " + text_on) if value else text_off
	b.toggled.connect(update)
	update.call(on)
	return b


func _section(box: VBoxContainer, title: String) -> void:
	var label := UiStyle.eyebrow(title, UiStyle.SOFT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(label)


func _row(box: VBoxContainer, title: String) -> HBoxContainer:
	var row := UiStyle.row(12)
	box.add_child(row)
	var l := UiStyle.paragraph(title, 17)
	l.custom_minimum_size = Vector2(150, 0)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	return row


func _slider_row(box: VBoxContainer, title: String, value: float) -> HSlider:
	var row := _row(box, title)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = value
	slider.custom_minimum_size = Vector2(260, 32)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	var percent := UiStyle.label("%d%%" % roundi(value * 100), 15)
	percent.custom_minimum_size = Vector2(48, 0)
	slider.value_changed.connect(func(v: float) -> void: percent.text = "%d%%" % roundi(v * 100))
	row.add_child(percent)
	return slider


func _change(key: String, value: Variant) -> void:
	var settings := get_node_or_null("/root/Settings")
	if settings == null:
		return
	settings.set(key, value)
	settings.apply()
	settings.save_settings()


func close() -> void:
	closed.emit()
	queue_free()
