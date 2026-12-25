class_name BattleManager
extends Node
## Gerenciador da luta.
##
## Fluxo:
##  1. Tela de escolha da habilidade (teclas 1, 2, 3).
##  2. Rounds de até 30 s (MatchRules). O round acaba por nocaute ou tempo esgotado
##     (aí ganha quem tiver maior % de vida). Melhor de 3.
##  3. A mana começa em 0 e enche sozinha. Com mana para o custo da habilidade,
##     Espaço (ou o botão) ativa a habilidade e gasta só o custo dela. A mana que sobra passa para o próximo
##     round (MatchRules.mana_carries_over). O oponente usa a dele sozinho.
##
## Os galos andam sozinhos pela arena (rooster.gd). Aqui decidimos QUANDO cada um ataca,
## calculamos o dano (fórmula A do GDD 13.1) e cuidamos de rounds, mana e habilidades.
##
## Fase 4: o galo do jogador vem de um RoosterData (estrelas = mana inicial) e o
## oponente de um OpponentProfile, com IA que escolhe a hora da habilidade (EnemyAi).
## Fúria e Sangramento agora são status (StatusController do galo).

## Por que o round acabou.
enum RoundEndReason { KNOCKOUT, TIME_LEAD, TIME_DRAW, EXHAUSTION }
## Resultado da luta para o jogador (decide a parte do prêmio, GDD seção 4).
enum MatchResult {
	WIN_KNOCKOUT,  ## Venceu o round decisivo por nocaute: leva 100% do prêmio.
	WIN_POINTS,    ## Venceu no tempo (por saldo de vida): leva 75%.
	LOSS_PARTIAL,  ## Perdeu sem ser nocauteado no round decisivo: recebe 10%.
	LOSS_TOTAL,    ## Perdeu por nocaute no round decisivo: não ganha nada.
}

## Emitido no fim da luta, com o vencedor e o resultado para o jogador.
signal match_finished(winner: Rooster, result: MatchResult)
## Emitido no fim de cada round.
signal round_finished(winner: Rooster, reason: RoundEndReason)

## Na hora do impacto, o golpe só acerta se o oponente ainda estiver até
## (alcance × este valor) de distância. Senão, conta como esquiva.
const IMPACT_RANGE_TOLERANCE := 1.6

## Lembra a última habilidade escolhida quando a luta é reiniciada com R.
static var last_choice := 0
## Quem preparar a luta (mundo, Fase 7) preenche antes de trocar de cena.
## Vazio = usa os campos do Inspector (bom para testar a cena sozinha com F6).
static var next_player_data: RoosterData
static var next_opponent: OpponentProfile
## Luta de arena (Fase 7): a arena e o índice da luta. Se preenchido, o oponente vem daqui.
static var next_arena: ArenaData
static var next_fight_index := 0

const HUB_SCENE := "res://scenes/world/hub.tscn"

## Status usados pelas habilidades (a habilidade ajusta força e duração).
const RAGE_STATUS := preload("res://data/status/rage.tres")
const BLEED_STATUS := preload("res://data/status/bleed.tres")

@export var rules: MatchRules
## Prêmio e reputação por resultado (Fase 5).
@export var economy: EconomyRules
@export var player_rooster: Rooster
@export var enemy_rooster: Rooster
@export var hud: MatchHud
@export var camera: Camera3D
## Cenário voxel. Define até onde os galos podem andar.
@export var arena: VoxelArena

@export_group("Lutadores")
## Espécie do jogador quando não há RoosterData (testar a cena com F6).
@export var default_player_species: RoosterSpecies
## Oponente quando ninguém preencheu `next_opponent`.
@export var default_opponent: OpponentProfile

@export_group("Habilidades")
## Habilidades que o jogador pode escolher (na ordem das teclas 1, 2, 3).
@export var player_abilities: Array[AbilityData] = []

var player_data: RoosterData
var opponent: OpponentProfile
var enemy_ability: AbilityData
var enemy_ai: EnemyAi
## Último resultado (para a tela final e para a economia da Fase 5).
var result: MatchResult
var _last_round_reason: RoundEndReason
var _is_test_run := false
## Arena desta luta (null = luta avulsa) e o índice da luta nela.
var arena_data: ArenaData
var fight_index := 0
## true se esta luta completou a arena.
var arena_completed := false
## Dinheiro recebido e reputação ganha na última luta.
var last_winnings := 0
var last_reputation_change := 0

