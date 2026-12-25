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
	var box := UiStyle.column(14)
	panel.add_child(box)
	close_button = UiStyle.button("Fechar (Esc)", 0, 16)
	close_button.pressed.connect(close)
	box.add_child(UiStyle.header("Guia do Criador", "", close_button))
	var columns := UiStyle.row(20)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(columns)
	var list := UiStyle.column(8)
	columns.add_child(list)
	var card := UiStyle.card(UiStyle.BORDER_CREAM, 22)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(card)
	var detail := UiStyle.column(12)
	card.add_child(detail)
	_title = UiStyle.label("", 24, UiStyle.GOLD)
	_text = UiStyle.paragraph("", 17)
	detail.add_child(_title)
	detail.add_child(_text)
	for i in Tutorial.topics().size():
		var row := UiStyle.button(Tutorial.topics()[i].title, 260, 18)
		row.custom_minimum_size.y = 46
		row.pressed.connect(select.bind(i))
		list.add_child(row)
		_rows.append(row)
	restart_button = UiStyle.button("Refazer tutorial", 260, 18)
	restart_button.pressed.connect(func() -> void: Tutorial.restart(); close())
	list.add_child(UiStyle.spacer())
	list.add_child(restart_button)
	select(0)
	close_button.grab_focus.call_deferred()


func select(index: int) -> void:
	for i in _rows.size():
		_rows[i].theme_type_variation = &"PrimaryButton" if i == index else &""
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
