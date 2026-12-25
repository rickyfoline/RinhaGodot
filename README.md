# Rinha de Galo

RPG de criação e rinha de galos voxel, feito em **Godot 4.7** com GDScript.

- Plano do MVP: `Docs/MVP_Godot_Fases.md` (no Obsidian do projeto)
- Fase atual: **0 — Setup**

## Como abrir

1. Abra o Godot 4.7 → **Import** → escolha o `project.godot` desta pasta.
2. Aperte **F5** para rodar. O jogo abre no menu principal.

## Pastas

| Pasta | O que tem |
|---|---|
| `art/` | Modelos voxel (`.glb`), texturas e ícones |
| `audio/` | Música e efeitos |
| `data/` | Números e conteúdo editáveis no Inspector (`.tres`) |
| `scenes/` | Níveis e objetos 3D |
| `scripts/` | Código; `autoload/` tem `GameState` (estado global) e `SaveManager` (save) |
| `ui/` | Telas de interface |
| `tests/` | Testes que rodam sem abrir o editor |

## Controles

| Ação | Teclas |
|---|---|
| Andar | W A S D / setas |
| Correr | Shift |
| Pular | Espaço |
| Pegar / soltar / interagir | E |
| (carregando) | anda mais devagar, não corre |
| Girar a câmera (mundo) | segurar botão direito do mouse |
| Zoom (mundo) | roda do mouse |
| Confirmar | Enter / clique |
| Voltar | Backspace |
| Pausar | Esc / P |
| Missões | M |
| Guia do Criador | H |
| Habilidades do galo (luta) | 1 e 2 |

## Testes

```
godot --headless --path . --script res://tests/test_phase0.gd
```

## Personagem voxel modular

- `scripts/characters/voxel_character.gd` (`VoxelCharacter`): monta o personagem cubo a cubo. A base é sempre a mesma, e cada parte (Head, Torso, ArmL, ArmR, LegL, LegR) é um nó com o pivô na articulação, pronto para animar.
- `scripts/characters/character_look.gd` (`CharacterLook`): cores e peças de um tipo de personagem (camisa rasgada, bermuda, sandália ou bota, luva, cinto de couro ou de corda).
- `data/characters/looks/heir_look.tres` (Herdeiro) e `nobody_look.tres` (Zé Ninguém). Para criar um tipo novo, duplique um `.tres` e troque as cores no Inspector.
- Vitrine: abra `scenes/characters/character_preview.tscn` e aperte **F6**. As setas giram os personagens e o Espaço pausa o giro.
- Teste: `godot --headless --path . --script res://tests/test_characters.gd` deve imprimir `CHARACTERS_OK`.

## Fase 3 — Galo

- `scripts/roosters/rooster_stats.gd` (`RoosterStats`): atributos do GDD (Vida, Estamina, Força, Precisão, Vel. de Ataque, Crítico, Miss, Mana).
- `scripts/roosters/rooster_species.gd` (`RoosterSpecies`) + `data/species/caipira.tres` (Tier 1) e `fighter.tres` (Combatente, Tier 2).
- `scripts/roosters/rooster_data.gd` (`RoosterData`): o galo do jogador (espécie, apelido, atributos, estrelas, saciedade). Vai para o save. Cada estrela dá +10 de mana no começo da luta.
- `scripts/roosters/status_effect.gd` (`StatusEffect`) + `data/status/*.tres`: Fúria e Sangramento funcionam; Stun, Depressão, Taquicardia e Bêbado existem só como dados.
- `scripts/roosters/status_controller.gd` (`StatusController`): aplica, conta o tempo e tira os status; recalcula os atributos sem mexer na vida atual.
- `scripts/roosters/rooster.gd` + `scenes/roosters/rooster.tscn`: o galo do protótipo, agora lendo a espécie e com status acima da cabeça.
- Vitrine: `scenes/roosters/rooster_showcase.tscn` (F6). Tecla 1 = Fúria, 2 = Sangramento, Espaço = limpar.
- Teste: `godot --headless --path . --script res://tests/test_phase3.gd` deve imprimir `FASE3_OK`.

## Fase 4 — Combate (parte 1)

