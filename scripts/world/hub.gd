class_name Hub
extends Node3D
## O mundo (HUB) do MVP, montado por código em cubos voxel.
## Quatro zonas ligadas por estradas de terra:
##   • Quintal (sul): sua casa e o galinheiro, onde você cuida dos galos.
##   • Bairro (oeste): casinhas e vizinhos (no futuro dá para roubar galos e perder reputação).
##   • Comércio (leste): Loja Agro, Buteco e Banca.
##   • Fazenda (norte): o celeiro e a arena de rinha.
## Cada porta/vizinho é um Interactable. O que ainda não existe mostra "em breve".
## Vizinhos, Buteco e Celeiro dão missões (MissionRunner).

## Onde o jogador aparece quando a cena abre (&"start", &"coop" ou &"arena").
## A arena preenche isto antes de voltar ao mundo.
static var spawn_point: StringName = &"start"
## Voltando da arena pelo botão "Ver serviços": abre o Quadro ao chegar.
static var open_missions_on_arrival := false

const ARENA_SCENE := "res://scenes/combat/match_arena.tscn"

## Arena da fazenda (a única do MVP).
@export var farm_arena: ArenaData
## Personagem usado quando o mundo abre sem jogo começado (testes, F6 no editor).
@export var default_character: CharacterOption
## Visual dos vizinhos (base; as cores variam por vizinho).
@export var neighbor_look: CharacterLook
## Números do galinheiro (ração, descanso).
@export var coop_rules: CoopRules
## Regras da luta (para mostrar o efeito da fome no galinheiro).
@export var match_rules: MatchRules
## Estoque da Loja Agro (Fase 6).
@export var farm_store: ShopData
@export var world_seed: int = 11
## false nos testes: não lê nem grava o save do jogador.
@export var use_save: bool = true

## Pontos de chegada (posição, para onde olha em radianos).
const SPAWNS := {
	&"start": [Vector3(0, 0.1, 21.5), PI],
	&"coop": [Vector3(-3.0, 0.1, 21.0), PI],
	&"arena": [Vector3(6, 0.1, -18.5), 0.0],
}

var interactables: Array[Interactable] = []
## Tela do galinheiro aberta (null = fechada).
var coop_screen: CoopScreen
## Tela de loja aberta (null = fechada).
var shop_screen: ShopScreen
## Mercado Negro aberto (null = fechado).
var market_screen: MarketScreen
## Conversa, quadro de missões ou guia aberto (null = fechado).
var overlay: CanvasLayer
## Missões no mundo: objetos, prazo e sinais.
var missions: MissionRunner
## Nome de quem dá missão → posição.
var giver_positions := {}
## Saco de ração do quintal: E põe as rações no Bolso (1 vez por jogo). null depois de pego.
var feed_sack: Interactable
## Galos que dá para carregar no colo (os do jogador e os dos vizinhos).
var carriable_roosters: Array[Grabbable] = []

## Onde soltar o galo roubado para guardar no galinheiro.
const COOP_DROP_POINT := Vector3(-4.2, 0, 22.5)
const COOP_DROP_RADIUS := 2.6
const FEED_SACK_ITEM := &"feed_corn"
const FEED_SACK_AMOUNT := 3

var _rng := RandomNumberGenerator.new()
var _xforms: Array[Transform3D] = []
var _colors := PackedColorArray()
var _solids: StaticBody3D
var _material: StandardMaterial3D

@onready var player: Player = $Player
@onready var hud: HubHud = $HubHud


func _ready() -> void:
	_rng.seed = world_seed
	_ensure_game_started()
	_build_world()
	var arrived_at_coop := spawn_point == &"coop"
	if open_missions_on_arrival:
		open_missions_on_arrival = false
		open_missions.call_deferred()
	_place_player()
	player.interactable_changed.connect(hud.show_prompt)
	player.drop_handler = _on_player_drop
	player.grab_filter = _can_grab
	player.carried_changed.connect(func(_item: Grabbable) -> void: _refresh_carry_prompt())
	_start_missions()
	hud.refresh(_game_state(), farm_arena)
	var money_hud := get_node_or_null("/root/MoneyHud")
	if money_hud:
		money_hud.visible = true
	_autosave()
	if arrived_at_coop:
		open_coop.call_deferred()  # "Voltar ao galinheiro" na luta já abre a tela do galinheiro.


func _process(_delta: float) -> void:
	if player.carrying:
		_refresh_carry_prompt()
	_watch_tutorial_moves()
	_refresh_trackers()
	_refresh_name_tags()


func _unhandled_input(event: InputEvent) -> void:
	if is_screen_open():
		return
	if event.is_action_pressed("map"):
		hud.minimap.big = not hud.minimap.big
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("missions"):
		open_missions()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("guide"):
		open_guide()
		get_viewport().set_input_as_handled()


func is_screen_open() -> bool:
	return coop_screen != null or shop_screen != null or market_screen != null or overlay != null


# --- Missões e tutorial --------------------------------------------------------

func _start_missions() -> void:
	missions = MissionRunner.new()
	missions.name = "Missions"
	add_child(missions)
	missions.message.connect(hud.toast)
	missions.finished.connect(_on_mission_finished)
	missions.time_up.connect(_on_mission_time_up)
	missions.setup(player, giver_positions)
	hud.waypoint.player = player
	hud.minimap.player = player
	hud.minimap.missions = missions
	hud.minimap.places = places
	hud.skip_tutorial_pressed.connect(Tutorial.skip)
	var gs := _game_state()
	if gs:
		gs.missions_changed.connect(_autosave)
		gs.tutorial_changed.connect(_on_tutorial_changed)


func _on_tutorial_changed() -> void:
	var gs := _game_state()
	if Tutorial.is_active():
		Sounds.play(&"pickup", -4.0)
	if gs.tutorial.get("events", []).is_empty():  # Refazer: conta os movimentos de novo.
		_walked = 0.0
		_turned = 0.0
	_autosave()


var _walked := 0.0
var _turned := 0.0
var _last_yaw := 0.0


