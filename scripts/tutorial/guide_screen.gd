class_name GuideScreen
extends CanvasLayer
## Guia do Criador (tecla H ou menu de pausa): todos os assuntos, para rever quando quiser.

signal closed

var _title: Label
var _text: Label
var _rows: Array[Button] = []
var restart_button: Button
var close_button: Button


func _ready() -> void:
	layer = 70  # Também abre por cima da pausa.
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("modal_screen")
	add_child(UiStyle.shade())
	var panel := UiStyle.panel()
	panel.custom_minimum_size = Vector2(940, 520)
	UiStyle.center(panel)
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	var heading := UiStyle.label("Guia do Criador", 36, Color("ffd35a"))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(heading)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 24)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(columns)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	columns.add_child(list)
	var detail := VBoxContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.add_theme_constant_override("separation", 12)
	columns.add_child(detail)
	_title = UiStyle.label("", 28, Color("ffd35a"))
	_text = UiStyle.label("", 20)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.add_child(_title)
	detail.add_child(_text)
	for i in Tutorial.topics().size():
		var row := UiStyle.button(Tutorial.topics()[i].title, 280, 18)
		row.custom_minimum_size.y = 46
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.toggle_mode = true
		row.pressed.connect(select.bind(i))
		list.add_child(row)
		_rows.append(row)
	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 16)
	box.add_child(bottom)
	restart_button = UiStyle.button("Refazer tutorial", 240, 20)
	restart_button.pressed.connect(func() -> void: Tutorial.restart(); close())
	close_button = UiStyle.button("Fechar (Esc)", 200, 20)
	close_button.pressed.connect(close)
	bottom.add_child(restart_button)
	bottom.add_child(close_button)
	select(0)
	close_button.grab_focus.call_deferred()


func select(index: int) -> void:
	for i in _rows.size():
		_rows[i].set_pressed_no_signal(i == index)
	_title.text = Tutorial.topics()[index].title
	_text.text = Tutorial.topics()[index].text


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("guide"):
		close()
	if event is InputEventKey:
		get_viewport().set_input_as_handled()


func close() -> void:
	closed.emit()
	queue_free()
