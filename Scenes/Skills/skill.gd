class_name Skill
extends Node
## Base class for EVERY skill: basic attack, autoskill, advanced skill, end skill.
## To make a new skill: create a script that `extends Skill`, set the exports in _init()
## (or in the inspector), and override _execute(targets). Then drop the script (or a
## scene whose root uses it) into UnitData.skills.

signal casted(skill: Skill, targets: Array)

enum SkillType {
	BASIC,     # auto  - cooldown 1.0x attack cooldown by default
	AUTO,      # auto  - cooldown 3.0x attack cooldown by default
	ADVANCED,  # manual - Adv.Skill-1 / Adv.Skill-2 ... (order in UnitData.skills = key slot)
	ENDING,    # manual - End.Skill (you can give a unit several)
}

enum TargetMode {
	ENEMIES_IN_ATTACK_RANGE, # what the unit could hit with a normal attack (closest first)
	CURRENT_TARGET,          # forced target if any, otherwise the unit's current target
	SELF,
	ENEMIES_IN_RADIUS,       # around the caster, uses `radius`
	ALLIES_IN_RADIUS,        # around the caster (includes the caster), uses `radius`
	LOWEST_HP_ALLY,          # the most wounded ally inside `radius`
}

@export var skill_name: String = "Skill"
@export var icon: Texture2D = null
@export_multiline var description: String = ""
@export var type: SkillType = SkillType.AUTO
@export var form_id: String = ""

@export_group("Cooldown")
## Cooldown = cooldown_mult x the unit's attack cooldown (1.0, 3.0, 1.2 ...). Ignored if cooldown_seconds > 0.
@export var cooldown_mult: float = 3.0
## Fixed cooldown in seconds. 0 = use cooldown_mult instead.
@export var cooldown_seconds: float = 0.0
## false = the skill starts on cooldown when the unit spawns.
@export var start_ready: bool = true
## Casting this skill delays the next basic attack by (lockout_basic x attack cooldown).
## 1.0 = "this cast replaces one basic attack". Ignored for the basic attack itself.
@export var lockout_basic: float = 0.0

@export_group("Auto cast")
## Player units only: may this MANUAL (Adv./End.) skill be cast by the AI when auto-skills are on (key T)?
@export var allow_auto_cast: bool = true
## true = the AI only casts it while the unit is fighting (chasing/attacking). Good for buffs and ults.
@export var auto_requires_combat: bool = false

@export_group("Targeting")
@export var target_mode: TargetMode = TargetMode.ENEMIES_IN_ATTACK_RANGE
@export var radius: float = 3.0
## Max targets. -1 = unit.attack_count for ENEMIES_IN_ATTACK_RANGE, unlimited for the rest.
@export var max_targets: int = -1
## true = the cast is cancelled if no target was found (no wasted cooldown).
@export var needs_target: bool = true

var unit: Unit = null          # set by Unit._load_skills before add_child (same as passives)
var cooldown_left: float = 0.0

func _ready() -> void:
	if not start_ready and unit != null:
		cooldown_left = get_cooldown()
	_on_equipped()

func _physics_process(delta: float) -> void:
	if cooldown_left > 0.0:
		cooldown_left = maxf(0.0, cooldown_left - delta)

# ─────────────────────────────────────────────────────────────────────────────
#  PUBLIC API  (UI, camera, unit)
# ─────────────────────────────────────────────────────────────────────────────
## Total cooldown in seconds RIGHT NOW. Override for custom rules, e.g. an Adv. skill
## whose cooldown depends on the other Adv. skills of the unit:
##   func get_cooldown(): return super() + 2.0 * unit.get_skills(SkillType.ADVANCED).size()
func get_cooldown() -> float:
	if cooldown_seconds > 0.0:
		return cooldown_seconds
	if unit == null:
		return cooldown_mult
	return cooldown_mult * unit.get_attack_cooldown()

## 1.0 = just cast, 0.0 = ready. Handy for UI fill bars.
func get_cooldown_ratio() -> float:
	var total := get_cooldown()
	if total <= 0.0:
		return 0.0
	return clampf(cooldown_left / total, 0.0, 1.0)