- `scenes/combat/match_arena.tscn`: a luta do protótipo (arena voxel, câmera, rounds, mana, 3 habilidades). Aperte **F6** nela para lutar: teclas 1/2/3 escolhem a habilidade, Espaço ativa, R reinicia.
- `scripts/combat/battle_manager.gd`: usa o `RoosterData` do jogador (estrelas = +10 de mana inicial cada) e um `OpponentProfile`. Fúria e Sangramento agora são status. Enums `RoundEndReason` e `MatchResult` (nocaute 100%, pontos 75%, derrota parcial 10%, derrota total 0%).
- `scripts/combat/opponent_profile.gd` + `data/opponents/`: Zé do Brejo (Afobado, Fúria), Tião Espora (Esperto, Esporada), Coronel Bento (Mestre, Combatente, Bicada Certeira). Para testar outro oponente, troque o `Default Opponent` do BattleManager no Inspector.
- `scripts/combat/enemy_ai.gd`: a IA escolhe a hora da habilidade (guarda mana quando está ganhando, usa para terminar, no desespero ou no fim do round).
- `scripts/ui/match_hud.gd`: tela de resultado com o tipo de vitória/derrota, o prêmio e os botões "Próxima luta" e "Voltar ao galinheiro".
- Teste: `godot --headless --path . --script res://tests/test_phase4.gd` deve imprimir `FASE4_OK`.
- Simulação de equilíbrio: `godot --headless --path . --script res://tests/sim_matches.gd` (variáveis N, OPP e PLAYER).

## Fase 5 — Economia (sem apostas)

- Não há apostas. Cada oponente tem um **prêmio fixo** (`prize_money` em `data/opponents/`): Zé do Brejo R$15, Tião Espora R$25, Coronel Bento R$40.
- `data/economy/economy_rules.tres`: parte do prêmio por resultado (nocaute 100%, pontos 75%, derrota de pé 10%, nocauteado 0%) e a reputação.
- Antes da luta aparece o cartão com **Lutar**, **Treinar** (sem prêmio, sem cansaço, não conta para a arena) e **Voltar ao mundo**.
- Abandonar uma luta valendo prêmio (R ou "Sair para o menu") cansa o galo como uma luta.
- `scripts/ui/money_hud.gd` (autoload `MoneyHud`): dinheiro e reputação no canto.
- Teste: `godot --headless --path . --script res://tests/test_phase5.gd` deve imprimir `FASE5_OK`.

## Missões (dinheiro sem lutar)

- Uma missão por vez. Quem tem serviço mostra "!"; dá para aceitar na conversa ou no **Quadro de Serviços** (tecla M). Depois de feita, volta em 5 minutos.

| Missão | Quem pede | O que fazer | Paga |
|---|---|---|---|
| Ovos fujões | Dona Cida | achar 6 ovos no Bairro | R$12, reputação +1 |
| Frete de ração | Seu Tonho | levar 2 sacos da Loja Agro | R$15, +1 |
| Pintinhos à solta | Juvenal | pegar 3 pintinhos que fogem | R$18, +2 |
| Ervas de benzer | Nhá Rosa | colher 6 ervas no campo | R$14, +1 |
| Marmita quente | Buteco do Zé | 4 entregas em 45 s | R$20, +2 |
| Feno no celeiro | Celeiro | guardar 3 fardos | R$16, +1 e 1 ração |

- Cada missão é um `.tres` em `data/missions/` (recompensa, prazo, posições e textos editáveis).
- Código: `scripts/missions/` (`MissionLog` = regras e save, `MissionRunner` = mundo, `MissionScreen` = quadro).
- Teste: `tests/test_missions.gd` deve imprimir `MISSOES_OK`.

## Tutorial e Guia do Criador

- Jogo novo mostra um passo a passo no canto direito (9 passos; 10 para o Zé Ninguém), com marcador na tela. Dá para pular. Terminar paga R$10, uma vez.
- Primeira vez na luta, no galinheiro, na loja, no Mercado Negro e nas missões: cartão de dica. Na luta, um balão ensina a tecla da habilidade.
- **Guia do Criador** (H ou menu de pausa) guarda as dicas e tem "Refazer tutorial".
- Textos em `data/tutorial/`; código em `scripts/tutorial/`.
- Teste: `tests/test_tutorial.gd` deve imprimir `TUTORIAL_OK`.

## Fadiga, regeneração e mana por acerto

