class_name ShopScreen
extends CanvasLayer
## Tela de loja genérica (Fase 6): lista de itens à esquerda, detalhe à direita,
## confirmação de compra e avisos (saldo insuficiente, Bolso cheio).
## Serve para todas as lojas: basta passar outro ShopData.

signal closed

var shop: ShopData

var _game_state: Node
var _list: VBoxContainer
var _picture: TextureRect
var _name: Label
var _desc: Label
var _effect: Label
var _price: Label
var _owned: Label
var _message: Label
var _confirm: PanelContainer
var _blocker: ColorRect
var _selected: ItemData
var _item_buttons: Array[Button] = []
var buy_button: Button
var close_button: Button


func _ready() -> void:
	layer = 10
	add_to_group("modal_screen")  # A pausa não abre por cima (o Esc aqui fecha a tela).
	_game_state = get_node_or_null("/root/GameState")
	add_child(UiStyle.shade())
	var panel := UiStyle.panel()
	panel.custom_minimum_size = Vector2(900, 520)
	UiStyle.center(panel)
	add_child(panel)
	var root_box := UiStyle.column(12)
	panel.add_child(root_box)
	close_button = UiStyle.button("Sair (Esc)", 0, 16)
	close_button.pressed.connect(close)
	root_box.add_child(UiStyle.header(shop.display_name if shop else "Loja", "Comércio do Interior", close_button, true))
	var greeting_row := UiStyle.row(12)
	root_box.add_child(greeting_row)
	greeting_row.add_child(UiStyle.framed(UiStyle.portrait_texture("vendor"), 56))
	var greeting := UiStyle.paragraph(shop.greeting if shop else "", 16)
	greeting.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	greeting.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	greeting_row.add_child(greeting)

	var columns := UiStyle.row(18)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_box.add_child(columns)
	_list = UiStyle.column(10)
	_list.custom_minimum_size = Vector2(440, 0)
	columns.add_child(_list)
	var card := UiStyle.card(UiStyle.BORDER_CREAM, 18)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(card)
	var detail := UiStyle.column(8)
	card.add_child(detail)
	_picture = UiStyle.picture(null, 90)
	_picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	detail.add_child(_picture)
	_name = UiStyle.label("", 24, UiStyle.GOLD)
	_desc = UiStyle.paragraph("", 15)
	_effect = UiStyle.paragraph("", 15, UiStyle.GREEN)
	_price = UiStyle.label("", 22, UiStyle.GREEN)
	_owned = UiStyle.paragraph("", 14, UiStyle.SOFT)
	for l: Label in [_name, _desc, _effect, _price, _owned]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		detail.add_child(l)
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail.add_child(fill)
	buy_button = UiStyle.button("Comprar", 240, 22, "PrimaryButton")
	buy_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	buy_button.pressed.connect(ask_confirm)
	detail.add_child(buy_button)
	_message = UiStyle.paragraph("", 15, UiStyle.GOLD)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root_box.add_child(_message)

	if shop:
		for item in shop.items:
			var b := UiStyle.button("", 440, 18)
			b.custom_minimum_size.y = 58
			b.toggle_mode = true
			b.add_theme_stylebox_override("pressed", UiStyle.box(UiStyle.WOOD_600, UiStyle.GOLD, 3, 16, 8, 0))
			b.add_theme_color_override("font_pressed_color", UiStyle.GOLD)
			b.icon = load("res://art/ui/icons/%s.png" % ItemCatalog.icon_name(item))
			b.expand_icon = true
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.add_theme_constant_override("h_separation", 12)
			b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			b.text = "%s  —  R$%d" % [item.display_name, item.price]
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
	_picture.texture = load("res://art/ui/icons/%s.png" % ItemCatalog.icon_name(_selected))
	_desc.text = _selected.description
	_effect.text = _selected.effect_text()
	_price.text = "Preço: R$%d" % _selected.price
	var money: int = _game_state.money if _game_state else 0
	var owned: int = _game_state.item_count(_selected.id) if _game_state else 0
	_owned.text = "No Bolso: %d  •  Seu dinheiro: R$%d" % [owned, money]
	buy_button.text = "Comprar por R$ %d" % _selected.price
	buy_button.disabled = false


## Pede confirmação antes de comprar (ou avisa por que não dá).
func ask_confirm() -> void:
	if _confirm:
		return
	if _selected == null or _game_state == null:
		return
	var reason := _cannot_buy_reason(_selected)
	if reason != "":
		_message.text = reason
		return
	_blocker = UiStyle.shade(0.45)
	add_child(_blocker)
	_confirm = UiStyle.panel()
	_confirm.name = "ConfirmPanel"
	UiStyle.center(_confirm)
	add_child(_confirm)
	var box := UiStyle.column(12)
	_confirm.add_child(box)
	var picture := UiStyle.icon(ItemCatalog.icon_name(_selected), 84)
	picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(picture)
	var q := UiStyle.label("Comprar %s?" % _selected.display_name, 24, UiStyle.GOLD)
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(q)
	var sum := UiStyle.paragraph("R$ %d  •  sobra R$ %d" % [_selected.price, _game_state.money - _selected.price], 16)
	sum.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sum)
	var row := UiStyle.row(14, BoxContainer.ALIGNMENT_CENTER)
	box.add_child(row)
	var no := UiStyle.button("Cancelar", 170, 20)
	no.name = "No"
	var yes := UiStyle.button("Confirmar", 170, 20, "PrimaryButton")
	yes.name = "Yes"
	row.add_child(no)
	row.add_child(yes)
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
		_blocker.queue_free()
		_confirm = null


func message_text() -> String:
	return _message.text


func close() -> void:
	closed.emit()
	queue_free()
