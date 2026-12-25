class_name ShopScreen
extends CanvasLayer
## Tela de loja genérica (Fase 6): lista de itens à esquerda, detalhe à direita,
## confirmação de compra e avisos (saldo insuficiente, Bolso cheio).
## Serve para todas as lojas: basta passar outro ShopData.

signal closed

var shop: ShopData

var _game_state: Node
var _list: VBoxContainer
var _name: Label
var _desc: Label
var _effect: Label
var _price: Label
var _owned: Label
var _message: Label
var _confirm: PanelContainer
var _selected: ItemData
var _item_buttons: Array[Button] = []
var buy_button: Button
var close_button: Button


func _ready() -> void:
	layer = 10
	add_to_group("modal_screen")  # A pausa não abre por cima (o Esc aqui fecha a tela).
	_game_state = get_node_or_null("/root/GameState")
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.45)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)

	var panel := _panel(Color("2f3a1e"), Color("9fc26a"))
	panel.custom_minimum_size = Vector2(820, 470)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(panel)
	var root_box := VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 12)
	panel.add_child(root_box)
	var title := _label(34, Color("ffe9a0"))
	title.text = shop.display_name if shop else "Loja"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root_box.add_child(title)
	var greeting := _label(18, Color(1, 1, 1, 0.8))
	greeting.text = shop.greeting if shop else ""
	greeting.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root_box.add_child(greeting)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 18)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_box.add_child(columns)
	_list = VBoxContainer.new()
	_list.custom_minimum_size = Vector2(320, 0)
	_list.add_theme_constant_override("separation", 8)
	columns.add_child(_list)
	var detail := VBoxContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.add_theme_constant_override("separation", 8)
	columns.add_child(detail)
	_name = _label(26, Color("ffd35a"))
	_desc = _label(18, Color.WHITE)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_effect = _label(18, Color("b8f08a"))
	_effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_price = _label(22, Color("ffe9a0"))
	_owned = _label(18, Color(1, 1, 1, 0.75))
	for l in [_name, _desc, _effect, _price, _owned]:
		detail.add_child(l)

	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 14)
	root_box.add_child(bottom)
	buy_button = _button("Comprar")
	close_button = _button("Sair (Esc)")
	bottom.add_child(buy_button)
	bottom.add_child(close_button)
	buy_button.pressed.connect(ask_confirm)
	close_button.pressed.connect(close)
	_message = _label(18, Color("ffe9a0"))
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root_box.add_child(_message)

	if shop:
		for item in shop.items:
			var b := _button("%s  —  R$%d" % [item.display_name, item.price])
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.toggle_mode = true
			b.pressed.connect(select.bind(item))
			_list.add_child(b)
			_item_buttons.append(b)
		if not shop.items.is_empty():
			select(shop.items[0])
	_refresh_detail()
	Tutorial.show_tip_once(&"shop", self)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _confirm:
			cancel_confirm()
		else:
			close()
		get_viewport().set_input_as_handled()


func _panel(bg: Color, border: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(4)
	style.set_corner_radius_all(14)
	style.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", style)
	return panel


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
	b.custom_minimum_size = Vector2(150, 44)
	b.add_theme_font_size_override("font_size", 20)
	return b


func select(item: ItemData) -> void:
	_selected = item
	for i in _item_buttons.size():
		_item_buttons[i].button_pressed = shop.items[i] == item
	_message.text = ""
	_refresh_detail()


func selected_item() -> ItemData:
	return _selected


func _refresh_detail() -> void:
	if _selected == null:
		_name.text = "Nada à venda"
		buy_button.disabled = true
		return
	_name.text = _selected.display_name
	_desc.text = _selected.description
	_effect.text = _selected.effect_text()
	_price.text = "Preço: R$%d" % _selected.price
	var money: int = _game_state.money if _game_state else 0
	var owned: int = _game_state.item_count(_selected.id) if _game_state else 0
	_owned.text = "No Bolso: %d  •  Seu dinheiro: R$%d" % [owned, money]
	buy_button.disabled = false


## Pede confirmação antes de comprar (ou avisa por que não dá).
func ask_confirm() -> void:
	if _selected == null or _game_state == null:
		return
	var reason := _cannot_buy_reason(_selected)
	if reason != "":
		_message.text = reason
		return
	_confirm = _panel(Color("1f160c"), Color("ffd35a"))
	_confirm.name = "ConfirmPanel"
	_confirm.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_confirm.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_confirm.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(_confirm)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	_confirm.add_child(box)
	var q := _label(24, Color.WHITE)
	q.text = "Comprar %s por R$%d?" % [_selected.display_name, _selected.price]
	box.add_child(q)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	var yes := _button("Sim")
	yes.name = "Yes"
	var no := _button("Não")
	no.name = "No"
	row.add_child(yes)
	row.add_child(no)
	yes.pressed.connect(confirm_buy)
	no.pressed.connect(cancel_confirm)
	yes.grab_focus.call_deferred()


func _cannot_buy_reason(item: ItemData) -> String:
	if _game_state.reputation < item.min_reputation:
		return "Precisa de reputação %d para comprar isso." % item.min_reputation
	if _game_state.money < item.price:
		return "Saldo insuficiente: faltam R$%d." % (item.price - _game_state.money)
	if _game_state.item_count(item.id) == 0 and _game_state.inventory.size() >= _game_state.inventory_capacity:
		return "Bolso cheio: só cabem %d tipos de item." % _game_state.inventory_capacity
	return ""


func is_confirming() -> bool:
	return _confirm != null


func confirm_buy() -> bool:
	cancel_confirm()
	if _selected == null or _game_state == null:
		return false
	var reason := _cannot_buy_reason(_selected)
	if reason != "":
		_message.text = reason
		Sounds.play(&"error")
		return false
	Sounds.play(&"buy")
	_game_state.money -= _selected.price
	_game_state.add_item(_selected.id)
	_message.text = "Comprou %s. Agora tem %d no Bolso." % [_selected.display_name, _game_state.item_count(_selected.id)]
	_refresh_detail()
	return true


func cancel_confirm() -> void:
	if _confirm:
		_confirm.queue_free()
		_confirm = null


func message_text() -> String:
	return _message.text


func close() -> void:
	closed.emit()
	queue_free()
