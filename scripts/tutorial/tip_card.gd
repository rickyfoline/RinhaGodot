class_name TipCard
extends CanvasLayer
## Dica de primeira vez: um assunto do guia num cartão, com o botão Entendi.

const ICONS := {&"coop": "nest", &"shop": "feed_plus", &"market": "coin", &"missions": "notebook", &"fight": "trophy"}

var topic: GuideTopic
var ok_button: Button


func _ready() -> void:
	name = "TipCard"
	layer = 20
	add_to_group("modal_screen")
	add_child(UiStyle.shade())
	var panel := UiStyle.panel(UiStyle.WOOD_800, UiStyle.BORDER_CREAM, 28)
	panel.custom_minimum_size = Vector2(520, 0)
	UiStyle.center(panel)
	add_child(panel)
	var box := UiStyle.column(14)
	panel.add_child(box)
	var picture := UiStyle.icon(ICONS.get(topic.id, "notebook"), 84)
	picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(picture)
	var labels := [UiStyle.eyebrow("Primeira vez", UiStyle.GREEN), UiStyle.label(topic.title, 28, UiStyle.GOLD),
		UiStyle.paragraph(topic.text, 17, UiStyle.CREAM, 460)]
	for label: Label in labels:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(label)
	ok_button = UiStyle.button("Entendi", 220, 22, "PrimaryButton")
	ok_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok_button.pressed.connect(queue_free)
	box.add_child(ok_button)
	var note := UiStyle.paragraph("Você revê as dicas no Guia do Criador (H)", 13, UiStyle.SOFT)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(note)
	ok_button.grab_focus.call_deferred()
	UiStyle.slide_in(panel)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		queue_free()
	# Nada atrás do cartão reage ao teclado (ex.: M ou Esc da tela de baixo).
	if event is InputEventKey:
		get_viewport().set_input_as_handled()
