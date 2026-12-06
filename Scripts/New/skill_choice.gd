class_name ChoiceSkill
extends Skill
## A VERSATILE skill: pressing its key opens a small menu of options ("cards"); you pick one
## and THAT one is cast. Cooldown starts only when an option is actually chosen.
##
## You write three things in your own subclass:
##   _build_pool()                 -> Array of SkillOption, rebuilt every time the menu opens, so
##                                    options can depend on the unit's other skills, stacks, targets...
##   _execute_option(option, ...)  -> what the chosen option does
##   (optional) _auto_pick(...)    -> which option the AI picks when auto-skills are on
## A "bank" is just a stack counter on the unit (bank_id). Options with cost > 0 spend from it.
##
## While the menu is open: keys 1-4 pick option 1-4, Esc / Q / E / R / right-click cancel.

signal options_opened(skill: ChoiceSkill, options: Array)
signal options_closed(skill: ChoiceSkill)

const MAX_OPTIONS := 4

@export_group("Choice")
## 0 = offer the whole pool. N > 0 = draw N random options each time the menu opens (card-draft feel).
@export var offer_count: int = 0
## Stack id on the unit used as the resource bank. Empty = options are free.
@export var bank_id: StringName = &""

var is_open: bool = false
var _offered: Array = []
var _chosen: SkillOption = null

func _init() -> void:
	needs_target = false          # each option decides for itself whether it has a target
	target_mode = TargetMode.SELF
	type = SkillType.ADVANCED

# ─────────────────────────────────────────────────────────────────────────────
#  OVERRIDE THESE
# ─────────────────────────────────────────────────────────────────────────────
## Every option this skill COULD offer right now. Set enabled = false (and a reason) for
## options that exist but cannot be used at the moment.
func _build_pool() -> Array:
	return []

func _execute_option(_option: SkillOption, _targets: Array) -> void:
	pass

func _can_afford(option: SkillOption) -> bool:
	return bank_id == &"" or option.cost <= 0 or unit.get_stacks(bank_id) >= option.cost

func _pay_cost(option: SkillOption) -> void:
	if bank_id != &"" and option.cost > 0:
		unit.consume_stacks(bank_id, option.cost)

## AI choice when auto-skills are on. Default: the most expensive option it can use.
func _auto_pick(options: Array) -> SkillOption:
	var best: SkillOption = null
	for o in options:
		if best == null or o.cost > best.cost:
			best = o
	return best

# ─────────────────────────────────────────────────────────────────────────────
#  PUBLIC (used by Unit / camera / HUD)
# ─────────────────────────────────────────────────────────────────────────────
func get_bank() -> int:
	return unit.get_stacks(bank_id) if bank_id != &"" else 0

## The pool with affordability applied (what the menu is built from).
func get_options() -> Array:
	var pool: Array = _build_pool()
	for o in pool:
		if o.enabled and not _can_afford(o):
			o.enabled = false
			o.disabled_reason = "Needs %d" % o.cost
	return pool

func get_offered() -> Array:
	return _offered

## Hotkey pressed. Opens the menu; pressing again closes it.
func try_cast(_forced_targets: Array = []) -> bool:
	if is_open:
		close_menu()
		return true
	if not can_cast():
		return false
	_offered = _draw(get_options())
	is_open = true
	unit.open_choice = self
	options_opened.emit(self, _offered)
	unit.choice_opened.emit(self, _offered)
	return true

func commit_index(index: int) -> bool:
	if not is_open or index < 0 or index >= _offered.size():
		return false
	return commit_option(_offered[index])

## Re-checks the option against the CURRENT situation (target may have died, bank may have
## changed), pays for it and casts it. Returns false (menu stays open) if it is not valid any more.
func commit_option(option: SkillOption) -> bool:
	if not is_open or not can_cast():
		return false
	var fresh: SkillOption = null
	for o in get_options():
		if o.id == option.id and o.enabled:
			fresh = o
	if fresh == null:
		return false
	close_menu()
	_run(fresh)
	return true

func close_menu() -> void:
	if not is_open:
		return
	is_open = false
	_offered = []
	if unit != null and unit.open_choice == self:
		unit.open_choice = null
	options_closed.emit(self)
	if unit != null:
		unit.choice_closed.emit(self)

# ─────────────────────────────────────────────────────────────────────────────
#  AI
# ─────────────────────────────────────────────────────────────────────────────
func should_auto_cast() -> bool:
	if not allow_auto_cast and unit.is_player_unit() and type != SkillType.BASIC and type != SkillType.AUTO:
		return false
	if auto_requires_combat and not unit.is_in_combat():
		return false
	return not _usable_options().is_empty()

func try_auto_cast() -> bool:
	if not can_cast():
		return false
	var usable := _usable_options()
	if usable.is_empty():
		return false
	var pick := _auto_pick(usable)
	if pick == null:
		return false
	_run(pick)
	return true

# ─────────────────────────────────────────────────────────────────────────────
func _can_cast() -> bool:
	return not _usable_options().is_empty()

func _usable_options() -> Array:
	var out: Array = []
	for o in get_options():
		if o.enabled:
			out.append(o)
	return out

func _run(option: SkillOption) -> void:
	_chosen = option
	_pay_cost(option)
	_finish_cast([])      # cooldown, lockout, signals ... then _execute() below
	_chosen = null

func _execute(targets: Array) -> void:
	if _chosen != null:
		_execute_option(_chosen, targets)

func _draw(pool: Array) -> Array:
	var list := pool.duplicate()
	if offer_count > 0 and list.size() > offer_count:
		list.shuffle()
		list = list.slice(0, offer_count)
	if list.size() > MAX_OPTIONS:
		push_warning("%s offers more than %d options - extra ones are dropped (use offer_count)." % [skill_name, MAX_OPTIONS])
		list = list.slice(0, MAX_OPTIONS)
	return list

func _exit_tree() -> void:
	is_open = false