var player_ability: AbilityData
## Habilidades do galo do jogador nesta luta (1 ou 2, teclas 1 e 2).
var player_slots: Array[AbilityData] = []
var round_number := 0
var round_time_left := 0.0

var _running := false
var _choosing := false
## Mostrando o cartão antes da luta (Lutar / Treinar / Voltar).
var _previewing := false
## Luta de treino: sem prêmio, reputação, cansaço nem progresso na arena.
var is_training := false
var _match_over := false
## true assim que a luta está decidida (antes de a tela de resultado aparecer).
var _decided := false
var _decided_winner: Rooster
var _decided_result := -1
var _wins := {}            # Rooster -> rounds ganhos
var _cooldowns := {}       # Rooster -> segundos até o próximo ataque ficar pronto
var _start_transforms := {}  # Rooster -> posição inicial (cada round recomeça dali)
var _empowered := {}
var _in_break := true       # Intervalo entre rounds (inclui o "ROUND 1"): dá para usar item de luta.
var _fight_item_used := false
var _queued_item: ItemData
var _last_player_won := false       # Rooster -> AbilityData da Bicada Certeira esperando o próximo ataque


func _ready() -> void:
	var money_hud := get_node_or_null("/root/MoneyHud")
	if money_hud:
		money_hud.visible = true
	player_data = next_player_data
	if player_data == null:
		player_data = RoosterData.create(default_player_species, "Você")
	_is_test_run = next_player_data == null and next_opponent == null and next_arena == null
	arena_data = next_arena
	fight_index = next_fight_index
	if arena_data:
		opponent = arena_data.opponents[clampi(fight_index, 0, arena_data.fight_count() - 1)]
	else:
		opponent = next_opponent if next_opponent else default_opponent
	next_player_data = null
	next_opponent = null
	next_arena = null
	next_fight_index = 0
	enemy_ability = opponent.ability
	enemy_ai = EnemyAi.new(opponent.ai_level)
	player_rooster.setup(player_data)
	# Fome: galo com o papo vazio bate mais fraco e mais devagar.
	player_rooster.status.base_stats = player_data.fight_stats(rules.hunger_max_penalty)
	enemy_rooster.setup(opponent.build_rooster_data())
	for rooster: Rooster in [player_rooster, enemy_rooster]:
		rooster.max_fatigue = rules.max_fatigue
		rooster.set_fatigue(rooster.data.fatigue() if rooster.data else 0.0)
	player_rooster.opponent = enemy_rooster
	enemy_rooster.opponent = player_rooster
	var radius := arena.fight_radius() if arena else 4.5
	for rooster: Rooster in [player_rooster, enemy_rooster]:
		rooster.arena_radius = radius
		rooster.face_opponent_now()
		_start_transforms[rooster] = rooster.global_transform
		rooster.fighting = false
	hud.setup(player_rooster, enemy_rooster)
	var info := ""
	if arena_data:
		info = "%s  •  Luta %d/%d" % [arena_data.display_name, fight_index + 1, arena_data.fight_count()]
	var perf := player_data.performance(rules.hunger_max_penalty)
	if perf < 0.995:
		info += ("  •  " if info != "" else "") + "Com fome: desempenho %d%%" % roundi(perf * 100.0)
	if info != "":
		hud.set_fight_info(info)
	hud.go_to_world_pressed.connect(_on_go_to_world)
	hud.see_missions_pressed.connect(func() -> void:
		Hub.open_missions_on_arrival = true
		_on_go_to_world())
	hud.ability_pressed.connect(func(slot: int) -> void: try_activate_ability(player_rooster, slot))
	hud.ability_chosen.connect(_on_ability_chosen)
	hud.next_match_pressed.connect(_on_next_match)
	hud.back_to_coop_pressed.connect(_on_back_to_coop)
	hud.fight_confirmed.connect(_on_fight_confirmed)
	hud.fight_cancelled.connect(_on_fight_cancelled)
	hud.heal_item_pressed.connect(use_heal_item)
	hud.item_pressed.connect(use_fight_item)
	if camera is ArenaCamera:
		(camera as ArenaCamera).set_targets([player_rooster, enemy_rooster])
	if not player_data.can_fight(rules.max_fatigue):
		_show_exhausted()
		return
	# As habilidades vêm do galo (1 ou 2). Galo sem habilidade (teste avulso) usa a da lista.
	if player_data.abilities.is_empty() and not player_abilities.is_empty():
		_set_player_slots([player_abilities[clampi(last_choice, 0, player_abilities.size() - 1)]])
	else:
		_set_player_slots(player_data.abilities)
	_open_fight_card()


