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
var _blocker: ColorRect
var _pending: RoosterData
var close_button: Button


func _ready() -> void:
	layer = 10
	add_to_group("modal_screen")
	_game_state = get_node_or_null("/root/GameState")
	add_child(UiStyle.shade())
	var panel := UiStyle.panel(UiStyle.WOOD_800, UiStyle.PURPLE)
	panel.custom_minimum_size = Vector2(780, 0)
	UiStyle.center(panel)
	add_child(panel)
	var box := UiStyle.column(12)
	panel.add_child(box)
	close_button = UiStyle.button("Sair (Esc)", 0, 16)
	close_button.pressed.connect(close)
	box.add_child(UiStyle.header("Mercado Negro", "O único lugar que compra galo", close_button, true))
	box.add_child(UiStyle.paragraph("\"Galo roubado eu pago pouco. Galo de criação, aí a conversa é outra.\"", 16, UiStyle.PURPLE))
	_list = UiStyle.column(10)
	box.add_child(_list)
	_message = UiStyle.paragraph("", 15, UiStyle.GOLD)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_message)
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
		var card := UiStyle.card(UiStyle.WOOD_600, 10)
		var row := UiStyle.row(14)
		card.add_child(row)
		row.add_child(UiStyle.framed(UiStyle.rooster_texture(r), 56))
		var info := UiStyle.column(0)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(UiStyle.label(r.nickname, 20))
		info.add_child(UiStyle.paragraph("%s • %s • %d★" % [r.species.display_name, r.origin_text(), r.stars], 14, UiStyle.SOFT))
		row.add_child(info)
		var price := UiStyle.label("R$ %d" % r.sell_price(), 26, UiStyle.GREEN)
		row.add_child(price)
		var sell := UiStyle.button("Descansando" if r.is_resting(now) else "Vender", 170, 20)
		sell.disabled = r.is_resting(now)
		sell.pressed.connect(ask_sell.bind(r))
		row.add_child(sell)
		_list.add_child(card)


func ask_sell(rooster: RoosterData) -> void:
	if _confirm:
		return
	if rooster.is_resting(_game_state.now()):
		_message.text = "%s está descansando na baia e não pode sair agora." % rooster.nickname
		return
	_pending = rooster
	_blocker = UiStyle.shade(0.45)
	add_child(_blocker)
	_confirm = UiStyle.panel(UiStyle.WOOD_800, UiStyle.PURPLE)
	_confirm.name = "ConfirmPanel"
	UiStyle.center(_confirm)
	add_child(_confirm)
	var box := UiStyle.column(12)
	_confirm.add_child(box)
	var frame := UiStyle.framed(UiStyle.rooster_texture(rooster), 96, UiStyle.PURPLE)
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(frame)
	var q := UiStyle.label("Vender %s por R$%d?" % [rooster.nickname, rooster.sell_price()], 24, UiStyle.GOLD)
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(q)
	var warn := "Você vai ficar sem galo." if _game_state.owned_roosters.size() == 1 else ""
	var note := UiStyle.paragraph(("Não dá para desfazer. " + warn).strip_edges(), 15)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(note)
	var row := UiStyle.row(14, BoxContainer.ALIGNMENT_CENTER)
	box.add_child(row)
	var no := UiStyle.button("Cancelar", 170, 20)
	var yes := UiStyle.button("Vender", 170, 20, "DangerButton")
	yes.name = "Yes"
	row.add_child(no)
	row.add_child(yes)
	yes.pressed.connect(confirm_sell)
	no.pressed.connect(cancel_confirm)
	no.grab_focus.call_deferred()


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
		_blocker.queue_free()
	_confirm = null
	_pending = null


func message_text() -> String:
	return _message.text


func close() -> void:
	closed.emit()
	queue_free()
