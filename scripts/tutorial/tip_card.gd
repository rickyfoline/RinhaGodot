class_name TipCard
extends CanvasLayer
## Dica de primeira vez: um assunto do guia num cartão, com o botão Entendi.

var topic: GuideTopic
var ok_button: Button


func _ready() -> void:
	name = "TipCard"
	layer = 20
	add_to_group("modal_screen")
	add_child(UiStyle.shade())
	var panel := UiStyle.panel(Color("fff2c0"), Color("c9a46a"), 28)
	panel.custom_minimum_size = Vector2(640, 0)
	UiStyle.center(panel)
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	panel.add_child(box)
	for entry in [[topic.title, 32], [topic.text, 21]]:
		var label := UiStyle.label(entry[0], entry[1], Color("3b2616"))
		label.add_theme_constant_override("outline_size", 0)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(label)
	ok_button = UiStyle.button("Entendi", 200, 22)
	ok_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok_button.pressed.connect(queue_free)
	box.add_child(ok_button)
	ok_button.grab_focus.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		queue_free()
	# Nada atrás do cartão reage ao teclado (ex.: M ou Esc da tela de baixo).
	if event is InputEventKey:
		get_viewport().set_input_as_handled()