func _set_player_slots(list: Array) -> void:
	player_slots.clear()
	for ability in list:
		player_slots.append(ability)
	player_ability = player_slots[0] if not player_slots.is_empty() else null
	hud.set_abilities(player_slots)


## Testes e simulação: troca as habilidades do galo pela da lista `player_abilities` e abre o cartão da luta.
func _on_ability_chosen(index: int) -> void:
	if index < 0 or index >= player_abilities.size() or _running or _match_over:
		return
	last_choice = index
	_set_player_slots([player_abilities[index]])
	_open_fight_card()


## Galo esgotado (fadiga no máximo): não luta. Mostra a saída para o galinheiro ou o mundo.
func _show_exhausted() -> void:
	_choosing = false
	hud.hide_ability_picker()
	hud.show_exhausted_screen(player_rooster.display_name(), player_data.wear >= rules.max_fatigue - 0.001,
		arena_data != null)


## Cartão antes da luta: oponente, prêmio por resultado e os botões Lutar, Treinar e Voltar.
func _open_fight_card() -> void:
	if not player_data.can_fight(rules.max_fatigue):
		_show_exhausted()
		return
	_previewing = true
	hud.show_fight_card(opponent, economy)
	Tutorial.show_tip_once(&"fight", hud)


func _on_fight_confirmed(training := false) -> void:
	if not _previewing:
		return
	_previewing = false
	is_training = training
	hud.hide_fight_card()
	start_match()


func _on_fight_cancelled() -> void:
	if not _previewing:
		return
	# Desistiu antes de lutar: volta ao mundo (luta avulsa de teste: o cartão continua aberto).
	if _is_test_run:
		return
	_previewing = false
	hud.hide_fight_card()
	_on_go_to_world()


func _game_state() -> Node:
	return get_node_or_null("/root/GameState")



func start_match() -> void:
	_wins[player_rooster] = 0
	_wins[enemy_rooster] = 0
	round_number = 0
	_match_over = false
	_decided = false
	hud.set_wins(0, 0, rules.rounds_to_win)
	start_round()


func start_round() -> void:
	round_number += 1
	_clear_effects()
	var refill := rules.health_resets_each_round or round_number == 1
	var reset_mana := not rules.mana_carries_over or round_number == 1
	for rooster: Rooster in [player_rooster, enemy_rooster]:
		rooster.reset_for_round(_start_transforms[rooster], refill, reset_mana)
		rooster.fighting = false
		if round_number == 1 and rooster.data:
			# Estrelas: +10 de mana no começo da luta (decisão G4).
			rooster.set_mana(rooster.data.starting_mana())
		elif not refill:
			# Vida não volta cheia: recupera parte no intervalo, conforme a fadiga.
			var missing := rooster.stats.health - rooster.current_health
			rooster.heal(missing * rules.between_round_heal * rooster.freshness())
	round_time_left = rules.round_time_limit
	hud.set_round(round_number)
	hud.set_time(round_time_left)
	for slot in 2:
		hud.set_ability_ready(false, slot)
	_refresh_item_hint()
	hud.flash_message("ROUND %d" % round_number, Color.WHITE, 0.9)
	# Com item de luta no Bolso, o intervalo antes do round dura mais para dar tempo de usar.
	await get_tree().create_timer(rules.pre_round_with_item if fight_item() else 1.0).timeout
	_in_break = false
	if _queued_item:
		_apply_fight_item(_queued_item)
		_queued_item = null
	_fight_item_used = false  # Novo intervalo, novo uso (no próximo intervalo).
	_refresh_item_hint()
	hud.flash_message("LUTEM!", Color(1.0, 0.85, 0.2), 0.6)
	for rooster: Rooster in [player_rooster, enemy_rooster]:
		rooster.fighting = true
		_cooldowns[rooster] = rules.start_delay + randf_range(0.0, 0.4)
	enemy_ai.reset()
	_running = true


