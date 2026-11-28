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
