class_name MissionScreen
extends CanvasLayer
## Quadro de Serviços (tecla M): lista de missões, detalhe, Aceitar e Abandonar.

signal closed
## Aceitou ou abandonou: o mundo recria os objetos.
signal mission_changed

var _list: VBoxContainer
var _title: Label
var _giver: Label
var _description: Label
var _objective: Label
var _reward: Label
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
	var panel := UiStyle.panel(Color("3b2616"), Color("ffd35a"))
	panel.custom_minimum_size = Vector2(940, 520)
	UiStyle.center(panel)
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	var heading := UiStyle.label("Quadro de Serviços", 36, Color("ffd35a"))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(heading)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 24)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(columns)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	columns.add_child(_list)
	var detail := VBoxContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.add_theme_constant_override("separation", 12)
	columns.add_child(detail)
	_title = UiStyle.label("", 28, Color("ffd35a"))
	_giver = UiStyle.label("", 18, Color("fff2c0"))
	_description = UiStyle.label("", 20)
	_objective = UiStyle.label("", 18, Color("9fd3ff"))
	_reward = UiStyle.label("", 20, Color("8be673"))
	_status = UiStyle.label("", 18, Color("ffe9a0"))
	for label: Label in [_title, _giver, _description, _objective, _reward, _status]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detail.add_child(label)
	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 16)
	box.add_child(bottom)
	action_button = UiStyle.button("Aceitar", 240, 22)
	action_button.pressed.connect(_on_action)
	close_button = UiStyle.button("Fechar (Esc)", 200, 22)
	close_button.pressed.connect(close)
	bottom.add_child(action_button)
	bottom.add_child(close_button)
	for mission in MissionLog.catalog():
		var row := UiStyle.button("", 390, 18)
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.toggle_mode = true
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
	_giver.text = "Quem pede: %s%s" % [m.giver, "  •  feita %d×" % MissionLog.times_done(m) if MissionLog.times_done(m) > 0 else ""]
	_description.text = m.description
	_objective.text = MissionLog.objective_text() if state == MissionLog.State.ACTIVE else \
		("Prazo: %d segundos" % roundi(m.time_limit) if m.time_limit > 0.0 else "Sem prazo")
	_reward.text = "Recompensa: %s" % m.reward_text()
	_status.text = ""
	action_button.disabled = false
	action_button.text = "Aceitar"
	match state:
		MissionLog.State.ACTIVE:
			action_button.text = "Abandonar"
		MissionLog.State.COOLDOWN:
			action_button.disabled = true
			_status.text = "Serviço feito. Volta em %s." % UiStyle.clock(MissionLog.cooldown_left(m))
		_:
			if MissionLog.active():
				action_button.disabled = true
				_status.text = "Termine ou abandone \"%s\" antes." % MissionLog.active().title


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