## Andar, girar a câmera e pular: só interessam enquanto são o passo atual.
func _watch_tutorial_moves() -> void:
	var step := Tutorial.current_step()
	var yaw := player.camera_yaw.rotation.y
	if step:
		match step.event:
			&"moved":
				_walked += Vector2(player.velocity.x, player.velocity.z).length() * get_process_delta_time()
				if _walked > 3.0:
					Tutorial.notify(&"moved")
			&"camera_turned":
				_turned += absf(angle_difference(_last_yaw, yaw))
				if _turned > 0.6:
					Tutorial.notify(&"camera_turned")
			&"jumped":
				if player.velocity.y > 2.0:
					Tutorial.notify(&"jumped")
	_last_yaw = yaw


func _refresh_trackers() -> void:
	hud.refresh_quest_hint()
	missions.paused = is_screen_open()
	var step := Tutorial.current_step()
	hud.show_tutorial_step(step, Tutorial.step_number(), Tutorial.steps().size())
	var mission := MissionLog.active()
	var timed := mission != null and mission.time_limit > 0.0 and MissionLog.is_started()
	hud.show_mission(mission, MissionLog.objective_text(), ceili(missions.time_left) if timed else -1)
	var target := missions.target_position()
	if target == Vector3.INF and step:
		target = _tutorial_target(step.target)
	hud.waypoint.target = target if not is_screen_open() else Vector3.INF
	hud.minimap.target = target
	hud.minimap.visible = not is_screen_open()


## Lugar do passo do tutorial: o Interactable mais perto com aquela ação.
func _tutorial_target(action: StringName) -> Vector3:
	if action == &"steal" and player.carrying and player.carrying.has_meta("steal_owner"):
		return COOP_DROP_POINT
	var best := Vector3.INF
	for item in interactables:
		if is_instance_valid(item) and action != &"" and item.action == action:
			if best == Vector3.INF or player.global_position.distance_to(item.global_position) < player.global_position.distance_to(best):
				best = item.global_position
	return best


## Abre uma tela por cima do mundo e trava o jogador até ela fechar.
func _open_overlay(screen: CanvasLayer) -> void:
	overlay = screen
	screen.connect(&"closed", _on_overlay_closed)
	add_child(screen)
	_set_player_enabled(false)
	hud.show_prompt(null)


func _on_overlay_closed() -> void:
	overlay = null
	_set_player_enabled(true)
	hud.show_prompt(player._target)
	hud.refresh(_game_state(), farm_arena)


func open_missions() -> void:
	if is_screen_open():
		return
	var screen := MissionScreen.new()
	screen.mission_changed.connect(missions.rebuild)
	_open_overlay(screen)


func open_guide() -> void:
	if not is_screen_open():
		_open_overlay(GuideScreen.new())


func _say(speaker: String, text: String, highlight := "", choices := [["Fechar", Callable()]]) -> void:
	var dialog := DialogBox.new()
	dialog.speaker = speaker
	dialog.text = text
	dialog.highlight = highlight
	dialog.choices = choices
	_open_overlay(dialog)


## Conversa com quem dá missão: entrega, lembrete, oferta ou papo.
func talk_to(giver: String) -> void:
	if is_screen_open():
		return
	var mission := MissionLog.active()
	if mission:
		if missions.visit(giver):
			return
		if mission.giver == giver:
			if MissionLog.objective_done():
				missions.finish()
			elif mission.kind == MissionData.Kind.VISIT and not MissionLog.is_started():
				missions.start_visits()
			else:
				_say(giver, mission.description, MissionLog.objective_text())
			return
	var offer := MissionLog.for_giver(giver)
	if offer == null:
		_say(giver, "Dia bonito para cuidar da criação, né?")
	elif MissionLog.cooldown_left(offer) > 0:
		_say(giver, "Por enquanto está tudo em ordem. Passe aqui daqui a pouco.",
			"%s volta em %s" % [offer.title, UiStyle.clock(MissionLog.cooldown_left(offer))])
	elif mission:
		_say(giver, "Tenho um serviço, mas termine \"%s\" primeiro." % mission.title)
	else:
		_say(giver, offer.offer_line, "%s: %s" % [offer.title, offer.reward_text()],
			[["Aceitar", accept_mission.bind(offer)], ["Agora não", Callable()]])


## Aceitou na conversa. Quem dá a encomenda está na frente: já sai com ela na mão.
func accept_mission(mission: MissionData) -> void:
	if not MissionLog.accept(mission):
		return
	missions.rebuild()
	if mission.kind == MissionData.Kind.VISIT:
		missions.start_visits()
	else:
		hud.toast("Missão aceita: %s" % mission.title)


func _on_mission_finished(mission: MissionData, reward: String) -> void:
	_autosave()
	_show_mission_done.call_deferred(mission, reward)


func _show_mission_done(mission: MissionData, reward: String) -> void:
	if is_screen_open():
		return
	var card := ModalCard.new()
	card.speaker = "Serviço feito!"
	card.text = "%s\n%s: \"%s\"" % [mission.title, mission.giver, mission.done_line]
	card.image = load("res://art/ui/icons/trophy.png")
	card.rewards = [["coin", "+R$ %d" % mission.reward_money, UiStyle.GREEN],
		["star", "%+d" % mission.reward_reputation, UiStyle.GOLD]]
	card.highlight = "Missão completa! %s" % reward
	card.footnote = "Disponível de novo em %s" % UiStyle.clock(roundi(mission.cooldown))
	card.choices = [["Continuar", Callable()]]
	_open_overlay(card)


func _on_mission_time_up(mission: MissionData) -> void:
	if is_screen_open():
		return
	var card := ModalCard.new()
	card.speaker = "O prazo acabou"
	card.text = "As %s esfriaram antes de chegar. Nada se perde: pegue outras com %s." % [mission.item_name_plural, mission.giver]
	card.accent = UiStyle.RED
	card.image = load("res://art/ui/icons/envelope.png") if ResourceLoader.exists("res://art/ui/icons/envelope.png") \
		else load("res://art/ui/icons/notebook.png")
	card.choices = [["Fechar", Callable()]]
	_open_overlay(card)


# --- Pegar e soltar (Fase 2) -------------------------------------------------

