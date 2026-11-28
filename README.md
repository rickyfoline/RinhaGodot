# Rinha de Galo

RPG de criação e rinha de galos voxel, feito em **Godot 4.7** com GDScript.

- Plano do MVP: `Docs/MVP_Godot_Fases.md` (no Obsidian do projeto)
- Fase atual: **0 — Setup**

## Como abrir

1. Abra o Godot 4.7 → **Import** → escolha o `project.godot` desta pasta.
2. Aperte **F5** para rodar.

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
| Pegar / soltar | E |
| Confirmar | Enter / clique |
| Voltar | Backspace |
| Pausar | Esc / P |
| Habilidade | Q |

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