func _process(delta: float) -> void:
	if not _running:
		return
	# Tempo do round.
	round_time_left -= delta
	hud.set_time(round_time_left)
	if round_time_left <= 0.0:
		_end_round_by_time()
		return
	# Mana enche sozinha (devagar; o grosso vem dos acertos). Vida regenera e fadiga sobe.
	for rooster: Rooster in [player_rooster, enemy_rooster]:
		if not rooster.is_mana_full():
			rooster.set_mana(rooster.current_mana + rooster.stats.mana_regen * delta)
		rooster.heal(rules.health_regen_for(rooster.freshness()) * delta)
		var stamina := maxf(rooster.stats.stamina, 1.0)
		rooster.set_fatigue(rooster.current_fatigue + rules.fatigue_per_second * 100.0 / stamina * delta)
	if player_rooster.is_exhausted() or enemy_rooster.is_exhausted():
		_end_match_by_exhaustion()
		return
	_refresh_ability_buttons()
	if enemy_ai.update(delta, enemy_rooster, player_rooster, enemy_ability,
			can_afford_ability(enemy_rooster), round_time_left):
		try_activate_ability(enemy_rooster)
	# Nocaute por Sangramento (o dano vem do StatusController do galo).
	for rooster: Rooster in [player_rooster, enemy_rooster]:
		if not rooster.is_alive():
			_end_round_by_ko(_opponent_of(rooster))
			return
	# Ataques automáticos.
	for attacker: Rooster in [player_rooster, enemy_rooster]:
		_cooldowns[attacker] -= delta
		if _empowered.has(attacker):
			_cooldowns[attacker] = minf(_cooldowns[attacker], 0.0)
		if _cooldowns[attacker] > 0.0:
			continue
		# Ataque pronto: o galo vai até o oponente; bica assim que estiver no alcance.
		attacker.wants_to_attack = true
		if attacker.can_strike():
			attacker.wants_to_attack = false
			_cooldowns[attacker] = 1.0 / maxf(attacker.stats.attack_speed, 0.05)
			_perform_attack(attacker, _opponent_of(attacker))


## Abandonar uma luta em andamento (R ou "Sair para o menu"). Valendo prêmio, o galo se
## cansa como se tivesse lutado. Luta já decidida é fechada com o resultado que teve.
func forfeit() -> void:
	if _match_over or _previewing or round_number == 0:
		return
	if _decided:
		_finish_match(_decided_winner, _decided_result)
		return
	_running = false
	if not is_training:
		_wear_rooster()
		_autosave()


func _wear_rooster() -> void:
	player_data.apply_match_fatigue(player_rooster.current_fatigue, rules.wear_per_match)
	player_data.satiety = maxf(player_data.satiety - rules.satiety_per_match, 0.0)


func _autosave() -> void:
	var save_manager := get_node_or_null("/root/SaveManager")
	if save_manager and not _is_test_run:
		save_manager.save_game()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_R:
			# Recomeça a luta do zero, com os mesmos lutadores. Luta que já acabou não se repete por aqui.
			if _match_over or _decided:
				return
			forfeit()
			if not _is_test_run:
				next_player_data = player_data
				next_opponent = opponent
				next_arena = arena_data
				next_fight_index = fight_index
			get_tree().reload_current_scene()
		KEY_SPACE:
			if not _previewing:
				try_activate_ability(player_rooster, 0)
		KEY_F:
			use_fight_item()
		KEY_1, KEY_KP_1:
			if not _previewing:
				try_activate_ability(player_rooster, 0)
		KEY_2, KEY_KP_2:
			if not _previewing:
				try_activate_ability(player_rooster, 1)


# --- Ataque --------------------------------------------------------------------

