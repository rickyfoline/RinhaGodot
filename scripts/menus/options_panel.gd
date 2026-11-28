class_name OptionsPanel
extends PanelContainer
## Painel de Opções (menu principal e pausa): volume de música e efeitos,
## tela cheia e resolução. Cada mudança aplica na hora e grava em user://settings.cfg.

signal closed

var music_slider: HSlider
var sfx_slider: HSlider
var fullscreen_check: CheckButton
var resolution_option: OptionButton


func _init() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("3b2616")
	style.border_color = Color("c9a46a")
	style.set_border_width_all(4)
	style.set_corner_radius_all(16)
	style.set_content_margin_all(26)
	add_theme_stylebox_override("panel", style)
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	var settings := get_node_or_null("/root/Settings")
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	add_child(box)
	var title := UiStyle.label("Opções", 36, Color("ffd35a"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	music_slider = _slider_row(box, "Música", settings.music_volume if settings else 0.8)
	sfx_slider = _slider_row(box, "Efeitos", settings.sfx_volume if settings else 0.8)
	var row := HBoxContainer.new()
	box.add_child(row)
	var fl := UiStyle.label("Tela cheia", 22)
	fl.custom_minimum_size = Vector2(160, 0)
	row.add_child(fl)
	fullscreen_check = CheckButton.new()
	fullscreen_check.button_pressed = settings.fullscreen if settings else false
	row.add_child(fullscreen_check)
	var res_row := HBoxContainer.new()
	box.add_child(res_row)
	var rl := UiStyle.label("Resolução", 22)
	rl.custom_minimum_size = Vector2(160, 0)
	res_row.add_child(rl)
	resolution_option = OptionButton.new()
	resolution_option.add_theme_font_size_override("font_size", 20)
	for r in (settings.RESOLUTIONS if settings else [Vector2i(1280, 720)]):
		resolution_option.add_item("%d × %d" % [r.x, r.y])
	resolution_option.selected = settings.resolution_index if settings else 0
	res_row.add_child(resolution_option)
	var back := UiStyle.button("Voltar")
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(back)
	music_slider.value_changed.connect(func(v: float) -> void: _change("music_volume", v))
	sfx_slider.value_changed.connect(func(v: float) -> void: _change("sfx_volume", v))
	fullscreen_check.toggled.connect(func(on: bool) -> void: _change("fullscreen", on))
	resolution_option.item_selected.connect(func(i: int) -> void: _change("resolution_index", i))
	back.pressed.connect(close)
	back.grab_focus.call_deferred()


func _slider_row(box: VBoxContainer, title: String, value: float) -> HSlider:
	var row := HBoxContainer.new()
	box.add_child(row)
	var l := UiStyle.label(title, 22)
	l.custom_minimum_size = Vector2(160, 0)
	row.add_child(l)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = value
	slider.custom_minimum_size = Vector2(280, 32)
	row.add_child(slider)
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
