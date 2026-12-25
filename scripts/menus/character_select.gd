class_name CharacterSelect
extends Control
## Escolha de personagem (Fase 1): um card por CharacterOption em res://data/characters/.
## Escolher abre a intro curta do personagem (Voltar / Começar). Começar cria o jogo novo,
## grava o save e abre o mundo.

const MAIN_MENU := "res://ui/main_menu.tscn"
const HUB := "res://scenes/world/hub.tscn"

var options: Array[CharacterOption] = []
var cards: Array[Control] = []
var chosen: CharacterOption

var _cards_root: Control
var _intro: PanelContainer


func _ready() -> void:
	var money_hud := get_node_or_null("/root/MoneyHud")
	if money_hud:
		money_hud.visible = false
	add_child(MenuBackdrop.new())
	add_child(UiStyle.shade(0.5))

	_cards_root = VBoxContainer.new()
	_cards_root.add_theme_constant_override("separation", 12)
	UiStyle.center(_cards_root)
	add_child(_cards_root)
	var title := UiStyle.label("Quem é você?", 40, UiStyle.GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cards_root.add_child(title)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 36)
	_cards_root.add_child(row)
	options = CharacterOption.all_options()
	for option in options:
		var card := _make_card(option)
		row.add_child(card)
		cards.append(card)
	var back := UiStyle.button("Voltar ao menu", 240)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func() -> void: get_tree().change_scene_to_file(MAIN_MENU))
	_cards_root.add_child(back)


func _make_card(option: CharacterOption) -> Control:
	var recommended := option.starter_species != null
	var card := UiStyle.panel(UiStyle.WOOD_800, UiStyle.GOLD if recommended else UiStyle.BORDER_CREAM, 18)
	card.name = String(option.id)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	card.add_child(box)
	# Personagem em 3D girando.
	var view := SubViewportContainer.new()
	view.stretch = true
	view.custom_minimum_size = Vector2(300, 230)
	box.add_child(view)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_2X
	view.add_child(vp)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, -25, 0)
	vp.add_child(sun)
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff2e0")
	env.ambient_light_energy = 0.5
	env_node.environment = env
	vp.add_child(env_node)
	var character := VoxelCharacter.new()
	character.name = "Character"
	vp.add_child(character)
	character.look = option.look
	var cam := Camera3D.new()
	cam.fov = 40
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.0, 3.4), Vector3(0, 0.85, 0))

	var name_label := UiStyle.label(option.display_name, 30, UiStyle.GOLD)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(name_label)
	var tag := UiStyle.paragraph(option.tagline, 15, UiStyle.CREAM, 300)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(tag)
	var pills := UiStyle.row(10, BoxContainer.ALIGNMENT_CENTER)
	for entry in [["coin", "R$ %d" % option.starting_money, UiStyle.GREEN], ["star", str(option.starting_reputation), UiStyle.GOLD]]:
		var pill := UiStyle.pill(entry[0], entry[2])
		(pill.find_child("Value", true, false) as Label).text = entry[1]
		pills.add_child(pill)
	box.add_child(pills)
	var rooster := "Começa com o galo %s" % option.starter_nickname if recommended else "Precisa roubar o primeiro galo"
	for label: Label in [UiStyle.paragraph(rooster, 15),
			UiStyle.eyebrow("Recomendado para começar" if recommended else "Mais difícil",
				UiStyle.GREEN if recommended else UiStyle.ORANGE)]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(label)
	var pick := UiStyle.button("Escolher", 260, 22, "PrimaryButton" if recommended else "")
	pick.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pick.pressed.connect(choose.bind(option))
	box.add_child(pick)
	return card


func _process(delta: float) -> void:
	for card in cards:
		var c := card.find_child("Character", true, false) as Node3D
		if c:
			c.rotation.y += delta * 0.7


## Escolheu um personagem: mostra a intro.
func choose(option: CharacterOption) -> void:
	chosen = option
	_cards_root.visible = false
	_intro = UiStyle.panel()
	_intro.name = "Intro"
	_intro.custom_minimum_size = Vector2(760, 0)
	UiStyle.center(_intro)
	add_child(_intro)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	_intro.add_child(box)
	var title := UiStyle.label(option.display_name, 40, UiStyle.GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var text := UiStyle.paragraph(option.intro_text, 18, UiStyle.CREAM, 700)
	box.add_child(text)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	box.add_child(row)
	var back := UiStyle.button("Voltar", 200)
	var go := UiStyle.button("Começar", 240, 22, "PrimaryButton")
	row.add_child(back)
	row.add_child(go)
	back.pressed.connect(back_to_cards)
	go.pressed.connect(begin)
	_focus.call_deferred(go)


func _focus(control: Control) -> void:
	if is_instance_valid(control) and control.is_inside_tree():
		control.grab_focus()


func back_to_cards() -> void:
	if _intro:
		_intro.queue_free()
		_intro = null
	chosen = null
	_cards_root.visible = true


## Começa o jogo novo com o personagem escolhido e abre o mundo.
func begin() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null or chosen == null:
		return
	gs.start_new_game(chosen)
	var save := get_node_or_null("/root/SaveManager")
	if save:
		save.save_game()
	Hub.spawn_point = &"start"
	get_tree().change_scene_to_file(HUB)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _intro:
			back_to_cards()
		else:
			get_tree().change_scene_to_file(MAIN_MENU)
		get_viewport().set_input_as_handled()