## Um ataque: anima a bicada e, no momento do impacto, resolve acerto/erro/crítico.
func _perform_attack(attacker: Rooster, defender: Rooster) -> void:
	var power: AbilityData = _empowered.get(attacker)
	_empowered.erase(attacker)
	attacker.set_fatigue(attacker.current_fatigue + rules.fatigue_per_attack)
	attacker.play_attack()
	await get_tree().create_timer(Rooster.ATTACK_IMPACT_TIME).timeout
	if not _running or not attacker.is_alive() or not defender.is_alive():
		return
	var result := roll_attack(attacker.stats, rules)
	if power:
		# Bicada Certeira: sempre acerta (nem a esquiva pela distância conta) e multiplica o dano.
		if result.missed:
			result = roll_attack_forced_hit(attacker.stats, rules)
		result.damage = roundf(result.damage * power.damage_multiplier)
		_shake_camera(1.6)
	else:
		# O oponente fugiu do alcance durante a bicada: esquiva.
		if attacker.distance_to_opponent() > attacker.attack_range * IMPACT_RANGE_TOLERANCE or result.missed:
			defender.show_miss()
			return
	if result.critical:
		_shake_camera()
	# Mana por acerto: errar custa o dano E a mana.
	attacker.set_mana(attacker.current_mana + (rules.mana_per_critical if result.critical else rules.mana_per_hit))
	defender.set_mana(defender.current_mana + rules.mana_when_hit)
	defender.take_damage(result.damage, result.critical or power != null)
	if not defender.is_alive():
		_end_round_by_ko(attacker)


## Fórmula A (faixa de variância). Separada para poder ser testada sozinha.
## HitChance = clamp(Precisão − Miss, 0, 100)
## Dano = Força × multiplicador × sorteio(1 − variância, 1 + variância); crítico × multiplicador de crítico
static func roll_attack(stats: RoosterStats, match_rules: MatchRules) -> Dictionary:
	var hit_chance := clampf(stats.accuracy - stats.miss_chance, 0.0, 100.0)
	if randf() * 100.0 >= hit_chance:
		return {"missed": true, "critical": false, "damage": 0.0}
	return roll_attack_forced_hit(stats, match_rules)


## A mesma fórmula, mas pulando o sorteio de acerto (usada pela Bicada Certeira).
static func roll_attack_forced_hit(stats: RoosterStats, match_rules: MatchRules) -> Dictionary:
	var critical := randf() * 100.0 < stats.critical_chance
	var variance := match_rules.damage_variance
	var damage := stats.strength * match_rules.damage_multiplier * randf_range(1.0 - variance, 1.0 + variance)
	if critical:
		damage *= match_rules.critical_multiplier
	return {"missed": false, "critical": critical, "damage": maxf(1.0, roundf(damage))}


# --- Habilidades ---------------------------------------------------------------

# --- Itens (Fase 6) ------------------------------------------------------------

## Item de luta do Bolso que a tecla F usa (o primeiro que houver), ou null.
func fight_item() -> ItemData:
	return ItemCatalog.first_owned(_game_state(), ItemData.Kind.FIGHT)


## Pode usar item de luta agora? Só no intervalo entre rounds (inclui o "ROUND 1") e 1 vez por round.
func can_use_fight_item() -> bool:
	return _in_break and round_number > 0 and not _match_over and not _fight_item_used and fight_item() != null


## Usa o item de luta: sai do Bolso agora e o efeito entra quando o round começar.
func use_fight_item() -> bool:
	if not can_use_fight_item():
		return false
	var item := fight_item()
	_game_state().remove_item(item.id)
	_fight_item_used = true
	_queued_item = item
	hud.flash_message("%s!\nentra no começo do round" % item.display_name, item.effect.color if item.effect else Color.WHITE, 1.0)
	_refresh_item_hint()
	return true


func _apply_fight_item(item: ItemData) -> void:
	if item.effect:
		player_rooster.status.apply_status(item.effect.duplicate())


func _refresh_item_hint() -> void:
	var item := fight_item()
	if item == null:
		hud.set_item_hint("")
		return
	var count: int = _game_state().item_count(item.id)
	var state := "pronto" if can_use_fight_item() else ("usado neste round" if _fight_item_used else "só entre rounds")
	hud.set_item_hint("F: %s ×%d (%s)" % [item.display_name, count, state])


