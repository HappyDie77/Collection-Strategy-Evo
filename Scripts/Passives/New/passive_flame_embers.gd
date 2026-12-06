extends Passive
## EXAMPLE form passive: only active in the "flame" form (form_id).
## Skill hits deal +10% of the damage again as true damage ("embers").
## NOTE the `source != null` check: our own extra hit also fires _on_hit_dealt. Because it
## has no source skill, it is ignored here, so there is no infinite loop.

@export var ember_percent: float = 0.10

func _init() -> void:
	form_id = &"flame"

func _on_hit_dealt(target: Node, amount: int, source: Skill) -> void:
	if source == null:
		return
	var extra := int(amount * ember_percent)
	if extra > 0:
		unit.deal_damage(target, extra, UnitData.DamageType.TRUE, null)

func apply_bonus(u: Unit) -> void:
	u.attack_speed_pct_bonus += 0.10     # also only while in the flame form