func is_near_coop_drop(pos: Vector3) -> bool:
	return Vector2(pos.x - COOP_DROP_POINT.x, pos.z - COOP_DROP_POINT.z).length() <= COOP_DROP_RADIUS


func _refresh_carry_prompt() -> void:
	var text := ""
	var item := player.carrying
	if item:
		if missions.can_deliver(item):
			text = "E: Entregar %s" % item.display_name
		elif item.has_meta("steal_owner") and is_near_coop_drop(player.global_position):
			text = "E: Guardar %s no galinheiro" % item.display_name
		else:
			text = "E: Soltar %s" % item.display_name
	if text != hud.carry_text:
		hud.carry_text = text
		hud.show_prompt(player._target)


## Roubar (pegar o galo do vizinho) só com baia livre no galinheiro.
func _can_grab(item: Grabbable) -> bool:
	if not item.has_meta("steal_owner"):
		return true
	var gs := _game_state()
	if gs and not gs.has_free_slot():
		hud.toast("O galinheiro está cheio (%d baias). Venda um galo no Mercado Negro antes." % gs.coop_slots)
		Sounds.play(&"error")
		return false
	hud.toast("Você pegou %s de %s! Leve ele ao galinheiro." % [item.display_name, item.get_meta("steal_owner")])
	return true


## Soltar o galo roubado perto do galinheiro completa o roubo; longe, ele só cai no chão.
func _on_player_drop(item: Grabbable) -> bool:
	if missions.deliver(item):
		return true
	if not item.has_meta("steal_owner") or not is_near_coop_drop(player.global_position):
		return false
	return _store_stolen_rooster(item)


## O galo roubado entra numa baia: custa reputação e o vizinho não tem mais galo.
func _store_stolen_rooster(item: Grabbable) -> bool:
	var gs := _game_state()
	if gs == null:
		return false
	if not gs.has_free_slot():
		hud.toast("O galinheiro está cheio (%d baias). Venda um galo no Mercado Negro antes." % gs.coop_slots)
		Sounds.play(&"error")
		return false
	var owner_name: String = item.get_meta("steal_owner")
	var info: Array = NEIGHBOR_ROOSTERS[owner_name]
	var data: RoosterData = item.get_meta("data")
	gs.add_rooster(data)
	gs.stolen_from.append(owner_name)
	Tutorial.notify(&"rooster_stored")
	gs.reputation -= int(info[2])
	item.remove_meta("steal_owner")
	interactables.erase(item.pickup)
	# Agora é seu: fica no cercadinho do galinheiro, e dá para pegar no colo de novo.
	item.place(self, _yard_rooster_spot(gs.owned_roosters.size() - 1))
	item.set_prompt("Pegar %s" % data.nickname)
	hud.toast("%s agora é seu! Reputação −%d." % [data.nickname, info[2]])
	hud.refresh(gs, farm_arena)
	_autosave()
	return true


## Pega o saco de ração do quintal: as rações vão direto para o Bolso.
func _take_feed_sack() -> void:
	var gs := _game_state()
	if gs == null or feed_sack == null:
		return
	if not gs.add_item(FEED_SACK_ITEM, FEED_SACK_AMOUNT):
		hud.toast("Bolso cheio: não dá para pegar a ração.")
		return
	gs.feed_sack_stored = true
	Tutorial.notify(&"feed_sack")
	var node: Node3D = feed_sack.get_meta("visual")
	if is_instance_valid(node):
		node.queue_free()
	interactables.erase(feed_sack)
	feed_sack.queue_free()
	feed_sack = null
	hud.show_prompt(null)
	hud.toast("+%d Ração de Milho no Bolso" % FEED_SACK_AMOUNT)
	Sounds.play(&"buy")
	hud.refresh(gs, farm_arena)
	_autosave()


func _game_state() -> Node:
	return get_node_or_null("/root/GameState")


## Abrir o mundo direto (F6 no editor) sem jogo começado: usa o save, se houver,
## ou começa como o personagem padrão (Herdeiro). Pelo menu isto não faz nada.
func _ensure_game_started() -> void:
	var gs := _game_state()
	if gs == null or gs.has_game():
		return
	var save := get_node_or_null("/root/SaveManager") if use_save else null
	if save and save.has_save() and save.load_game() and gs.has_game():
		return
	if default_character:
		gs.start_new_game(default_character)


func _place_player() -> void:
	var spawn: Array = SPAWNS.get(spawn_point, SPAWNS[&"start"])
	player.global_position = spawn[0]
	player.face(spawn[1])
	spawn_point = &"start"


# --- Interações --------------------------------------------------------------

func _on_used(item: Interactable) -> void:
	if not item.available:
		hud.toast("%s: em breve!" % item.prompt)
		return
	match item.action:
		&"arena":
			_enter_arena()
		&"coop":
			open_coop()
		&"farm_store":
			open_shop(farm_store)
		&"black_market":
			open_market()
		&"feed_sack":
			_take_feed_sack()
		&"board":
			open_missions()
		&"neighbor", &"bar", &"barn":
			talk_to(item.get_meta("giver"))
		_:
			hud.toast("%s: em breve!" % item.prompt)


## Galinheiro: voltar a ele zera o progresso da arena (regra do GDD) e abre a tela do slot.
func open_coop() -> void:
	if is_screen_open():
		return
	ArenaRun.reset()
	coop_screen = CoopScreen.new()
	coop_screen.rules = coop_rules
	if match_rules:
		coop_screen.hunger_max_penalty = match_rules.hunger_max_penalty
	coop_screen.closed.connect(_on_coop_closed)
	add_child(coop_screen)
	_set_player_enabled(false)
	hud.show_prompt(null)


## Abre a tela de uma loja (a arena não zera: sair para comprar mantém o progresso).
func open_shop(shop: ShopData) -> void:
	if is_screen_open() or shop == null:
		return
	shop_screen = ShopScreen.new()
	shop_screen.shop = shop
	shop_screen.closed.connect(_on_shop_closed)
	add_child(shop_screen)
	_set_player_enabled(false)
	hud.show_prompt(null)