## Usa uma cura (Vitamina) na tela de resultado: alivia o cansaço e redesenha o resultado
## (se o galo deixou de estar esgotado, "Próxima luta" volta).
func use_heal_item() -> String:
	var text := ItemCatalog.use_heal(_game_state(), player_data)
	_show_result()
	hud.set_result_message(text)
	return text


## Habilidade do galo no slot (0 = tecla 1, 1 = tecla 2). O oponente só tem uma.
func ability_of(rooster: Rooster, slot := 0) -> AbilityData:
	if rooster == player_rooster:
		return player_slots[slot] if slot < player_slots.size() else null
	return enemy_ability if slot == 0 else null


## true se o galo tem mana suficiente para o custo da habilidade do slot.
func can_afford_ability(rooster: Rooster, slot := 0) -> bool:
	var ability := ability_of(rooster, slot)
	return ability != null and rooster.current_mana >= ability.mana_cost - 0.001


## Ativa a habilidade do slot, se tiver mana para o custo dela. Retorna true se ativou.
func try_activate_ability(rooster: Rooster, slot := 0) -> bool:
	if not _running or not rooster.is_alive() or not can_afford_ability(rooster, slot):
		return false
	var ability := ability_of(rooster, slot)
	rooster.set_mana(rooster.current_mana - ability.mana_cost)
	rooster.show_ability(ability.display_name + "!", ability.color)
	Sounds.play(&"ability")
	if rooster == player_rooster:
		Tutorial.mark_seen(&"ability_used")
	_shake_camera(0.7)
	var target := _opponent_of(rooster)
	match ability.kind:
		AbilityData.Kind.PRECISE_PECK:
			_empowered[rooster] = ability
		AbilityData.Kind.BLEED:
			var bleed := BLEED_STATUS.duplicate() as StatusEffect
			bleed.damage_per_second = ability.bleed_damage_per_second
			bleed.duration = ability.duration
			target.status.apply_status(bleed)
		AbilityData.Kind.RAGE:
			var rage := RAGE_STATUS.duplicate() as StatusEffect
			rage.value = ability.attack_speed_bonus * 100.0
			rage.duration = ability.duration
			rooster.status.apply_status(rage)
			# O próximo ataque já vem mais cedo.
			_cooldowns[rooster] = _cooldowns.get(rooster, 0.0) / (1.0 + ability.attack_speed_bonus)
	if rooster == player_rooster:
		_refresh_ability_buttons()
	return true


func _refresh_ability_buttons() -> void:
	for slot in player_slots.size():
		hud.set_ability_ready(_running and can_afford_ability(player_rooster, slot), slot)
	_refresh_ability_callout()


## Na primeira vez que há mana para uma habilidade, um balão ensina a tecla.
func _refresh_ability_callout() -> void:
	var ready_slot := -1
	if _running and not Tutorial.has_seen(&"ability_used"):
		for slot in player_slots.size():
			if can_afford_ability(player_rooster, slot):
				ready_slot = slot
				break
	if ready_slot < 0:
		if hud.ability_callout:
			hud.set_ability_callout("")
	elif hud.ability_callout == null:
		hud.set_ability_callout("Mana suficiente! Aperte %d" % (ready_slot + 1))


func _clear_effects() -> void:
	hud.set_ability_callout("")
	_empowered.clear()
	for rooster: Rooster in [player_rooster, enemy_rooster]:
		if rooster.status:
			rooster.status.clear_all()


# --- Fim de round e de luta ----------------------------------------------------

func _end_round_by_ko(winner: Rooster) -> void:
	if not _running:
		return
	_running = false
	var loser := _opponent_of(winner)
	loser.play_ko()
	_finish_round(winner, RoundEndReason.KNOCKOUT, not rules.health_resets_each_round)


func _end_round_by_time() -> void:
	_running = false
	hud.set_time(0.0)
	var p := player_rooster.current_health / player_rooster.stats.health
	var e := enemy_rooster.current_health / enemy_rooster.stats.health
	if is_equal_approx(p, e):
		_finish_round(null, RoundEndReason.TIME_DRAW, false)
	else:
		_finish_round(player_rooster if p > e else enemy_rooster, RoundEndReason.TIME_LEAD, false)


