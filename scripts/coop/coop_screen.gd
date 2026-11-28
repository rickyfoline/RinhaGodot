class_name CoopScreen
extends CanvasLayer
## Tela do Galinheiro (Fase 8), aberta pelo galinheiro do quintal.
## MVP: 1 slot, o galo que vai para a luta (GameState.owned_roosters[0]).
## Mostra saciedade, cansaço e desgaste; deixa alimentar com ração do Bolso e descansar.

signal closed

var rules: CoopRules
var hunger_max_penalty := 0.3

var _game_state: Node
var _title: Label
var _info: Label
var _stats: Label
var _message: Label
var _bars := {}  # nome -> ProgressBar
var feed_button: Button
var rest_button: Button
var heal_button: Button
var close_button: Button


func _ready() -> void:
	layer = 10
	add_to_group("modal_screen")  # A pausa não abre por cima (o Esc aqui fecha a tela).
	_game_state = get_node_or_null("/root/GameState")
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.45)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(720, 0)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var style := StyleBoxFlat.new()
	style.bg_color = Color("3b2616")
	style.border_color = Color("c9a46a")
	style.set_border_width_all(4)
	style.set_corner_radius_all(14)
	style.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	_title = _label(34, Color("ffd35a"))
	_title.text = "Galinheiro"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title)
	_info = _label(22, Color("fff2c0"))
	box.add_child(_info)
	for entry in [["satiety", "Saciedade", Color("6cc24a")], ["tiredness", "Cansaço", Color("f0a030")], ["wear", "Desgaste", Color("b0503a")]]:
		box.add_child(_bar_row(entry[0], entry[1], entry[2]))
	_stats = _label(18, Color(1, 1, 1, 0.85))
	box.add_child(_stats)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	box.add_child(buttons)
	feed_button = _button("Alimentar")
	rest_button = _button("Descansar")
	heal_button = _button("Vitamina")
	close_button = _button("Fechar (Esc)")
	heal_button.pressed.connect(use_heal)
	for b in [feed_button, rest_button, heal_button, close_button]:
		buttons.add_child(b)
	feed_button.pressed.connect(feed)
	rest_button.pressed.connect(rest)
	close_button.pressed.connect(close)
	_message = _label(18, Color("ffe9a0"))
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_message)
	refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _label(size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("1a1008"))
	label.add_theme_constant_override("outline_size", 6)
	return label


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(130, 46)
	b.add_theme_font_size_override("font_size", 20)
	return b


func _bar_row(key: String, title: String, color: Color) -> Control:
	var row := HBoxContainer.new()
	var name_label := _label(20, Color.WHITE)
	name_label.text = title
	name_label.custom_minimum_size = Vector2(120, 0)
	row.add_child(name_label)
	var bar := ProgressBar.new()
	bar.max_value = 100
	bar.custom_minimum_size = Vector2(300, 24)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(6)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0, 0, 0, 0.45)
	back.set_corner_radius_all(6)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", back)
	row.add_child(bar)
	var value_label := _label(20, Color.WHITE)
	value_label.custom_minimum_size = Vector2(56, 0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value_label)
	_bars[key] = [bar, value_label]
	return row


## O galo do slot (o que luta).
func rooster() -> RoosterData:
	if _game_state == null or _game_state.owned_roosters.is_empty():
		return null
	return _game_state.owned_roosters[0]


func feed_count() -> int:
	if _game_state == null or rules == null or rules.feed_item == null:
		return 0
	return _game_state.item_count(rules.feed_item.id)


func refresh() -> void:
	var r := rooster()
	if r == null:
		_info.text = "Slot vazio: você não tem galo."
		feed_button.disabled = true
		rest_button.disabled = true
		return
	var stars := "★".repeat(r.stars) if r.stars > 0 else "sem estrelas"
	_info.text = "Slot 1: %s (%s, %s)" % [r.nickname, r.species.display_name if r.species else "?", stars]
	for key in _bars:
		var value: float = r.get(key)
		_bars[key][0].value = value
		_bars[key][1].text = str(roundi(value))
	var perf := roundi(r.performance(hunger_max_penalty) * 100.0)
	var s := r.stats
	_stats.text = "Fadiga %d/100 — %s\nDesempenho na luta: %d%%  •  Vida %d  •  Força %d  •  Precisão %d%%" % [
		roundi(r.fatigue()), "pronto para lutar" if r.can_fight() else "EXAUSTO, não pode lutar",
		perf, roundi(s.health), roundi(s.strength), roundi(s.accuracy)]
	var feed_name := rules.feed_item.display_name if rules and rules.feed_item else "Ração"
	feed_button.text = "Alimentar (%s ×%d)" % [feed_name, feed_count()]
	feed_button.disabled = feed_count() <= 0 or r.satiety >= 99.5
	rest_button.disabled = r.tiredness <= 0.01
	var heal := ItemCatalog.first_owned(_game_state, ItemData.Kind.HEAL)
	heal_button.text = "%s ×%d" % [heal.display_name if heal else "Vitamina", _game_state.item_count(heal.id) if heal else 0]
	heal_button.disabled = heal == null or r.tiredness <= 0.01 or _game_state.heal_uses_left <= 0


func feed() -> void:
	var r := rooster()
	if r == null or rules == null or rules.feed_item == null:
		return
	if r.satiety >= 99.5:
		_message.text = "%s está de papo cheio." % r.nickname
	elif not _game_state.remove_item(rules.feed_item.id):
		_message.text = "Sem %s no Bolso. Compre na Loja Agro." % rules.feed_item.display_name
	else:
		var gained := r.feed(rules.feed_item.satiety_gain)
		_message.text = "%s comeu: saciedade +%d." % [r.nickname, roundi(gained)]
	refresh()


func rest() -> void:
	var r := rooster()
	if r == null or rules == null:
		return
	var recovered := r.rest(rules.rest_recovery, rules.rest_satiety_cost)
	_message.text = "%s descansou: cansaço −%d, saciedade −%d." % [r.nickname, roundi(recovered), roundi(rules.rest_satiety_cost)]
	refresh()


## Usa uma cura do Bolso (até 2 entre as lutas).
func use_heal() -> void:
	_message.text = ItemCatalog.use_heal(_game_state, rooster())
	refresh()


func message_text() -> String:
	return _message.text


func close() -> void:
	closed.emit()
	queue_free()
