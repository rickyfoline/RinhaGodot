class_name MarketScreen
extends CanvasLayer
## Mercado Negro: o único lugar que compra galos (GDD).
## Galo roubado vale pouco; galo criado no galinheiro (do ovo) vale mais.
## Galo descansando está preso na baia e não pode ser vendido.

signal closed

var _game_state: Node
var _list: VBoxContainer
var _message: Label
var _confirm: PanelContainer
var _pending: RoosterData
var close_button: Button


func _ready() -> void:
	layer = 10
	add_to_group("modal_screen")
	_game_state = get_node_or_null("/root/GameState")
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.5)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var panel := UiStyle.panel(Color("1e1a24"), Color("8a6fb5"))
	panel.custom_minimum_size = Vector2(760, 0)
	UiStyle.center(panel)
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var title := UiStyle.label("Mercado Negro", 36, Color("d9b8ff"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var greeting := UiStyle.label("\"Galo roubado eu pago pouco. Galo de criação, aí a conversa é outra.\"", 18, Color(1, 1, 1, 0.8))
	greeting.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(greeting)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	box.add_child(_list)
	_message = UiStyle.label("", 18, Color("ffe9a0"))
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_message)
	close_button = UiStyle.button("Sair (Esc)", 200)
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_button.pressed.connect(close)
	box.add_child(close_button)
	refresh()
	Tutorial.show_tip_once(&"market", self)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _confirm:
			cancel_confirm()
		else:
			close()
		get_viewport().set_input_as_handled()


func refresh() -> void:
	for child in _list.get_children():
		child.queue_free()
	if _game_state == null or _game_state.owned_roosters.is_empty():
		_list.add_child(UiStyle.label("Você não tem galo para vender.", 20))
		return
	var now: float = _game_state.now()
	for r: RoosterData in _game_state.owned_roosters:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var info := UiStyle.label("%s (%s, %s) — %d★" % [r.nickname, r.species.display_name, r.origin_text(), r.stars], 20)
		info.custom_minimum_size = Vector2(420, 0)
		row.add_child(info)
		var price := UiStyle.label("R$%d" % r.sell_price(), 22, Color("b8f08a"))
		price.custom_minimum_size = Vector2(80, 0)
		row.add_child(price)
		var sell := UiStyle.button("Descansando" if r.is_resting(now) else "Vender", 170, 20)
		sell.disabled = r.is_resting(now)
		sell.pressed.connect(ask_sell.bind(r))
		row.add_child(sell)
		_list.add_child(row)


func ask_sell(rooster: RoosterData) -> void:
	if rooster.is_resting(_game_state.now()):
		_message.text = "%s está descansando na baia e não pode sair agora." % rooster.nickname
		return
	_pending = rooster
	_confirm = UiStyle.panel(Color("120f16"), Color("d9b8ff"))
	_confirm.name = "ConfirmPanel"
	UiStyle.center(_confirm)
	add_child(_confirm)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	_confirm.add_child(box)
	var warn := "\nVocê vai ficar sem galo." if _game_state.owned_roosters.size() == 1 else ""
	box.add_child(UiStyle.label("Vender %s por R$%d?%s" % [rooster.nickname, rooster.sell_price(), warn], 22))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	var yes := UiStyle.button("Sim", 150)
	yes.name = "Yes"
	var no := UiStyle.button("Não", 150)
	row.add_child(yes)
	row.add_child(no)
	yes.pressed.connect(confirm_sell)
	no.pressed.connect(cancel_confirm)


func is_confirming() -> bool:
	return _confirm != null


func confirm_sell() -> int:
	var rooster := _pending
	cancel_confirm()
	if rooster == null or _game_state == null or not _game_state.owned_roosters.has(rooster):
		return 0
	var price := rooster.sell_price()
	_game_state.remove_rooster(rooster)
	_game_state.money += price
	Sounds.play(&"buy")
	_message.text = "Vendeu %s por R$%d." % [rooster.nickname, price]
	refresh()
	return price


func cancel_confirm() -> void:
	if _confirm:
		_confirm.queue_free()
	_confirm = null
	_pending = null


func message_text() -> String:
	return _message.text


func close() -> void:
	closed.emit()
	queue_free()