## winner = null quando empata (o round não conta para ninguém).
func _finish_round(winner: Rooster, reason: RoundEndReason, ends_match: bool) -> void:
	_clear_effects()
	_in_break = not ends_match
	_refresh_item_hint()
	_last_round_reason = reason
	round_finished.emit(winner, reason)
	var headline: String = {RoundEndReason.KNOCKOUT: "NOCAUTE!", RoundEndReason.TIME_LEAD: "TEMPO!",
		RoundEndReason.TIME_DRAW: "TEMPO! EMPATE", RoundEndReason.EXHAUSTION: "ESGOTADO!"}[reason]
	for slot in 2:
		hud.set_ability_ready(false, slot)
	for rooster: Rooster in [player_rooster, enemy_rooster]:
		rooster.fighting = false
		rooster.wants_to_attack = false
	if winner:
		_wins[winner] += 1
		hud.set_wins(_wins[player_rooster], _wins[enemy_rooster], rules.rounds_to_win)
	var who := "" if winner == null else ("\nround seu" if winner == player_rooster else "\nround do oponente")
	hud.flash_message(headline + who, Color(1.0, 0.85, 0.2) if winner == player_rooster else Color(0.95, 0.45, 0.4), rules.round_break - 0.3)
	if winner and (ends_match or _wins[winner] >= rules.rounds_to_win):
		_decided = true
		_decided_winner = winner
		_decided_result = -1
	await get_tree().create_timer(0.4).timeout
	if winner and winner.is_alive():
		winner.play_victory()
	await get_tree().create_timer(rules.round_break).timeout
	if winner and (ends_match or _wins[winner] >= rules.rounds_to_win):
		_finish_match(winner)
	else:
		start_round()


## Fadiga chegou ao máximo: a luta acaba na hora. Jogador esgotado = derrota parcial
## (mesmo com mais vida); oponente esgotado = vitória do jogador por pontos.
func _end_match_by_exhaustion() -> void:
	if not _running:
		return
	_running = false
	_clear_effects()
	_last_round_reason = RoundEndReason.EXHAUSTION
	var player_out := player_rooster.is_exhausted()
	var winner := enemy_rooster if player_out else player_rooster
	round_finished.emit(winner, RoundEndReason.EXHAUSTION)
	for rooster: Rooster in [player_rooster, enemy_rooster]:
		rooster.fighting = false
		rooster.wants_to_attack = false
	_decided = true
	_decided_winner = winner
	_decided_result = MatchResult.LOSS_PARTIAL if player_out else MatchResult.WIN_POINTS
	var who := "seu galo" if player_out else "o oponente"
	hud.flash_message("ESGOTADO!\n%s não aguenta mais" % who, Color(0.95, 0.45, 0.4) if player_out else Color(1.0, 0.85, 0.2), rules.round_break - 0.3)
	await get_tree().create_timer(rules.round_break).timeout
	_finish_match(winner, MatchResult.LOSS_PARTIAL if player_out else MatchResult.WIN_POINTS)


func _finish_match(winner: Rooster, forced_result := -1) -> void:
	if _match_over:
		return
	_match_over = true
	if forced_result >= 0:
		result = forced_result as MatchResult
	else:
		result = match_result_for(winner == player_rooster, _last_round_reason == RoundEndReason.KNOCKOUT)
	var game_state := _game_state()
	# A luta desgasta: o que subiu de fadiga vira cansaço, mais o desgaste fixo, e o galo
	# gasta saciedade. Treino não gasta nada, mas também não paga nem conta para a arena.
	if not is_training or not rules.training_costs_nothing:
		_wear_rooster()
	last_winnings = 0 if is_training else economy.prize_for(opponent.prize_money, result)
	last_reputation_change = 0 if is_training else economy.reputation_for(result)
	if arena_data and not is_training:
		arena_completed = ArenaRun.record_result(arena_data, fight_index, winner == player_rooster)
		if arena_completed:
			last_winnings += arena_data.completion_money
			last_reputation_change += arena_data.completion_reputation
			# GDD: vencer uma arena completa = +1 estrela no galo (máx. 4; cada uma dá +10 de mana inicial).
			player_data.stars = mini(player_data.stars + 1, RoosterData.MAX_STARS)
	if game_state and not is_training:
		game_state.heal_uses_left = game_state.HEAL_USES_PER_BREAK  # Curas: até 2 entre lutas.
	if game_state:
		game_state.apply_match_result(last_winnings, last_reputation_change)
	_last_player_won = winner == player_rooster
	Sounds.play(&"victory" if _last_player_won else &"defeat")
	_show_result()
	_autosave()
	if winner.is_alive():
		winner.play_victory()
	match_finished.emit(winner, result)