## Mercado Negro: vender galos.
func open_market() -> void:
	if is_screen_open():
		return
	market_screen = MarketScreen.new()
	market_screen.closed.connect(_on_market_closed)
	add_child(market_screen)
	_set_player_enabled(false)
	hud.show_prompt(null)


func _on_market_closed() -> void:
	market_screen = null
	_set_player_enabled(true)
	hud.show_prompt(player._target)
	hud.refresh(_game_state(), farm_arena)
	_autosave()


func _on_shop_closed() -> void:
	shop_screen = null
	Tutorial.notify(&"shop_closed")
	_set_player_enabled(true)
	hud.show_prompt(player._target)
	hud.refresh(_game_state(), farm_arena)
	var save := get_node_or_null("/root/SaveManager") if use_save else null
	if save:
		save.save_game()


func _on_coop_closed() -> void:
	coop_screen = null
	Tutorial.notify(&"coop_closed")
	_set_player_enabled(true)
	hud.show_prompt(player._target)
	hud.refresh(_game_state(), farm_arena)
	var save := get_node_or_null("/root/SaveManager") if use_save else null
	if save:
		save.save_game()


## Trava o jogador enquanto uma tela está aberta.
func _set_player_enabled(enabled: bool) -> void:
	player.set_physics_process(enabled)
	player.set_process_unhandled_input(enabled)
	if not enabled:
		player.velocity = Vector3.ZERO
		player._rotating_camera = false  # O botão direito pode ser solto com a tela aberta.


func _enter_arena() -> void:
	var gs := _game_state()
	if gs == null or gs.owned_roosters.is_empty():
		hud.toast("Você não tem galo para lutar.")
		Sounds.play(&"error")
		return
	var rooster: RoosterData = gs.active_rooster()
	if rooster.is_resting(gs.now()):
		var left := rooster.rest_seconds_left(gs.now())
		hud.toast("%s está descansando na baia (falta %d:%02d). Escolha outro galo no galinheiro." % [rooster.nickname, left / 60, left % 60])
		Sounds.play(&"error")
		return
	if not rooster.can_fight():
		hud.toast("%s está exausto. Deixe ele descansar no galinheiro." % rooster.nickname)
		Sounds.play(&"error")
		return
	Tutorial.notify(&"arena_entered")
	BattleManager.next_player_data = rooster
	BattleManager.next_arena = farm_arena
	BattleManager.next_fight_index = ArenaRun.next_fight(farm_arena)
	get_tree().change_scene_to_file(ARENA_SCENE)


func _add_interactable(pos: Vector3, prompt: String, action: StringName, available := false, radius := 1.6) -> Interactable:
	var item := Interactable.new()
	item.prompt = prompt
	item.action = action
	item.available = available
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	shape.shape = sphere
	item.add_child(shape)
	item.position = pos + Vector3(0, 0.8, 0)
	add_child(item)
	item.used.connect(_on_used)
	interactables.append(item)
	return item


# --- Construção do mundo -----------------------------------------------------

func _build_world() -> void:
	_solids = StaticBody3D.new()
	_solids.name = "Solids"
	add_child(_solids)
	_material = StandardMaterial3D.new()
	_material.vertex_color_use_as_albedo = true
	_material.vertex_color_is_srgb = true
	_material.roughness = 0.95

	_build_ground()
	_build_yard()
	_build_neighborhood()
	_build_shops()
	_build_farm()
	_build_border()
	_scatter_details()
	_build_mission_board()
	_flush_boxes()


## Guarda um cubo (centro, tamanho, cor). solid = o jogador colide.
func _box(center: Vector3, size: Vector3, color: Color, solid := true, jitter := 0.03) -> void:
	_xforms.append(Transform3D(Basis.from_scale(size), center))
	var j := _rng.randf_range(-jitter, jitter)
	_colors.append(Color(clampf(color.r + j, 0, 1), clampf(color.g + j, 0, 1), clampf(color.b + j, 0, 1)))
	if solid:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		shape.position = center
		_solids.add_child(shape)