- **Fadiga (0–100)** em duas camadas no `RoosterData`: `tiredness` (cansaço, recupera com descanso e comida no quintal, Fase 8) e `wear` (desgaste da carreira, nunca volta). Fadiga no máximo = o galo não luta.
- **Na luta** a fadiga sobe com o tempo e com cada ataque (a Estamina freia a subida). Se o seu galo esgotar = derrota parcial, mesmo com mais vida. Se o oponente esgotar = vitória por pontos. Barra laranja abaixo da mana na HUD.
- **Vida** não volta cheia entre rounds: no intervalo o galo recupera parte do que falta (mais quanto menor a fadiga). Durante o round regenera `regen_base` (3/s) com fadiga 0, caindo até `regen_min` (0,3/s) perto do máximo. Nocaute encerra a luta.
- **Mana**: regeneração passiva baixa (6/s) e o resto vem de acertos (+12, crítico +18) e de levar golpes (+5). Errar custa o dano e a mana.
- Tudo ajustável em `data/combat/match_rules.tres` (grupos Fadiga, Regeneração de vida e Mana).
- Teste: `godot --headless --path . --script res://tests/test_fatigue.gd` deve imprimir `FADIGA_OK`.

## Mundo (HUB) — Fases 2 e 7

- Cena principal: `scenes/world/hub.tscn`. O mundo é montado por código em cubos (`scripts/world/hub.gd`), com 4 zonas ligadas por estradas de terra:
  - **Seu Quintal** (sul): casa, **Galinheiro** e o canto de **Cruzamentos** (genética, em breve).
  - **Bairro** (oeste): 4 casinhas com vizinhos (Dona Cida, Seu Tonho, Juvenal, Nhá Rosa). Conversar e roubar galos chegam depois.
  - **Comércio** (leste): Loja Agro, Buteco do Zé e Banca (lojas na Fase 6).
  - **Fazenda** (norte): celeiro e a **Arena da Fazenda**.
- Chegue perto de algo e aperte **E**. O que ainda não existe mostra "em breve".
- **Arena da Fazenda** (`data/world/farm_arena.tres`): 3 lutas em sequência (Zé do Brejo → Tião Espora → Coronel Bento). Perdeu, repete a mesma luta. Vencer a 3ª dá bônus de R$30 e reputação +5. "Ir ao mundo" guarda em qual luta você está; entrar no **Galinheiro** zera a arena.
- **Jogo novo**: sem save, você começa como Herdeiro com R$50, o galo Caipira "Carijó" e 3 Rações de Milho (a escolha de personagem vem na Fase 1).
- HUD do mundo (`scripts/ui/hub_hud.gd`): painel do galo (fadiga, cansaço, desgaste), progresso da arena, texto "E: ..." e avisos.
- Jogador: `scenes/player/player.tscn` (`scripts/player/player.gd`). As cenas do mundo são geradas por `tools/build_world_scenes.gd`.
- Teste: `godot --headless --path . --script res://tests/test_hub.gd` deve imprimir `HUB_OK`.

## Fase 8 — Galinheiro

- Aperte **E** no galinheiro do quintal: abre a tela do **slot 1** (o galo que luta). Entrar no galinheiro zera o progresso da arena.
- Barras de **Saciedade**, **Cansaço** e **Desgaste**, mais a fadiga total e o desempenho na luta.
- **Alimentar** gasta 1 Ração de Milho do Bolso (+35 de saciedade, até 100).
- **Descansar** tira até 40 de cansaço (metade disso com o papo vazio) e gasta 10 de saciedade. O desgaste nunca volta.
- **Fome na luta**: Força e Velocidade de Ataque caem até 70% com o papo vazio (a HUD da luta avisa "Com fome"). Cada luta gasta 25 de saciedade.
- Números: `data/coop/coop_rules.tres` (descanso, ração inicial), `data/items/feed_corn.tres` (ração) e o grupo Saciedade de `data/combat/match_rules.tres`.
- Bolso: `GameState.add_item / remove_item / item_count` (cada tipo de item ocupa 1 dos 6 espaços).
- Teste: `godot --headless --path . --script res://tests/test_coop.gd` deve imprimir `GALINHEIRO_OK`.

## Animação do personagem sem rig