## Resultado da luta a partir de quem venceu e de como acabou o round decisivo.
static func match_result_for(player_won: bool, decided_by_knockout: bool) -> MatchResult:
	if player_won:
		return MatchResult.WIN_KNOCKOUT if decided_by_knockout else MatchResult.WIN_POINTS
	return MatchResult.LOSS_TOTAL if decided_by_knockout else MatchResult.LOSS_PARTIAL


func _show_result() -> void:
	var gs := _game_state()
	var heal := ItemCatalog.first_owned(gs, ItemData.Kind.HEAL)
	var heal_text := ""
	if heal and gs.heal_uses_left > 0:
		heal_text = "Usar %s (×%d)" % [heal.display_name, gs.item_count(heal.id)]
	hud.show_result_screen(result, _wins[player_rooster], _wins[enemy_rooster], is_training,
		last_winnings, last_reputation_change, _result_extra_text(_last_player_won),
		arena_data != null, arena_completed, player_data.can_fight(rules.max_fatigue), heal_text)


func _result_extra_text(player_won: bool) -> String:
	if arena_data == null:
		return ""
	if arena_completed:
		return "ARENA COMPLETA! Bônus R$%d, reputação +%d e %s agora tem %d★" % [arena_data.completion_money,
			arena_data.completion_reputation, player_data.nickname, player_data.stars]
	var next := ArenaRun.next_fight(arena_data)
	if is_training:
		return "O treino não conta para a arena. Luta %d/%d continua esperando." % [next + 1, arena_data.fight_count()]
	if player_won:
		return "Próxima: Luta %d/%d contra %s" % [next + 1, arena_data.fight_count(), arena_data.opponents[next].display_name]
	return "Tente de novo a Luta %d/%d" % [next + 1, arena_data.fight_count()]


func _on_next_match() -> void:
	# Arena: segue para a próxima luta (ou repete a que perdeu). Avulsa: revanche.
	if arena_data and not arena_completed:
		next_player_data = player_data
		next_arena = arena_data
		next_fight_index = ArenaRun.next_fight(arena_data)
		get_tree().reload_current_scene()
		return
	if arena_data and arena_completed:
		_on_go_to_world()
		return
	next_player_data = player_data
	next_opponent = opponent
	get_tree().reload_current_scene()


## Volta ao mundo mantendo o progresso da arena (aparece na porta da arena).
func _on_go_to_world() -> void:
	Hub.spawn_point = &"arena"
	get_tree().change_scene_to_file(HUB_SCENE)


## Volta ao galinheiro: zera o progresso da arena (aparece no quintal).
func _on_back_to_coop() -> void:
	if arena_data:
		ArenaRun.reset()
	Hub.spawn_point = &"coop"
	get_tree().change_scene_to_file(HUB_SCENE)


func _opponent_of(rooster: Rooster) -> Rooster:
	return enemy_rooster if rooster == player_rooster else player_rooster


func _shake_camera(strength := 1.0) -> void:
	if camera == null:
		return
	var t := create_tween()
	for i in 5:
		t.tween_property(camera, "h_offset", randf_range(-0.1, 0.1) * strength, 0.03)
		t.parallel().tween_property(camera, "v_offset", randf_range(-0.07, 0.07) * strength, 0.03)
	t.tween_property(camera, "h_offset", 0.0, 0.04)
	t.parallel().tween_property(camera, "v_offset", 0.0, 0.04)