func _flush_boxes() -> void:
	var mesh := BoxMesh.new()
	mesh.material = _material
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = _xforms.size()
	for i in _xforms.size():
		mm.set_instance_transform(i, _xforms[i])
		mm.set_instance_color(i, _colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Voxels"
	mmi.multimesh = mm
	add_child(mmi)


const GRASS := Color("6fa84a")
const DIRT := Color("b98a57")

## Lugares marcados no minimapa: [{"name", "pos", "kind"}].
var places: Array[Dictionary] = []


func _register_place(place_name: String, pos: Vector3, kind: StringName) -> void:
	places.append({"name": place_name, "pos": pos, "kind": kind})


func _build_ground() -> void:
	# Chão contínuo para colidir; cubos coloridos de 2 m por cima para o visual.
	var area := MapLayout.BOUNDS.grow(2.0)
	var floor_shape := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(area.size.x + 8.0, 1, area.size.y + 8.0)
	floor_shape.shape = floor_box
	floor_shape.position = Vector3(area.get_center().x, -0.5, area.get_center().y)
	_solids.add_child(floor_shape)
	var tile := 2.0
	var x := area.position.x
	while x < area.end.x:
		var z := area.position.y
		while z < area.end.y:
			var cx := x + tile * 0.5
			var cz := z + tile * 0.5
			var color := DIRT if MapLayout.is_road(cx, cz) else GRASS.lerp(Color("88b858"), _rng.randf() * 0.5)
			_box(Vector3(cx, -0.25, cz), Vector3(tile, 0.5, tile), color, false, 0.025)
			z += tile
		x += tile


## Casinha: paredes, telhado em degraus, porta e janelas. facing = +1 porta para +Z, -1 para -Z.
func _house(center: Vector3, size: Vector3, wall: Color, roof: Color, facing := 1, trim := Color("3d6fb0")) -> Vector3:
	var base := center + Vector3(0, size.y * 0.5, 0)
	_box(base, size, wall)
	_box(center + Vector3(0, 0.25, 0), Vector3(size.x + 0.05, 0.5, size.z + 0.05), trim, false)  # barra
	for i in 3:
		var shrink := float(i) * 0.9
		_box(center + Vector3(0, size.y + 0.25 + i * 0.5, 0),
			Vector3(size.x + 0.6 - shrink * 1.4, 0.5, size.z + 0.6 - shrink), roof.darkened(i * 0.06))
	var front := center.z + facing * (size.z * 0.5 + 0.03)
	var door := Vector3(center.x, 0.0, front)
	_box(Vector3(center.x, 1.0, front), Vector3(0.9, 2.0, 0.1), Color("6b4226"), false)
	for side in [-1, 1]:
		_box(Vector3(center.x + side * size.x * 0.3, 1.5, front), Vector3(0.8, 0.7, 0.1), Color("9fd3e8"), false)
	return Vector3(door.x, 0.0, front + facing * 1.0)


func _tree(pos: Vector3, tall := 1.0) -> void:
	var h := 1.6 * tall
	_box(pos + Vector3(0, h * 0.5, 0), Vector3(0.5, h, 0.5), Color("6b4a2c"))
	# Quase todas verdes; de vez em quando um ipê amarelo ou roxo.
	var leaves: Array[Color] = [Color("3f8a3a"), Color("4e9a3e"), Color("e2b93b"), Color("9a5fb5")]
	var leaf: Color = leaves[_rng.randi() % 4 if _rng.randf() < 0.2 else _rng.randi() % 2]
	_box(pos + Vector3(0, h + 0.7, 0), Vector3(2.2, 1.4, 2.2), leaf, false)
	_box(pos + Vector3(0, h + 1.7, 0), Vector3(1.4, 0.8, 1.4), leaf.lightened(0.08), false)


## Cerca de tábuas entre dois pontos (no chão), com postes.
func _fence(a: Vector3, b: Vector3, color := Color("8a6038")) -> void:
	var length := a.distance_to(b)
	var mid := (a + b) * 0.5
	var along_x := absf(b.x - a.x) > absf(b.z - a.z)
	var size := Vector3(length, 0.15, 0.12) if along_x else Vector3(0.12, 0.15, length)
	_box(mid + Vector3(0, 0.45, 0), size, color, false)
	_box(mid + Vector3(0, 0.85, 0), size, color, false)
	# Colisão única da cerca inteira.
	var col := Vector3(size.x, 1.1, size.z)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = col.max(Vector3(0.3, 1.1, 0.3))
	shape.shape = box
	shape.position = mid + Vector3(0, 0.55, 0)
	_solids.add_child(shape)
	var posts := int(length / 1.5) + 1
	for i in posts + 1:
		var p := a.lerp(b, float(i) / float(posts))
		_box(p + Vector3(0, 0.55, 0), Vector3(0.18, 1.1, 0.18), color.darkened(0.15), false)


## Galos dos vizinhos que o Zé Ninguém pode roubar (vizinho → [espécie, apelido, reputação perdida]).
const NEIGHBOR_ROOSTERS := {
	"Dona Cida": ["res://data/species/caipira.tres", "Pedrês", 3],
	"Seu Tonho": ["res://data/species/caipira.tres", "Garnizé", 3],
	"Juvenal": ["res://data/species/fighter.tres", "Índio", 6],
}


## Galo solto no quintal do vizinho: roubar = pegar no colo e levar ao galinheiro.
func _neighbor_rooster(lot: Dictionary, porch: Vector3) -> void:
	var owner_name: String = lot["name"]
	var gs := _game_state()
	if not NEIGHBOR_ROOSTERS.has(owner_name) or (gs and gs.stolen_from.has(owner_name)):
		return
	var info: Array = NEIGHBOR_ROOSTERS[owner_name]
	# Sorteio próprio de cada vizinho: mexer no mapa não muda o galo de ninguém.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(owner_name) + world_seed
	# O mesmo RoosterData é o que o jogador leva ao roubar (atributos e visual iguais).
	var data := RoosterData.create_random(load(info[0]), info[1], rng, RoosterData.Origin.STOLEN)
	var yard: Rect2 = lot["yard"]
	var item := _carriable_rooster(data, "Roubar o galo de %s (reputação −%d)" % [owner_name, info[2]], &"steal",
		YardRooster.new()) as YardRooster
	item.yard = yard
	item.porch = porch
	item.position = Vector3(yard.get_center().x - 3.0, 0.0, yard.get_center().y)
	item.set_meta("steal_owner", owner_name)
	item.pickup.set_meta("owner", owner_name)
	item.pickup.set_meta("grabbable", item)
	interactables.append(item.pickup)


func _autosave() -> void:
	var save := get_node_or_null("/root/SaveManager") if use_save else null
	var gs := _game_state()
	if save and gs and gs.has_game():
		save.save_game()


func _neighbor(pos: Vector3, yaw: float, name_text: String, seed: int, shirt: Color, pants: Color) -> void:
	_name_tag(pos + Vector3(0, 2.1, 0), name_text)
	if neighbor_look:
		var look := neighbor_look.duplicate() as CharacterLook
		look.shirt_color = shirt
		look.pants_color = pants
		look.skin_color = [Color("e39a6e"), Color("c47d52"), Color("8d5534"), Color("f0b48a")][seed % 4]
		var character := VoxelCharacter.new()
		character.jitter_seed = seed
		character.position = pos
		character.rotation.y = yaw
		add_child(character)
		character.look = look
	_register_place(name_text, pos, &"neighbor")
	_add_giver(pos, "Conversar com %s" % name_text, &"neighbor", name_text, 1.4)


## Nome em cima da cabeça, só quando o jogador chega perto.
const NAME_NEAR := 4.5
const NAME_FAR := 7.0
var name_tags: Array[Label3D] = []


func _name_tag(pos: Vector3, text: String) -> void:
	var label := Label3D.new()
	label.text = text
	label.font = UiStyle.title_font()
	label.font_size = 40
	label.outline_size = 14
	label.outline_modulate = UiStyle.INK
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.006
	label.position = pos
	label.visible = false
	add_child(label)
	name_tags.append(label)


func _refresh_name_tags() -> void:
	var from := Vector2(player.global_position.x, player.global_position.z)
	for tag in name_tags:
		var distance := from.distance_to(Vector2(tag.position.x, tag.position.z))
		var alpha := clampf(inverse_lerp(NAME_FAR, NAME_NEAR, distance), 0.0, 1.0)
		tag.visible = alpha > 0.0 and not is_screen_open()
		tag.modulate.a = alpha
		tag.outline_modulate.a = alpha


## Lugar ou pessoa que dá missão. O nome é o mesmo do campo `giver` da MissionData.
func _add_giver(pos: Vector3, prompt: String, action: StringName, giver: String, radius := 1.6) -> void:
	_add_interactable(pos, prompt, action, true, radius).set_meta("giver", giver)
	giver_positions[giver] = pos


## Quadro de Serviços na esquina das duas estradas.
func _build_mission_board() -> void:
	var pos := Vector3(2.9, 0, 7.4)
	var wood := Color("8a5a32")
	for side in [-0.75, 0.75]:
		_box(pos + Vector3(side, 0.9, 0), Vector3(0.14, 1.8, 0.14), wood.darkened(0.2), false)
	_box(pos + Vector3(0, 1.25, 0), Vector3(1.6, 1.0, 0.12), wood)
	_box(pos + Vector3(0, 1.85, 0), Vector3(1.9, 0.14, 0.4), Color("b5553a"), false)
	for note in [[-0.5, 1.45, "fff2c0"], [0.02, 1.38, "ffffff"], [0.5, 1.48, "ffe08a"], [-0.28, 1.02, "ffffff"], [0.32, 1.0, "fff2c0"]]:
		_box(pos + Vector3(note[0], note[1], 0), Vector3(0.34, 0.3, 0.16), Color(note[2]), false)
	_register_place("Quadro de Serviços", pos, &"board")
	_add_interactable(pos, "Ver o Quadro de Serviços", &"board", true, 1.7)


func _build_yard() -> void:
	# Quintal do jogador: cerca com portão, casa, galinheiro e cercadinho.
	_register_place("Sua casa", Vector3(0, 0, 28.5), &"home")
	_fence(Vector3(-11, 0, 17), Vector3(-2, 0, 17))
	_fence(Vector3(2, 0, 17), Vector3(11, 0, 17))
	_fence(Vector3(-11, 0, 17), Vector3(-11, 0, 32))
	_fence(Vector3(11, 0, 17), Vector3(11, 0, 32))
	_fence(Vector3(-11, 0, 32), Vector3(11, 0, 32))
	_house(Vector3(0, 0, 28.5), Vector3(7, 3, 4.5), Color("f2ede1"), Color("b5553a"), -1)
	_add_interactable(Vector3(0, 0, 25.4), "Sua casa", &"home", false)
	# Galinheiro (madeira) com cercadinho.
	_box(Vector3(-6.5, 1.1, 22.5), Vector3(3.2, 2.2, 2.4), Color("a8743f"))
	_box(Vector3(-6.5, 2.4, 22.5), Vector3(3.6, 0.4, 2.8), Color("7a4b2a"))
	_box(Vector3(-5.0, 0.6, 22.5), Vector3(0.1, 1.2, 0.8), Color("3a2a1a"), false)
	_fence(Vector3(-9.5, 0, 19), Vector3(-9.5, 0, 26), Color("c9a46a"))
	_fence(Vector3(-9.5, 0, 19), Vector3(-7.5, 0, 19), Color("c9a46a"))
	_register_place("Galinheiro", Vector3(-6.5, 0, 22.5), &"coop")
	_add_interactable(Vector3(-4.2, 0, 22.5), "Galinheiro (gerir galos)", &"coop", true)
	# Canto da genética (cruzamentos), em breve.
	_box(Vector3(6.5, 0.4, 22.0), Vector3(2.5, 0.8, 1.2), Color("c9a46a"))
	_add_interactable(Vector3(6.5, 0, 20.6), "Cruzar galos (genética)", &"breeding", false)
	for t in [Vector3(-9, 0, 30), Vector3(9, 0, 30), Vector3(9.3, 0, 19)]:
		_tree(t)
	_show_yard_roosters()
	_place_feed_sack()


## Saco de ração no quintal: E põe as rações no Bolso (1 vez por jogo).
func _place_feed_sack() -> void:
	var gs := _game_state()
	if gs and gs.feed_sack_stored:
		return
	var pos := Vector3(3.5, 0, 23.0)
	var visual := Node3D.new()
	visual.name = "FeedSack"
	visual.position = pos
	visual.rotation.y = 0.4
	add_child(visual)
	var cloth := Color("d9c79a")
	for p in [
		[Vector3(0, 0.22, 0), Vector3(0.46, 0.44, 0.3), cloth],
		[Vector3(0, 0.47, 0), Vector3(0.36, 0.08, 0.22), Color("b8a272")],  # boca amarrada
		[Vector3(0, 0.54, 0), Vector3(0.12, 0.08, 0.1), Color("8a6a3a")],  # nó
		[Vector3(0, 0.24, 0.152), Vector3(0.26, 0.16, 0.01), Color("e8b33a")],  # etiqueta de milho
		[Vector3(0, 0.24, 0.158), Vector3(0.1, 0.1, 0.01), Color("6a9a3a")],
	]:
		var mi := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = p[1]
		var mat := StandardMaterial3D.new()
		mat.albedo_color = p[2]
		mat.roughness = 0.95
		mesh.material = mat
		mi.mesh = mesh
		mi.position = p[0]
		visual.add_child(mi)
	feed_sack = _add_interactable(pos + Vector3(0, -0.5, 0), "Pegar Saco de Ração (+%d Ração de Milho)" % FEED_SACK_AMOUNT, &"feed_sack", true, 1.1)
	feed_sack.set_meta("visual", visual)


## Coloca os galos do jogador soltos no cercadinho do galinheiro. Dá para pegar no colo.
func _show_yard_roosters() -> void:
	var gs := _game_state()
	if gs == null:
		return
	var i := 0
	for data: RoosterData in gs.owned_roosters:
		var item := _carriable_rooster(data, "Pegar %s" % data.nickname, &"grab")
		item.position = _yard_rooster_spot(i)
		i += 1
		if i >= 5:
			break


func _yard_rooster_spot(i: int) -> Vector3:
	return Vector3(-8.0 + (i % 3) * 1.1, 0.0, 19.9 + (i / 3) * 0.9)


## Galo que dá para carregar: um Grabbable com o galo (Rooster) como visual.
func _carriable_rooster(data: RoosterData, prompt: String, action: StringName, item := Grabbable.new()) -> Grabbable:
	item.display_name = data.nickname
	item.prompt_text = prompt
	item.action = action
	item.carry_offset = Vector3(0.0, 0.34, 0.42)
	item.rotation.y = _rng.randf_range(-PI, PI)
	var rooster: Node3D = load("res://scenes/roosters/rooster.tscn").instantiate()
	rooster.name = "Visual"
	item.add_child(rooster)
	add_child(item)
	if rooster.has_method("setup"):
		rooster.setup(data)
	item.set_meta("data", data)
	carriable_roosters.append(item)
	return item


## Lotes com quintal na frente (onde ficam os galos) e casas de enfeite.
func _build_neighborhood() -> void:
	var seed := 3
	for lot: Dictionary in MapLayout.LOTS:
		var facing: int = lot["facing"]
		var center: Vector3 = lot["house"]
		var door := _house(center, Vector3(5, 2.8, 4), Color(lot["wall"]), Color(lot["roof"]), facing)
		var npc_pos := door + Vector3(1.6, 0, 0)
		_neighbor(npc_pos, 0.0 if facing == 1 else PI, lot["name"], seed, Color(lot["shirt"]), Color(lot["pants"]))
		_yard_fence(lot)
		_neighbor_rooster(lot, npc_pos)
		seed += 5
	for filler in MapLayout.FILLER_HOUSES:
		var wall: Color = [Color("e8d0b0"), Color("c8d8e8"), Color("e8c8c8")][_rng.randi() % 3]
		_house(filler[0], Vector3(5, 2.8, 4), wall, Color("9a4a32"), filler[1])
	for t in [Vector3(-31, 0, -12), Vector3(-41, 0, -12), Vector3(-31, 0, 20), Vector3(-41, 0, 20),
			Vector3(41, 0, -10), Vector3(52, 0, -9), Vector3(41, 0, 14), Vector3(52, 0, 20),
			Vector3(-9, 0, 14), Vector3(-9, 0, 20), Vector3(20, 0, -10), Vector3(28, 0, -11)]:
		_tree(t, _rng.randf_range(0.9, 1.3))


## Cerca do quintal: lados, fundo ao lado da casa e frente com portão de 3 m.
func _yard_fence(lot: Dictionary) -> void:
	var yard: Rect2 = lot["yard"]
	var house_x: float = (lot["house"] as Vector3).x
	var front_z := yard.end.y if int(lot["facing"]) == 1 else yard.position.y
	var back_z := yard.position.y if int(lot["facing"]) == 1 else yard.end.y
	var white := Color("e8e0d0")
	for x in [yard.position.x, yard.end.x]:
		_fence(Vector3(x, 0, yard.position.y), Vector3(x, 0, yard.end.y), white)
	_fence(Vector3(yard.position.x, 0, back_z), Vector3(house_x - 2.6, 0, back_z), white)
	_fence(Vector3(house_x + 2.6, 0, back_z), Vector3(yard.end.x, 0, back_z), white)
	_fence(Vector3(yard.position.x, 0, front_z), Vector3(house_x - 1.5, 0, front_z), white)
	_fence(Vector3(house_x + 1.5, 0, front_z), Vector3(yard.end.x, 0, front_z), white)
	# Milho no chão, para dar motivo de ciscar.
	for i in 24:
		_box(Vector3(_rng.randf_range(yard.position.x + 1, yard.end.x - 1), 0.03,
			_rng.randf_range(yard.position.y + 1, yard.end.y - 1)), Vector3(0.12, 0.06, 0.12), Color("e8c23a"), false)


func _build_shops() -> void:
	var shops := [
		[Vector3(10, 0, -1.5), Vector3(6, 3.2, 4.5), Color("e8d6a8"), Color("3f7a3a"), "Loja Agro", &"farm_store", Color("3f7a3a")],
		[Vector3(18.5, 0, -1.5), Vector3(5.5, 3.0, 4.5), Color("f0b8a0"), Color("8f3a2a"), "Buteco do Zé", &"bar", Color("c0392b")],
		[Vector3(25.5, 0, 9.5), Vector3(3, 2.4, 2.5), Color("4a78b5"), Color("2f4f7f"), "Banca", &"newsstand", Color("f2c14e")],
		[Vector3(26, 0, -1.5), Vector3(4.5, 2.8, 4.0), Color("4a3f55"), Color("2a2230"), "Mercado Negro", &"black_market", Color("8a6fb5")],
	]
	for s in shops:
		var facing := 1 if s[0].z < 4.0 else -1
		var door := _house(s[0], s[1], s[2], s[3], facing, s[6])
		_register_place(s[4], door, &"bar" if s[5] == &"bar" else s[5])
		if s[5] == &"bar":
			_add_giver(door, "Conversar no %s" % s[4], s[5], s[4])
		else:
			_add_interactable(door, s[4], s[5], s[5] in [&"farm_store", &"black_market"])
	# Mesinhas do buteco.
	for x in [16.5, 20.5]:
		_box(Vector3(x, 0.4, 1.8), Vector3(0.9, 0.8, 0.9), Color("d0d0d0"))
	_tree(Vector3(31.5, 0, -4))
	_tree(Vector3(31, 0, 13))


func _build_farm() -> void:
	_fence(Vector3(-58, 0, -20), Vector3(-2, 0, -20))
	_fence(Vector3(2, 0, -20), Vector3(3.5, 0, -20))
	_fence(Vector3(10.5, 0, -20), Vector3(58, 0, -20))  # abertura para a arena
	# Celeiro vermelho.
	_house(Vector3(-10, 0, -30), Vector3(8, 4.5, 6), Color("b33a2e"), Color("e8e0d0"), 1, Color("f2ede1"))
	_register_place("Celeiro", Vector3(-10, 0, -26), &"barn")
	_add_giver(Vector3(-10, 0, -26), "Ler o bilhete do Celeiro", &"barn", "Celeiro")
	for i in 4:
		_box(Vector3(-15.5 + i * 1.3, 0.5, -24.5), Vector3(1.1, 1.0, 1.1), Color("e2c35a"))  # fardos de feno
	# Arena: anel de tábuas com uma abertura voltada para a estrada.
	var center := Vector3(7, 0, -28)
	var radius := 6.0
	var steps := 36
	for i in steps:
		var angle := TAU * float(i) / steps
		var p := center + Vector3(sin(angle), 0, cos(angle)) * radius
		if absf(angle_difference(angle, 0.0)) < 0.35:
			continue  # portão (lado sul, de frente para quem chega)
		_box(p + Vector3(0, 0.6, 0), Vector3(1.1, 1.2, 1.1), Color("8a5a32").lerp(Color("a8743f"), float(i % 2)))
	for i in 10:
		var a := TAU * i / 10.0
		_box(center + Vector3(sin(a), 0, cos(a)) * (radius - 1.5) + Vector3(0, 0.03, 0), Vector3(2.5, 0.06, 2.5), Color("c9a06a"), false)
	_box(Vector3(center.x - 1.2, 1.6, center.z + radius), Vector3(0.3, 3.2, 0.3), Color("6b4226"))
	_box(Vector3(center.x + 1.2, 1.6, center.z + radius), Vector3(0.3, 3.2, 0.3), Color("6b4226"))
	_box(Vector3(center.x, 3.3, center.z + radius), Vector3(2.8, 0.4, 0.3), Color("6b4226"), false)
	var arena_name := farm_arena.display_name if farm_arena else "Arena"
	_register_place(arena_name, Vector3(center.x, 0, center.z + radius), &"arena")
	_add_interactable(Vector3(center.x, 0, center.z + radius + 1.0), "Entrar na %s" % arena_name, &"arena", true)
	# Estradinha até o portão da arena.
	_box(Vector3(7, 0.01, -19.5), Vector3(5.5, 0.02, 5.0), DIRT, false)
	for t in [Vector3(-24, 0, -36), Vector3(20, 0, -36), Vector3(24, 0, -26), Vector3(-26, 0, -26), Vector3(0, 0, -40)]:
		_tree(t, 1.3)


## Áreas ocupadas (casas, arena, quintal), onde não nascem moitas e flores.
const BUSY := [
	Rect2(-11.5, 16.5, 23, 16), Rect2(6, -5, 24, 11), Rect2(-16, -36, 32, 16.5),
]


func _is_busy(x: float, z: float) -> bool:
	if MapLayout.is_road(x, z):
		return true
	for r: Rect2 in BUSY:
		if r.has_point(Vector2(x, z)):
			return true
	for lot: Dictionary in MapLayout.LOTS:
		if (lot["yard"] as Rect2).grow(0.5).has_point(Vector2(x, z)) \
				or Vector2(x - lot["house"].x, z - lot["house"].z).length() < 4.0:
			return true
	for filler in MapLayout.FILLER_HOUSES:
		if Vector2(x - filler[0].x, z - filler[0].z).length() < 4.0:
			return true
	return false


## Moitas, flores e pedras espalhadas pela grama.
func _scatter_details() -> void:
	var flower_colors: Array[Color] = [Color("f2d04e"), Color("e8566c"), Color("f4f4f4"), Color("b07ad6")]
	var placed := 0
	var tries := 0
	while placed < 300 and tries < 4000:
		tries += 1
		var x := _rng.randf_range(MapLayout.BOUNDS.position.x + 3, MapLayout.BOUNDS.end.x - 3)
		var z := _rng.randf_range(-42, 31)
		if _is_busy(x, z):
			continue
		placed += 1
		var roll := _rng.randf()
		if roll < 0.55:
			var c: Color = flower_colors[_rng.randi() % flower_colors.size()]
			_box(Vector3(x, 0.12, z), Vector3(0.18, 0.24, 0.18), Color("4c8a34"), false)
			_box(Vector3(x, 0.3, z), Vector3(0.26, 0.14, 0.26), c, false)
		elif roll < 0.85:
			var s := _rng.randf_range(0.6, 1.1)
			_box(Vector3(x, s * 0.35, z), Vector3(s, s * 0.7, s), Color("4f9a3c"), false)
		elif roll < 0.95:
			var s := _rng.randf_range(0.4, 0.8)
			_box(Vector3(x, s * 0.25, z), Vector3(s, s * 0.5, s * 0.8), Color("9a9a92"), false)
		else:
			_tree(Vector3(x, 0, z), _rng.randf_range(0.8, 1.2))


## Árvores e paredes invisíveis na borda do mapa.
func _build_border() -> void:
	var area := MapLayout.BOUNDS
	var x := area.position.x + 1.0
	while x <= area.end.x - 1.0:
		_tree(Vector3(x + _rng.randf_range(-0.5, 0.5), 0, area.position.y + 1), _rng.randf_range(1.0, 1.5))
		_tree(Vector3(x + _rng.randf_range(-0.5, 0.5), 0, area.end.y - 0.5), _rng.randf_range(0.9, 1.3))
		x += 4.5
	var z := area.position.y + 5.0
	while z <= area.end.y - 4.0:
		_tree(Vector3(area.position.x + 0.5, 0, z + _rng.randf_range(-0.5, 0.5)), _rng.randf_range(1.0, 1.5))
		_tree(Vector3(area.end.x - 0.5, 0, z + _rng.randf_range(-0.5, 0.5)), _rng.randf_range(1.0, 1.5))
		z += 4.5
	var mid := area.get_center()
	for wall in [[Vector3(mid.x, 2, area.position.y), Vector3(area.size.x, 4, 1)],
			[Vector3(mid.x, 2, area.end.y + 0.5), Vector3(area.size.x, 4, 1)],
			[Vector3(area.position.x - 0.5, 2, mid.y), Vector3(1, 4, area.size.y)],
			[Vector3(area.end.x + 0.5, 2, mid.y), Vector3(1, 4, area.size.y)]]:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = wall[1]
		shape.shape = box
		shape.position = wall[0]
		_solids.add_child(shape)
