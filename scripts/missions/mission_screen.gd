class_name MissionScreen
extends CanvasLayer
## Quadro de Serviços (tecla M): lista de missões, detalhe, Aceitar e Abandonar.

signal closed
## Aceitou ou abandonou: o mundo recria os objetos.
signal mission_changed

const GIVER_PORTRAITS := {"Dona Cida": "cida", "Seu Tonho": "tonho", "Juvenal": "juvenal", "Nhá Rosa": "rosa"}

var _list: VBoxContainer
var _portrait: TextureRect
var _title: Label
var _giver: Label
var _description: Label
var _objective: Label
var _rewards: HBoxContainer
var _status: Label
var _buttons := {}   # id → Button
var _selected: MissionData
var _tick := 0.0
var action_button: Button
var close_button: Button


func _ready() -> void:
	layer = 10
	add_to_group("modal_screen")
	add_child(UiStyle.shade())
	var panel := UiStyle.panel()
	panel.custom_minimum_size = Vector2(980, 540)
	UiStyle.center(panel)
	add_child(panel)
	var box := UiStyle.column(14)
	panel.add_child(box)
	close_button = UiStyle.button("Fechar (Esc)", 0, 16)
	close_button.pressed.connect(close)
	box.add_child(UiStyle.header("Quadro de Serviços",
		"Ganhe dinheiro sem precisar lutar. Cada serviço volta 5 minutos depois de concluído.", close_button))
	var columns := UiStyle.row(20)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(columns)
	_list = UiStyle.column(8)
	columns.add_child(_list)
	var card := UiStyle.card(UiStyle.BORDER_CREAM, 22)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(card)
	var detail := UiStyle.column(12)
	card.add_child(detail)
	var who := UiStyle.row(14)
	detail.add_child(who)
	var frame := UiStyle.framed(null, 70)
	_portrait = frame.get_child(0)
	who.add_child(frame)
	var names := UiStyle.column(0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.add_child(names)
	_title = UiStyle.paragraph("", 24, UiStyle.GOLD)
	_title.add_theme_font_override("font", UiStyle.title_font())
	_giver = UiStyle.paragraph("", 15, UiStyle.SOFT)
	names.add_child(_title)
	names.add_child(_giver)
	_description = UiStyle.paragraph("", 17)
	_objective = UiStyle.paragraph("", 15, UiStyle.BLUE)
	_rewards = UiStyle.row(10)
	_status = UiStyle.paragraph("", 14, UiStyle.ORANGE)
	for node: Control in [_description, _objective, _rewards, _status]:
		detail.add_child(node)
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail.add_child(fill)
	action_button = UiStyle.button("Aceitar", 240, 22, "PrimaryButton")
	action_button.pressed.connect(_on_action)
	action_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	detail.add_child(action_button)
	for mission in MissionLog.catalog():
		var row := UiStyle.button("", 390, 17)
		row.custom_minimum_size.y = 54
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.toggle_mode = true
		row.add_theme_stylebox_override("pressed", UiStyle.box(UiStyle.WOOD_600, UiStyle.GOLD, 3, 16, 14, 0))
		row.add_theme_color_override("font_pressed_color", UiStyle.GOLD)
		row.pressed.connect(select.bind(mission))
		_list.add_child(row)
		_buttons[mission.id] = row
	var first := MissionLog.active()
	select(first if first else MissionLog.catalog()[0])
	Tutorial.show_tip_once(&"missions", self)


func _process(delta: float) -> void:
	_tick += delta
	if _tick >= 1.0:  # Contagem do intervalo.
		_tick = 0.0
		refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("missions"):
		close()
		get_viewport().set_input_as_handled()


func select(mission: MissionData) -> void:
	_selected = mission
	refresh()


func refresh() -> void:
	for mission in MissionLog.catalog():
		var row: Button = _buttons[mission.id]
		var side := "R$%d" % mission.reward_money
		match MissionLog.state_of(mission):
			MissionLog.State.ACTIVE:
				side = "em andamento"
			MissionLog.State.COOLDOWN:
				side = "volta em %s" % UiStyle.clock(MissionLog.cooldown_left(mission))
		row.text = "%s  —  %s" % [mission.title, side]
		row.set_pressed_no_signal(mission == _selected)
	var m := _selected
	var state := MissionLog.state_of(m)
	_title.text = m.title
	_giver.text = "Pedido de %s%s" % [m.giver, "  •  feita %d×" % MissionLog.times_done(m) if MissionLog.times_done(m) > 0 else ""]
	_portrait.texture = UiStyle.portrait_texture(GIVER_PORTRAITS.get(m.giver, "vendor"))
	_description.text = m.description
	_objective.text = MissionLog.objective_text() if state == MissionLog.State.ACTIVE else \
		("Prazo: %d segundos" % roundi(m.time_limit) if m.time_limit > 0.0 else "Sem prazo")
	_fill_rewards(m)
	_status.text = ""
	action_button.disabled = false
	action_button.text = "Aceitar"
	action_button.theme_type_variation = &"PrimaryButton"
	match state:
		MissionLog.State.ACTIVE:
			action_button.text = "Abandonar"
			action_button.theme_type_variation = &"DangerButton"
		MissionLog.State.COOLDOWN:
			action_button.disabled = true
			_status.text = "Serviço feito. Volta em %s." % UiStyle.clock(MissionLog.cooldown_left(m))
		_:
			if MissionLog.active():
				action_button.disabled = true
				_status.text = "Termine ou abandone \"%s\" antes." % MissionLog.active().title


func _fill_rewards(mission: MissionData) -> void:
	for child in _rewards.get_children():
		_rewards.remove_child(child)
		child.queue_free()
	var rewards := [["coin", "R$ %d" % mission.reward_money, UiStyle.GREEN], ["star", "%+d" % mission.reward_reputation, UiStyle.GOLD]]
	if mission.reward_item != &"" and mission.reward_item_amount > 0:
		rewards.append(["corn", "+%d" % mission.reward_item_amount, UiStyle.CREAM])
	for reward in rewards:
		var pill := UiStyle.pill(reward[0], reward[2])
		(pill.find_child("Value", true, false) as Label).text = reward[1]
		_rewards.add_child(pill)


func _on_action() -> void:
	if MissionLog.state_of(_selected) == MissionLog.State.ACTIVE:
		MissionLog.abandon()
		mission_changed.emit()
		refresh()
	elif MissionLog.accept(_selected):
		mission_changed.emit()
		close()


func close() -> void:
	closed.emit()
	queue_free()