func is_ready() -> bool:
	return cooldown_left <= 0.0

func can_cast() -> bool:
	if unit == null or not is_instance_valid(unit) or not unit.is_alive():
		return false
	return is_ready() and _can_cast()

## Should the AI cast this on its own right now? (Only asked when is_ready()).
func should_auto_cast() -> bool:
	if auto_requires_combat and not unit.is_in_combat():
		return false
	return not _get_targets().is_empty()

## How the AI casts it. Same as try_cast() for normal skills; ChoiceSkill picks an option by itself.
func try_auto_cast() -> bool:
	return try_cast()

## Try to cast. forced_targets lets code/UI supply targets instead of _get_targets().
func try_cast(forced_targets: Array = []) -> bool:
	if not can_cast():
		return false
	var targets: Array = forced_targets if not forced_targets.is_empty() else _get_targets()
	if needs_target and targets.is_empty():
		return false
	_finish_cast(targets)
	return true

## Starts the cooldown, runs the effect, fires the signals. Everything after "yes, cast it".
func _finish_cast(targets: Array) -> void:
	cooldown_left = get_cooldown()
	_apply_basic_lockout()
	_execute(targets)
	casted.emit(self, targets)
	unit._on_skill_cast(self, targets)

# ─────────────────────────────────────────────────────────────────────────────
#  HELPERS for subclasses
# ─────────────────────────────────────────────────────────────────────────────
## Hit one target for (atk_mult x the unit's attack). 1.2 = 120% ATK.
## dmg_type = -1 uses the unit's own damage type.
func damage(target: Node, atk_mult: float, dmg_type: int = -1) -> int:
	return unit.deal_damage(target, int(round(unit.get_damage() * atk_mult)), dmg_type, self)

func _limit(list: Array) -> Array:
	if max_targets > 0 and list.size() > max_targets:
		return list.slice(0, max_targets)
	return list

func _apply_basic_lockout() -> void:
	if lockout_basic <= 0.0 or type == SkillType.BASIC:
		return
	var b := unit.get_basic_skill()
	if b != null:
		b.cooldown_left = maxf(b.cooldown_left, lockout_basic * unit.get_attack_cooldown())

# ─────────────────────────────────────────────────────────────────────────────
#  OVERRIDE THESE
# ─────────────────────────────────────────────────────────────────────────────
## Called once when the skill is added to the unit.
func _on_equipped() -> void:
	pass

## Extra cast condition (resources, stacks, hp% ...). Cooldown is already checked.
func _can_cast() -> bool:
	return true

## Who does this skill hit? Override for fully custom targeting.
func _get_targets() -> Array:
	match target_mode:
		TargetMode.ENEMIES_IN_ATTACK_RANGE:
			var n: int = unit.attack_count if max_targets < 0 else max_targets
			return unit.get_attack_pool().slice(0, maxi(n, 1))

		TargetMode.CURRENT_TARGET:
			var t: Node = unit.forced_target if unit.has_forced_target() else unit.current_target
			if t != null and is_instance_valid(t) and t.health > 0:
				return [t]
			return []

		TargetMode.SELF:
			return [unit]

		TargetMode.ENEMIES_IN_RADIUS:
			var origin := unit.global_position
			var list: Array = unit.get_enemies_in_radius(origin, radius)
			list.sort_custom(func(a, b):
				return origin.distance_squared_to(a.global_position) < origin.distance_squared_to(b.global_position)
			)
			return _limit(list)

		TargetMode.ALLIES_IN_RADIUS:
			return _limit(unit.get_allies_in_radius(unit.global_position, radius))

		TargetMode.LOWEST_HP_ALLY:
			var best: Node = null
			var best_ratio := 2.0
			for a in unit.get_allies_in_radius(unit.global_position, radius):
				var ratio := float(a.health) / float(maxi(a.max_health, 1))
				if ratio < best_ratio:
					best_ratio = ratio
					best = a
			return [] if best == null else [best]
	return []

## THE EFFECT. Deal damage, apply buffs, add stacks, spawn things...
func _execute(_targets: Array) -> void:
	pass