- `scripts/characters/character_animator.gd` (`CharacterAnimator`): animação procedural, sem esqueleto, no mesmo estilo dos galos. É o nó `Animator` dentro de `scenes/player/player.tscn`. O personagem se move só saltitando: o corpo inteiro dá um pulinho a cada passo, achata no chão e estica no alto, inclina para a frente correndo, ginga de lado e inclina para dentro das curvas. No pulo estica; no pouso achata com um quique. Braços e pernas ficam parados (campo `Animate Limbs` desligado). Ligando esse campo, pernas e braços passam a balançar nas articulações.
- Números da animação: `data/characters/anim/player_anim.tres` (`CharacterAnimSettings`). Edite no Inspector.
- Pátio de teste: abra `scenes/characters/character_playground.tscn` e aperte **F6** (caixotes para pular; 1 = Herdeiro, 2 = Zé Ninguém; botão direito + mouse gira a câmera).
- Para animar outro VoxelCharacter: adicione um nó `Node` com o script `character_animator.gd`, aponte `Character` para o modelo e `Body` para o `CharacterBody3D` que anda.
- Teste: `godot --headless --path . --script res://tests/test_character_motion.gd` deve imprimir `CHARACTER_MOTION_OK`.

## Fase 6 — Loja Agro

- No Comércio, aperte **E** na porta da **Loja Agro**. Ir à loja no meio da arena não zera o progresso. O Buteco dá a missão da marmita; a Banca segue "em breve".
- Tela de loja genérica (`scripts/shops/shop_screen.gd` + `ShopData`): lista, detalhe do item, confirmação "Comprar X por R$Y?", avisos de saldo insuficiente e Bolso cheio. As outras lojas usam a mesma tela com outro `.tres` em `data/shops/`.
- Itens (`data/items/`, editáveis no Inspector):

| Item | Preço | Efeito |
|---|---|---|
| Ração de Milho | R$5 | Saciedade +35 (no galinheiro) |
| Ração Reforçada | R$12 | Saciedade +70 (no galinheiro) |
| Vitamina do Galo | R$15 | Cansaço −30, até 2 usos entre uma luta e outra (no galinheiro ou na tela de resultado) |
| Pimenta Malagueta | R$10 | Força +30% por 8 s. Na luta, tecla **F** entre rounds (também no "ROUND 1"), 1 vez por intervalo |

- A Vitamina deixa continuar a arena sem voltar ao galinheiro (que zera a arena). Se o galo terminou esgotado, usar a Vitamina no resultado traz de volta "Próxima luta".
- Teste: `godot --headless --path . --script res://tests/test_shop.gd` deve imprimir `LOJA_OK`.

## Fase 1 — Menus e fluxo

- Cena principal: `ui/main_menu.tscn` com **Continuar** (só aparece com save), **Iniciar**, **Opções** e **Sair**. Fundo 3D com os personagens e um galo.
- **Iniciar** → escolha de personagem (`ui/character_select.tscn`): um card por `CharacterOption` em `data/characters/*.tres`, com intro curta (Voltar / Começar).
  - **Herdeiro** (`heir.tres`): R$50, reputação 5, o galo Carijó e 3 rações.
  - **Zé Ninguém** (`nobody.tres`): R$0, reputação 0, 1 ração e nenhum galo. No Bairro, 3 vizinhos têm galo solto no quintal: chegue perto, aperte **E** para pegar o galo no colo e leve até o galinheiro para roubar (Dona Cida e Seu Tonho: Caipira, reputação −3; Juvenal: Lutador, reputação −6). Dá para roubar enquanto houver baia livre no galinheiro.
- **Pausa** (Esc ou P, no mundo e na luta): Retomar, Guia do Criador, Opções e Sair para o menu (salva; luta em andamento é abandonada). Não abre por cima do galinheiro e da loja, onde o Esc fecha a tela.
- **Opções**: volume de Música e Efeitos (buses de áudio em `default_bus_layout.tres`), tela cheia e resolução. Ficam em `user://settings.cfg` (autoload `Settings`).
- **Save** automático (`user://save_01.json`): ao começar, ao chegar no mundo, depois das lutas, ao fechar galinheiro e loja, ao roubar e ao sair para o menu. **Continuar** volta ao mesmo estado, no quintal.
- Teste: `godot --headless --path . --script res://tests/test_menus.gd` deve imprimir `MENUS_OK` (o teste guarda e devolve o seu save e as suas opções).

## Galos únicos, ovo e Mercado Negro

