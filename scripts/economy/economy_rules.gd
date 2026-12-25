class_name EconomyRules
extends Resource
## Regras de dinheiro e reputação das lutas (GDD seção 4).
## Arquivo: res://data/economy/economy_rules.tres. Ajuste no Inspector.
##
## Não há apostas: cada oponente tem um prêmio fixo (OpponentProfile.prize_money) e o
## jogador recebe uma parte dele conforme o resultado.

@export_group("Pagamento (parte do prêmio)")
## Venceu o round decisivo por nocaute.
@export_range(0.0, 1.0, 0.05) var payout_knockout: float = 1.0
## Venceu no tempo (saldo de vida).
@export_range(0.0, 1.0, 0.05) var payout_points: float = 0.75
## Perdeu, mas o galo terminou de pé.
@export_range(0.0, 1.0, 0.05) var payout_loss_partial: float = 0.1
## Perdeu por nocaute.
@export_range(0.0, 1.0, 0.05) var payout_loss_total: float = 0.0

@export_group("Reputação por resultado")
@export var reputation_knockout: int = 3
@export var reputation_points: int = 2
@export var reputation_loss_partial: int = 0
@export var reputation_loss_total: int = -1


## Parte do prêmio que o jogador recebe.
func payout_for(result: BattleManager.MatchResult) -> float:
	match result:
		BattleManager.MatchResult.WIN_KNOCKOUT:
			return payout_knockout
		BattleManager.MatchResult.WIN_POINTS:
			return payout_points
		BattleManager.MatchResult.LOSS_PARTIAL:
			return payout_loss_partial
	return payout_loss_total


func reputation_for(result: BattleManager.MatchResult) -> int:
	match result:
		BattleManager.MatchResult.WIN_KNOCKOUT:
			return reputation_knockout
		BattleManager.MatchResult.WIN_POINTS:
			return reputation_points
		BattleManager.MatchResult.LOSS_PARTIAL:
			return reputation_loss_partial
	return reputation_loss_total


## Dinheiro que o jogador ganha contra um oponente que vale `prize_money`.
func prize_for(prize_money: int, result: BattleManager.MatchResult) -> int:
	return roundi(prize_money * payout_for(result))