- Cada galo nasce com **atributos aleatórios** (±15% da espécie) e **1 ou 2 habilidades** próprias (Bicada Certeira, Esporada, Fúria). Não há mais escolha de habilidade antes da luta: o galo usa as dele, nas teclas **1** e **2**, cada uma com seu custo de mana.
- **Treino** não gasta o galo: sem cansaço, desgaste nem fome (regra `training_costs_nothing` em `MatchRules`).
- **Galinheiro com 2 baias.** "Levar para a luta" escolhe o galo ativo. **Descansar** tira o cansaço e prende o galo na baia por **10 minutos reais**: nesse tempo ele não descansa de novo, não luta e não pode ser vendido.
- **Ovo:** com 2 galos, cada um gasta 20 de saciedade e o ninho recebe um ovo. Ele choca em **10 minutos reais** (precisa de baia livre). O filhote herda a média dos pais com variação e pode herdar as habilidades deles.
- **Mercado Negro** (Comércio): vende galos. Roubado vale **R$5–10**, criado **R$25–40**, os outros R$10–15, conforme a qualidade dos atributos.
- Os relógios usam a hora real, então o tempo passa também com o jogo fechado.
- Teste: `godot --headless --path . --script res://tests/test_breeding.gd` deve imprimir `CRIACAO_OK`.

## Pelagens e cor do tier

- Os galos voxel usam uma textura de paleta pequena (uma "casa" de 16×16 px por cor). `RoosterPainter` (`scripts/roosters/rooster_painter.gd`) copia essa textura e repinta as casas, então o mesmo `.glb` serve para todas as cores.
- **Pelagem** (`RoosterCoat`, um `.tres` por pelagem em `data/coats/`): troca o corpo, as asas/cauda e o peito. `weight` = chance no sorteio. `Original da espécie` mantém as cores do modelo.
- **Cor do tier** (`data/coats/coat_rules.tres`): crista e pontas da cauda sempre com a cor do tier, para a raridade ser visível. T1 vermelho natural, T2 prata, T3 roxo, T4 azul-safira, T5 dourado com brilho (`tier_glow`).
- Cada espécie diz quais casas da paleta são corpo, asas, peito e destaque (grupo **Cores do modelo** no Inspector do `.tres` da espécie).
- A pelagem fica em `RoosterData.coat_id`: sorteada em `create_random`, herdada no ovo (`breed`: 45% de cada pai, 10% de pelagem nova) e salva no save. Galo sem pelagem aparece com as cores da espécie.
- Teste: `godot --headless --path . --script res://tests/test_coats.gd` deve imprimir `COATS_OK`.

## Fase 2 — Pegar e carregar galos

- **Itens vão direto para o Bolso.** No quintal há um Saco de Ração: **E** põe +3 Ração de Milho no Bolso (1 vez por jogo, salvo em `feed_sack_stored`).
- **Galos são carregados no colo.** `Grabbable` (`scripts/world/grabbable.gd`): **E** pega o galo (vai para a frente do peito, braços esticados, acompanha os pulinhos) e **E** de novo solta (cai na frente do jogador). Os seus galos ficam soltos no cercadinho do galinheiro.
- **Roubar = levar para casa.** E no galo do vizinho pega ele no colo (precisa de baia livre). O roubo só conta ao soltar o galo na porta do galinheiro ("E: Guardar … no galinheiro"): aí ele entra numa baia e a reputação cai. Solto no caminho, ele fica no chão; saindo do mundo sem guardar, volta para o vizinho.
- Carregando, o jogador anda a 85% da velocidade e não corre.
- Teste: `godot --headless --path . --script res://tests/test_grab.gd` deve imprimir `PEGAR_OK`.

## Fase 9 — Fechamento do MVP

- **Sons temporários** (`audio/sfx/*.wav`, gerados por `python3 tools/make_sfx.py`): bicada, crítico, errou, habilidade, vitória, derrota, clique de botão, compra/venda, erro e pegar galo. Tocam no bus **SFX** pelo autoload `Sfx`; de qualquer script use `Sounds.play(&"hit")`. Todo botão faz clique sozinho.
- **Windows:** o preset "Windows" está em `export_presets.cfg` (sai em `build/windows/RinhaDeGalo.exe`, com o jogo embutido). No editor: Projeto → Exportar → Windows. Pela linha de comando: `godot --headless --path . --export-release "Windows" build/windows/RinhaDeGalo.exe` (precisa dos export templates 4.7.2).
- **Playtest automático** do critério de pronto: `godot --headless --path . --script res://tests/test_mvp_flow.gd` deve imprimir `MVP_OK` (menu → Herdeiro → arena → vence, perde, repete, vence a 3ª → prêmio → galinheiro).
- Teste dos sons: `tests/test_sfx.gd` → `SFX_OK`.
