extends CharacterBody3D
class_name Unit

@export var data: UnitData
## ONE script for both sides. "Team1" = player. "Team2" = enemy: no manual move, no manual
## skill keys, no auto-battle route. Enemies keep all the combat AI and auto-cast every skill.
@export var team: String = "Team1"

@export_group("Auto Battle")
enum ManualMoveBehavior {
	RESUME_AFTER_MOVE,
	DISABLE_AFTER_MOVE
}
@export var auto_enabled: bool = true
@export var manual_move_behavior: ManualMoveBehavior = ManualMoveBehavior.RESUME_AFTER_MOVE
## Seconds to wait after manual movement before auto-battle resumes.
## 0 = resume immediately. -1 = never resume automatically.
@export var manual_resume_delay: float = 0.0
@export_group("")


# ─── Nodes ────────────────────────────────────────────────────────────────────
@onready var mesh_instance: MeshInstance3D  = $MeshInstance3D
@onready var nav_agent: NavigationAgent3D   = $NavigationAgent3D
@onready var passive_container              = $Passives
@onready var attack_area: Area3D            = $AttackRange
@onready var attack_shape: CollisionShape3D = $AttackRange/AttackShape
@onready var defend_area: Area3D            = $DefendRange
@onready var defend_shape: CollisionShape3D = $DefendRange/DefendShape
@onready var ranged_area: Area3D            = $RangedRange
@onready var ranged_shape: CollisionShape3D = $RangedRange/RangedShape

const GRAVITY := 9.8
const MAX_BUFF_DURATION := 30.0    # no buff/stack can be kept alive forever
const MAX_STACK_DURATION := 30.0
const MAX_ADV_SKILLS := 4          # keys 1-4
const MAX_END_SKILLS := 3          # keys Q, E, R

# ─── State Machine ────────────────────────────────────────────────────────────
# IDLE      : nothing to do, evaluates every frame
# CHASING   : moving toward a detected enemy (AI-controlled)
# ATTACKING : enemy in reach, unit stands still and fights (skills fire automatically)
# MANUAL    : player-issued move command, AI suspended until arrival
# ADVANCING : NEW - autobattler walk. Follows the dungeon route / hunts the room's enemies.
#             Only used by player units in "Attack" mode while auto is on.
enum CombatState { IDLE, CHASING, ATTACKING, MANUAL, ADVANCING }
var combat_state: CombatState = CombatState.IDLE

# ─── Stats ────────────────────────────────────────────────────────────────────
var max_health: int
var base_damage: int
var base_speed: float
var base_armor: int
var base_physical_defence: int
var base_magical_defence: int
var health: int
var shield: int = 0
var max_shield: int = 0
var shield_regen_per_sec: float = 0.0   # 0 = no regen
var shield_regen_delay: float = 3.0     # seconds after taking damage before regen starts
var shield_regen_timer: float = 0.0
var _shield_accum: float = 0.0

# Flat bonuses (rebuilt by update_bonuses from passives + buffs)
var damage_bonus: int = 0
var speed_bonus: float = 0
var armor_bonus: int = 0
var magical_defence_bonus: int = 0
var physical_defence_bonus: int = 0
# Percent bonuses (0.2 = +20%)
var damage_pct_bonus: float = 0.0
var speed_pct_bonus: float = 0.0
var attack_speed_pct_bonus: float = 0.0
var damage_taken_mult: float = 1.0      # 0.8 = takes 20% less damage

var attack_cooldown: float              # BASE cooldown. Use get_attack_cooldown() for the real one.
var attack_count: int

# ─── Ranges ───────────────────────────────────────────────────────────────────
# AttackRange (attack_shape) - radius = attack_range : "I can hit you now"
# DefendRange (defend_shape) - radius = defend_range : "I see you" / alert zone
# RangedRange (ranged_shape) - radius = ranged_range : Ranged units only (disabled on melee)
var attack_range: float
var defend_range: float
var ranged_range: float
var proximity_dist_sq: float = 0.0  # (attack_range + 0.6)^2, melee fallback when Area3D lags

# ─── Unit Identity ────────────────────────────────────────────────────────────
var mode: String        # "Attack" or "Defend" - changeable mid-game via set_mode()
var unit_class: String  # "Melee"  or "Ranged" - fixed at spawn
var enemy_team: String  # cached
var damage_type: UnitData.DamageType

# ─── Enemy Tracking ───────────────────────────────────────────────────────────
var enemies_in_attack_range: Array = []
var enemies_in_defend_range: Array = []
var enemies_in_ranged_range: Array = []
var current_target: Node = null
var forced_target: Node = null

# ─── Defend Mode State ────────────────────────────────────────────────────────
var defend_origin: Vector3
var leash_distance: float  = 12.0
var return_distance: float = 0.5
var _returning_home: bool = false   # hysteresis flag: set past leash, cleared back at origin
var _origin_ready: bool = false     # defend_origin is only valid after the first physics frame

# ─── Auto Battle runtime ──────────────────────────────────────────────────────
var _dungeon: DungeonManager = null
var manual_hold_timer: float = 0.0  # > 0 = player recently gave an order, auto is paused

# ─── Skills / Buffs / Stacks ──────────────────────────────────────────────────
var skills: Array = []              # every Skill node on this unit
# Auto-cast for MANUAL (Advanced / End) skills of PLAYER units.
#   Unit.auto_cast_all_manual = global switch (key T)      auto_cast_manual = this unit only
static var auto_cast_all_manual: bool = false
var auto_cast_manual: bool = false
var open_choice: ChoiceSkill = null # the ChoiceSkill menu currently open on this unit (or null)
var skill_container: Node = null
var _buffs: Dictionary = {}         # id -> {"mods": Dictionary, "left": float, "source": Node}
var _stacks: Dictionary = {}        # id -> {"count": int, "max": int, "left": float}
var _bonuses_dirty: bool = true

# ─── Timers ───────────────────────────────────────────────────────────────────
var spawn_invulnerable_time := 0.5
var spawn_timer   := 0.0
var bonus_timer:        float = 0.0
var bonus_interval:     float = 0.25
var cleanup_timer:      float = 0.0
var cleanup_interval:   float = 0.5
var target_recalc_timer:    float = 0.0
var target_recalc_interval: float = 0.2
var _dying: bool = false

# ─── Visuals ──────────────────────────────────────────────────────────────────
var highlight_material: StandardMaterial3D
var original_color: Color
var tween: Tween

# ─── Signals ──────────────────────────────────────────────────────────────────
# legacy (kept so your HUD / old code keeps working)
signal damaged(amount, attacker)
signal attacked(target)
# NEW - events passives and the dungeon listen to
signal basic_attacked(targets: Array)
signal skill_cast(skill: Skill, targets: Array)
signal hit_dealt(target: Node, amount: int, source: Skill)
signal damage_taken(amount: int, attacker: Node)
signal enemy_killed(victim: Node)
signal stacks_changed(id: StringName, count: int)
signal died(unit: Unit)
signal choice_opened(skill: ChoiceSkill, options: Array)   # HUD: show the option buttons
signal choice_closed(skill: ChoiceSkill)                   # HUD: hide them

# ─────────────────────────────────────────────────────────────────────────────
#  READY
# ─────────────────────────────────────────────────────────────────────────────
func _ready():
	add_to_group(team)
	enemy_team   = "Team2" if team == "Team1" else "Team1"
	spawn_timer  = spawn_invulnerable_time

	# Material
	if mesh_instance:
		var base_mat: Material = mesh_instance.get_active_material(0)
		if base_mat == null and mesh_instance.mesh:
			base_mat = mesh_instance.mesh.surface_get_material(0)
		if base_mat is StandardMaterial3D:
			highlight_material = base_mat.duplicate()
			mesh_instance.set_surface_override_material(0, highlight_material)
			original_color = highlight_material.albedo_color

	# Stats
	if data:
		max_health            = data.max_health
		health                = max_health
		shield                = 0
		max_shield            = data.max_health
		base_damage           = data.damage
		base_speed            = data.move_speed
		base_armor            = data.armor
		base_physical_defence = data.physical_defence
		base_magical_defence  = data.magical_defence
		attack_range          = data.attack_range
		defend_range          = data.defend_range
		ranged_range          = data.ranged_range
		attack_cooldown       = data.attack_cooldown
		mode                  = data.default_mode
		unit_class            = data.unit_class
		attack_count          = data.attack_count
		damage_type           = data.damage_type
		# optional UnitData fields - only read if you added them
		if "shield_regen_per_sec" in data:
			shield_regen_per_sec = data.shield_regen_per_sec
		if "shield_regen_delay" in data:
			shield_regen_delay = data.shield_regen_delay
		load_passives()

	_load_skills()          # NEW: after stats (cooldowns need attack_cooldown) and after passives
	_apply_zone_radii()

	proximity_dist_sq = (attack_range + 0.6) * (attack_range + 0.6)

	if nav_agent:
		nav_agent.path_desired_distance   = 0.5
		nav_agent.target_desired_distance = 0.5
		nav_agent.path_max_distance       = 3.0
		call_deferred("_setup_navigation")

func _apply_zone_radii():
	attack_shape.shape.radius = attack_range
	defend_shape.shape.radius = defend_range
	if unit_class == "Ranged":
		ranged_shape.shape.radius = ranged_range
	else:
		ranged_shape.shape.radius = 0.01  # effectively disabled for melee

func _setup_navigation():
	await get_tree().physics_frame
	if not is_instance_valid(self) or not is_inside_tree():
		return
	# global_position is the real placed position now (not Vector3.ZERO)
	defend_origin = global_position
	_origin_ready = true
	if nav_agent:
		nav_agent.set_velocity(Vector3.ZERO)
	_find_dungeon()

## Player units register with the DungeonManager (if the level has one).
func _find_dungeon():
	if not is_player_unit():
		return
	_dungeon = get_tree().get_first_node_in_group("dungeon_manager") as DungeonManager
	if _dungeon:
		_dungeon.register_unit(self)

# ─────────────────────────────────────────────────────────────────────────────
#  STAT GETTERS
# ─────────────────────────────────────────────────────────────────────────────
func is_player_unit() -> bool:
	return team == "Team1"

func is_alive() -> bool:
	return health > 0 and not _dying

func get_damage() -> int:
	return int(round((base_damage + damage_bonus) * (1.0 + damage_pct_bonus)))
func get_speed() -> float:
	return (base_speed + speed_bonus) * maxf(0.1, 1.0 + speed_pct_bonus)
func get_armor() -> int:            return base_armor + armor_bonus
func get_physical_defence() -> int: return base_physical_defence + physical_defence_bonus
func get_magical_defence() -> int:  return base_magical_defence + magical_defence_bonus
func get_shield() -> int:           return shield

## The REAL attack cooldown (base cooldown reduced by attack speed bonuses).
## Skill cooldown multipliers (1.0, 3.0 ...) are multiplied with THIS.
func get_attack_cooldown() -> float:
	return attack_cooldown / maxf(0.2, 1.0 + attack_speed_pct_bonus)

# ─────────────────────────────────────────────────────────────────────────────
#  MODE SWITCHING  (safe to call mid-game at any time)
# ─────────────────────────────────────────────────────────────────────────────
func set_mode(new_mode: String):
	if mode == new_mode:
		return
	mode = new_mode

	# Switching TO Defend = "hold this spot"
	if mode == "Defend":
		defend_origin = global_position
	_returning_home = false

	manual_hold_timer = 0.0
	current_target = null
	_halt_nav()
	_transition(CombatState.IDLE)

## Player toggle: false = fully manual, true = auto-battle resumes immediately.
func set_auto(value: bool):
	if not is_player_unit():
		return   # enemies have no auto-battle toggle
	auto_enabled = value
	manual_hold_timer = 0.0
	if not value and combat_state == CombatState.ADVANCING:
		_halt_nav()
		_transition(CombatState.IDLE)

# ─────────────────────────────────────────────────────────────────────────────
#  AREA3D CALLBACKS
# ─────────────────────────────────────────────────────────────────────────────
func is_enemy(body: Node) -> bool:
	if body == self: return false
	if body is Unit: return body.team == enemy_team
	return body.is_in_group(enemy_team)

func _on_attack_range_body_entered(body: Node3D):
	if is_enemy(body) and body not in enemies_in_attack_range:
		enemies_in_attack_range.append(body)

func _on_attack_range_body_exited(body: Node3D):
	enemies_in_attack_range.erase(body)

func _on_defend_range_body_entered(body: Node3D):
	if is_enemy(body) and body not in enemies_in_defend_range:
		enemies_in_defend_range.append(body)

func _on_defend_range_body_exited(body: Node3D):
	enemies_in_defend_range.erase(body)

func _on_ranged_range_body_entered(body: Node3D):
	if is_enemy(body) and body not in enemies_in_ranged_range:
		enemies_in_ranged_range.append(body)

func _on_ranged_range_body_exited(body: Node3D):
	enemies_in_ranged_range.erase(body)

# ─────────────────────────────────────────────────────────────────────────────
#  MAIN LOOP
# ─────────────────────────────────────────────────────────────────────────────
func _physics_process(delta):
	if spawn_timer > 0:
		spawn_timer -= delta

	cleanup_timer       += delta
	bonus_timer         += delta
	target_recalc_timer += delta

	if cleanup_timer >= cleanup_interval:
		cleanup_timer = 0.0
		_cleanup_dead_enemies()

	if bonus_timer >= bonus_interval:
		bonus_timer = 0.0
		_bonuses_dirty = true

	# NEW: timed systems
	_tick_buffs(delta)
	_tick_stacks(delta)
	_tick_shield(delta)
	if manual_hold_timer > 0.0 and combat_state != CombatState.MANUAL:
		manual_hold_timer -= delta

	_validate_forced_target()
	_update_leash()
	if _bonuses_dirty:
		update_bonuses()

	# Past the leash in Defend mode: walk home, ignore everything else
	if _returning_home and combat_state != CombatState.MANUAL:
		_state_return_home(delta)
	else:
		match combat_state:
			CombatState.MANUAL:    _state_manual(delta)
			CombatState.ATTACKING: _state_attacking(delta)
			CombatState.CHASING:   _state_chasing(delta)
			CombatState.IDLE:      _state_idle(delta)
			CombatState.ADVANCING: _state_advancing(delta)

	# NEW: all attacks now go through skills (basic attack is just the BASIC skill)
	if combat_state != CombatState.MANUAL:
		_run_auto_skills()

# ─────────────────────────────────────────────────────────────────────────────
#  STATE: MANUAL
#  Player clicked a destination. AI is suspended until arrival, then the unit
#  holds position for manual_resume_delay seconds before auto-battle resumes.
# ─────────────────────────────────────────────────────────────────────────────
func _state_manual(delta):
	if nav_agent == null:
		_transition(CombatState.IDLE)
		return

	if nav_agent.is_navigation_finished():
		current_target = null
		manual_hold_timer = INF if manual_resume_delay < 0.0 else manual_resume_delay
		_transition(CombatState.IDLE)
		return

	_apply_nav_velocity(delta)
	move_and_slide()

# ─────────────────────────────────────────────────────────────────────────────
#  STATE: ATTACKING
#  Stands still. Damage is dealt by skills (see _run_auto_skills).
# ─────────────────────────────────────────────────────────────────────────────
func _state_attacking(delta):
	if not _can_attack():
		current_target = null
		# forced target out of reach -> run after it, otherwise back to idle
		_transition(CombatState.CHASING if has_forced_target() else CombatState.IDLE)
		return

	velocity.x = 0.0
	velocity.z = 0.0
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	move_and_slide()

	if target_recalc_timer >= target_recalc_interval:
		target_recalc_timer = 0.0
		current_target = forced_target if has_forced_target() else _pick_attack_target()

# ─────────────────────────────────────────────────────────────────────────────
#  STATE: CHASING
# ─────────────────────────────────────────────────────────────────────────────
func _state_chasing(delta):
	if _can_attack():
		_halt_nav()
		_transition(CombatState.ATTACKING)
		return

	if not _has_detectable_enemy():
		_halt_nav()
		current_target = null
		_transition(CombatState.IDLE)
		return

	# The target MOVES, so the nav destination must be refreshed every tick
	if target_recalc_timer >= target_recalc_interval:
		target_recalc_timer = 0.0
		if has_forced_target():
			current_target = forced_target
		else:
			var new_target = _pick_chase_target()
			if new_target:
				current_target = new_target
		if current_target and is_instance_valid(current_target) and nav_agent:
			nav_agent.target_position = current_target.global_position

	_apply_nav_velocity(delta)
	move_and_slide()

# ─────────────────────────────────────────────────────────────────────────────
#  STATE: ADVANCING  (NEW - the autobattler walk)
#  1. Combat always wins: enemy in reach -> ATTACKING, enemy detected -> CHASING.
#  2. Otherwise ask the DungeonManager for a goal:
#       - an enemy alive in the current room  -> hunt it
#       - nothing to kill                     -> walk to the room's point / gate
#  Leaves this state only when auto stops being allowed (see _should_auto_advance).
# ─────────────────────────────────────────────────────────────────────────────
func _state_advancing(delta):
	if not _should_auto_advance():
		_halt_nav()
		current_target = null
		_transition(CombatState.IDLE)
		return

	if _can_attack():
		_halt_nav()
		_transition(CombatState.ATTACKING)
		return

	if _has_detectable_enemy():
		current_target = _pick_chase_target()
		if current_target and nav_agent:
			nav_agent.target_position = current_target.global_position
		_transition(CombatState.CHASING)
		return

	if target_recalc_timer >= target_recalc_interval:
		target_recalc_timer = 0.0
		var goal_enemy: Node = _dungeon.get_goal_enemy(self)
		if goal_enemy:
			current_target = goal_enemy
			_set_nav_target(goal_enemy.global_position)
		else:
			current_target = null
			_set_nav_target(_dungeon.get_goal_point_for(self))

	_apply_nav_velocity(delta)
	move_and_slide()

func _should_auto_advance() -> bool:
	if not is_player_unit() or not auto_enabled or mode != "Attack":
		return false
	if manual_hold_timer > 0.0:
		return false
	if _dungeon == null or not is_instance_valid(_dungeon):
		return false
	return _dungeon.has_goal()

# ─────────────────────────────────────────────────────────────────────────────
#  STATE: IDLE
# ─────────────────────────────────────────────────────────────────────────────
func _state_idle(delta):
	if _can_attack():
		_transition(CombatState.ATTACKING)
		return

	if _has_detectable_enemy():
		current_target = _pick_chase_target()
		if current_target and nav_agent:
			nav_agent.target_position = current_target.global_position
		_transition(CombatState.CHASING)
		return

	if mode == "Defend":
		# drift back to the guard point if we wandered off
		if global_position.distance_to(defend_origin) > return_distance:
			_set_nav_target(defend_origin)
			_apply_nav_velocity(delta)
			move_and_slide()
			return
	elif _should_auto_advance():
		_transition(CombatState.ADVANCING)
		return

	velocity.x = 0.0
	velocity.z = 0.0
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	move_and_slide()

# Defend leash: walk back to defend_origin, ignoring enemies until we are home.
func _update_leash():
	if mode != "Defend" or not _origin_ready:
		_returning_home = false
		return
	var d := global_position.distance_to(defend_origin)
	if d > leash_distance:
		_returning_home = true
	elif d <= return_distance:
		_returning_home = false

func _state_return_home(delta):
	current_target = null
	_set_nav_target(defend_origin)
	_apply_nav_velocity(delta)
	move_and_slide()

func _transition(new_state: CombatState):
	combat_state = new_state
	if new_state == CombatState.ADVANCING:
		target_recalc_timer = target_recalc_interval   # pick a goal on the very next frame

# ─────────────────────────────────────────────────────────────────────────────
#  DETECTION & TARGETING HELPERS
# ─────────────────────────────────────────────────────────────────────────────
func has_forced_target() -> bool:
	return forced_target != null and is_instance_valid(forced_target) and forced_target.health > 0

func _validate_forced_target():
	if forced_target != null and not has_forced_target():
		forced_target = null

## Is this specific enemy close enough to be hit right now?
func _can_reach(t: Node) -> bool:
	if unit_class == "Ranged":
		return t in enemies_in_ranged_range
	if t in enemies_in_attack_range:
		return true
	return global_position.distance_squared_to(t.global_position) <= proximity_dist_sq

func _can_attack() -> bool:
	if has_forced_target():
		return _can_reach(forced_target)
	if unit_class == "Ranged":
		return _first_valid(enemies_in_ranged_range) != null
	if _first_valid(enemies_in_attack_range) != null:
		return true
	return _proximity_enemy_exists(enemies_in_defend_range)

func _has_detectable_enemy() -> bool:
	if has_forced_target():
		return true
	if unit_class == "Ranged":
		return _first_valid(enemies_in_ranged_range) != null
	return _first_valid(enemies_in_defend_range) != null

func _pick_attack_target() -> Node:
	if has_forced_target():
		return forced_target
	if unit_class == "Ranged":
		return get_closest_enemy(enemies_in_ranged_range)
	var from_area = get_closest_enemy(enemies_in_attack_range)
	if from_area:
		return from_area
	return _closest_in_proximity(enemies_in_defend_range)

func _pick_chase_target() -> Node:
	if has_forced_target():
		return forced_target
	if unit_class == "Ranged":
		return get_closest_enemy(enemies_in_ranged_range)
	return get_closest_enemy(enemies_in_defend_range)

# ─────────────────────────────────────────────────────────────────────────────
#  COMBAT API  (used by skills, passives, director abilities)
# ─────────────────────────────────────────────────────────────────────────────

## Everything this unit can hit right now, closest first (forced target goes first).
## This is the old pool-building code from _try_attack, now shared by all skills.
func get_attack_pool() -> Array:
	var pool: Array = []
	if unit_class == "Ranged":
		pool = enemies_in_ranged_range.duplicate()
	else:
		pool = enemies_in_attack_range.duplicate()
		for e in enemies_in_defend_range:
			if e not in pool and is_instance_valid(e) and e.health > 0:
				if global_position.distance_squared_to(e.global_position) <= proximity_dist_sq:
					pool.append(e)

	pool = pool.filter(func(e): return is_instance_valid(e) and e.health > 0)

	var my_pos := global_position
	pool.sort_custom(func(a, b):
		return my_pos.distance_squared_to(a.global_position) < my_pos.distance_squared_to(b.global_position)
	)

	if has_forced_target() and forced_target in pool:
		pool.erase(forced_target)
		pool.push_front(forced_target)
	return pool

## Deal damage to ONE target. dmg_type = -1 uses this unit's own damage type.
## Returns the damage that actually got through (shield + health).
func deal_damage(target: Node, amount: int, dmg_type: int = -1, source: Skill = null) -> int:
	if target == null or not is_instance_valid(target) or target.health <= 0:
		return 0
	var t: UnitData.DamageType = damage_type if dmg_type < 0 else dmg_type as UnitData.DamageType
	var dealt: int = target.take_damage(amount, t, self)
	attacked.emit(target)
	hit_dealt.emit(target, dealt, source)
	return dealt

func heal(amount: int) -> int:
	if health <= 0 or amount <= 0:
		return 0
	var old_health := health
	health = mini(health + amount, max_health)
	var actual_heal := maxi(health - old_health, 0)
	if actual_heal > 0:
		CombatText.show_heal(self, float(actual_heal))
	return actual_heal

func add_shield(amount: int, show_popup: bool = true) -> int:
	if amount <= 0:
		return 0
	if max_shield <= 0:
		max_shield = max_health * 2
	var old_shield := shield
	shield = clampi(shield + amount, 0, max_shield)
	var actual_gain := maxi(shield - old_shield, 0)
	if show_popup and actual_gain > 0:
		CombatText.show_shield(self, float(actual_gain))
	return actual_gain

func get_enemies_in_radius(center: Vector3, radius: float) -> Array:
	return _units_in_radius(enemy_team, center, radius)

func get_allies_in_radius(center: Vector3, radius: float, include_self: bool = true) -> Array:
	var list := _units_in_radius(team, center, radius)
	if not include_self:
		list.erase(self)
	return list

func _units_in_radius(group: String, center: Vector3, radius: float) -> Array:
	var out: Array = []
	var r2 := radius * radius
	for n in get_tree().get_nodes_in_group(group):
		if n is Unit and n.health > 0 and center.distance_squared_to(n.global_position) <= r2:
			out.append(n)
	return out

## Called by the victim when this unit lands the killing blow.
func notify_kill(victim: Node):
	enemy_killed.emit(victim)

# ─────────────────────────────────────────────────────────────────────────────
#  SKILLS
# ─────────────────────────────────────────────────────────────────────────────
func _load_skills():
	skill_container = Node.new()
	skill_container.name = "Skills"
	add_child(skill_container)

	if data and "skills" in data and data.skills:
		for entry in data.skills:
			if entry == null:
				continue
			var s = null
			if entry is PackedScene:
				s = entry.instantiate()
			elif entry is Script:
				s = entry.new()
			if s == null or not (s is Skill):
				push_warning("%s: a skills entry is not a Skill - ignored" % name)
				if s is Node:
					s.queue_free()
				continue
			if s.type == Skill.SkillType.ADVANCED and get_skills(Skill.SkillType.ADVANCED).size() >= MAX_ADV_SKILLS:
				push_warning("%s: max %d Advanced skills (keys 1-4) - '%s' ignored" % [name, MAX_ADV_SKILLS, s.skill_name])
				s.queue_free()
				continue
			if s.type == Skill.SkillType.ENDING and get_skills(Skill.SkillType.ENDING).size() >= MAX_END_SKILLS:
				push_warning("%s: max %d End skills (keys Q/E/R) - '%s' ignored" % [name, MAX_END_SKILLS, s.skill_name])
				s.queue_free()
				continue
			s.unit = self
			skill_container.add_child(s)
			skills.append(s)

	# Every unit needs a basic attack. If none was supplied, use the default one.
	if get_basic_skill() == null:
		var b := BasicAttackSkill.new()
		b.unit = self
		skill_container.add_child(b)
		skills.append(b)

func get_basic_skill() -> Skill:
	for s in skills:
		if s.type == Skill.SkillType.BASIC:
			return s
	return null

## All skills of one type, in the order they appear in UnitData.skills.
func get_skills(type: int) -> Array:
	var out: Array = []
	for s in skills:
		if s.type == type:
			out.append(s)
	return out

## Player pressed an Adv./End. skill key. index 0 = first skill of that type.
func cast_manual_skill(type: int, index: int = 0) -> bool:
	if not is_player_unit() or not is_alive():
		return false
	if type == Skill.SkillType.BASIC or type == Skill.SkillType.AUTO:
		return false
	var list := get_skills(type)
	if index < 0 or index >= list.size():
		return false
	return list[index].try_cast()

## Pick option `index` (0-based) of the open ChoiceSkill menu. Keys 1-4 and the HUD buttons call this.
func choose_option(index: int) -> bool:
	if open_choice == null:
		return false
	return open_choice.commit_index(index)

func cancel_choice():
	if open_choice != null:
		open_choice.close_menu()

func find_skill(skill_name: String) -> Skill:
	for s in skills:
		if s.skill_name == skill_name:
			return s
	return null

## true while chasing, attacking, or whenever an enemy is within reach (also while walking home
## on a Defend leash). Used by skills with auto_requires_combat.
func is_in_combat() -> bool:
	return combat_state == CombatState.CHASING or combat_state == CombatState.ATTACKING or _can_attack()

## Every frame: fire whatever is ready. AUTO skills are checked before the basic
## attack so a ready autoskill replaces that swing. Enemy units (anything that is
## not on the player's team) auto-cast ALL of their skills, manual ones included.
func _run_auto_skills():
	if not is_alive():
		return
	for basic_pass in [false, true]:
		for s in skills:
			if (s.type == Skill.SkillType.BASIC) != basic_pass:
				continue
			var auto: bool = s.type == Skill.SkillType.BASIC or s.type == Skill.SkillType.AUTO or not is_player_unit()
			# player MANUAL skills can also run on auto (key T / auto_cast_manual), if the skill allows it
			if not auto and s.allow_auto_cast and (auto_cast_manual or Unit.auto_cast_all_manual):
				auto = true
			if auto and s.is_ready() and s.should_auto_cast():
				s.try_auto_cast()

## Called by Skill.try_cast after a successful cast.
func _on_skill_cast(skill: Skill, targets: Array):
	skill_cast.emit(skill, targets)
	if skill.type == Skill.SkillType.BASIC:
		basic_attacked.emit(targets)

# ─────────────────────────────────────────────────────────────────────────────
#  STACKS  (for passives: "gain a stack on basic attack, at 5 stacks do X")
# ─────────────────────────────────────────────────────────────────────────────
## Adds stacks (capped at max_stacks). duration > 0 (re)starts the expiry timer.
## stacks_changed is only emitted when the count really changes.
func add_stacks(id: StringName, amount: int = 1, max_stacks: int = 99, duration: float = 0.0) -> int:
	var s: Dictionary = _stacks.get(id, {"count": 0, "max": max_stacks, "left": 0.0})
	var old_count: int = s["count"]
	s["max"] = max_stacks
	s["count"] = mini(old_count + amount, max_stacks)
	if duration > 0.0:
		s["left"] = minf(duration, MAX_STACK_DURATION)
	_stacks[id] = s
	_bonuses_dirty = true
	if s["count"] != old_count:
		stacks_changed.emit(id, s["count"])
	return s["count"]

func get_stacks(id: StringName) -> int:
	if _stacks.has(id):
		return _stacks[id]["count"]
	return 0

## Removes `amount` stacks (-1 = all). Returns how many were removed.
func consume_stacks(id: StringName, amount: int = -1) -> int:
	if not _stacks.has(id):
		return 0
	var have: int = _stacks[id]["count"]
	var take: int = have if amount < 0 else mini(amount, have)
	_stacks[id]["count"] = have - take
	if _stacks[id]["count"] <= 0:
		_stacks.erase(id)
	_bonuses_dirty = true
	if take > 0:
		stacks_changed.emit(id, get_stacks(id))
	return take

func _tick_stacks(delta: float):
	if _stacks.is_empty():
		return
	var expired: Array = []
	for id in _stacks:
		var s: Dictionary = _stacks[id]
		if s["left"] > 0.0:
			s["left"] -= delta
			if s["left"] <= 0.0:
				expired.append(id)
	for id in expired:
		consume_stacks(id)

# ─────────────────────────────────────────────────────────────────────────────
#  BUFFS  (timed stat changes - used by skills, passives, director zones)
#  mods keys: damage, damage_pct, speed_pct, attack_speed_pct, armor,
#             physical_defence, magical_defence, damage_taken_pct (-0.2 = 20% less)
# ─────────────────────────────────────────────────────────────────────────────
func apply_buff(id: StringName, mods: Dictionary, duration: float, source: Node = null):
	duration = clampf(duration, 0.05, MAX_BUFF_DURATION)
	if _buffs.has(id) and _buffs[id]["mods"] == mods:
		_buffs[id]["left"] = duration          # same buff again -> just refresh
		return
	_buffs[id] = {"mods": mods, "left": duration, "source": source}
	_bonuses_dirty = true

func remove_buff(id: StringName):
	if _buffs.erase(id):
		_bonuses_dirty = true

func has_buff(id: StringName) -> bool:
	return _buffs.has(id)

func _tick_buffs(delta: float):
	if _buffs.is_empty():
		return
	var expired: Array = []
	for id in _buffs:
		_buffs[id]["left"] -= delta
		if _buffs[id]["left"] <= 0.0:
			expired.append(id)
	for id in expired:
		_buffs.erase(id)
	if not expired.is_empty():
		_bonuses_dirty = true

func _tick_shield(delta: float):
	if shield_regen_per_sec <= 0.0 or shield >= max_shield:
		return
	if shield_regen_timer > 0.0:
		shield_regen_timer -= delta
		return
	_shield_accum += shield_regen_per_sec * delta
	if _shield_accum >= 1.0:
		var whole := int(_shield_accum)
		_shield_accum -= whole
		add_shield(whole, false)

# ─────────────────────────────────────────────────────────────────────────────
#  ATTACK RANGE / MOVEMENT HELPERS
# ─────────────────────────────────────────────────────────────────────────────
func _apply_nav_velocity(delta: float):
	if nav_agent == null or nav_agent.is_navigation_finished():
		velocity.x = 0.0
		velocity.z = 0.0
		if not is_on_floor():
			velocity.y -= GRAVITY * delta
		return

	var next_pos  = nav_agent.get_next_path_position()
	var direction = (next_pos - global_position).normalized()
	var spd       = get_speed()
	velocity.x = direction.x * spd
	velocity.z = direction.z * spd
	if is_on_floor():
		velocity.y = direction.y * spd
	else:
		velocity.y -= GRAVITY * delta

func _halt_nav():
	if nav_agent:
		nav_agent.target_position = global_position
	velocity.x = 0.0
	velocity.z = 0.0

## Only re-targets the agent when the destination really changed (avoids a repath every frame).
func _set_nav_target(pos: Vector3):
	if nav_agent and nav_agent.target_position.distance_squared_to(pos) > 0.04:
		nav_agent.target_position = pos

func _proximity_enemy_exists(arr: Array) -> bool:
	var my_pos = global_position
	for e in arr:
		if is_instance_valid(e) and e.health > 0:
			if my_pos.distance_squared_to(e.global_position) <= proximity_dist_sq:
				return true
	return false

func _closest_in_proximity(arr: Array) -> Node:
	var my_pos     = global_position
	var closest:   Node  = null
	var closest_sq: float = INF
	for e in arr:
		if not is_instance_valid(e) or e.health <= 0:
			continue
		var d = my_pos.distance_squared_to(e.global_position)
		if d <= proximity_dist_sq and d < closest_sq:
			closest    = e
			closest_sq = d
	return closest

func _first_valid(arr: Array) -> Node:
	for e in arr:
		if is_instance_valid(e) and e.health > 0:
			return e
	return null

func get_closest_enemy(from_array: Array) -> Node:
	if from_array.is_empty():
		return null
	var closest: Node    = null
	var closest_dist_sq: float = INF
	var my_pos = global_position
	for enemy in from_array:
		if not is_instance_valid(enemy) or enemy.health <= 0:
			continue
		var d = my_pos.distance_squared_to(enemy.global_position)
		if d < closest_dist_sq:
			closest         = enemy
			closest_dist_sq = d
	return closest

func _cleanup_dead_enemies():
	_filter_dead(enemies_in_attack_range)
	_filter_dead(enemies_in_defend_range)
	_filter_dead(enemies_in_ranged_range)

func _filter_dead(arr: Array):
	var i = arr.size() - 1
	while i >= 0:
		if not is_instance_valid(arr[i]) or arr[i].health <= 0:
			arr.remove_at(i)
		i -= 1

# ─────────────────────────────────────────────────────────────────────────────
#  BONUS UPDATE  (passives + buffs)
# ─────────────────────────────────────────────────────────────────────────────
func update_bonuses():
	damage_bonus = 0
	speed_bonus  = 0
	armor_bonus  = 0
	magical_defence_bonus  = 0
	physical_defence_bonus = 0
	damage_pct_bonus       = 0.0
	speed_pct_bonus        = 0.0
	attack_speed_pct_bonus = 0.0
	damage_taken_mult      = 1.0

	for passive in passive_container.get_children():
		if passive.has_method("apply_bonus"):
			passive.apply_bonus(self)

	for id in _buffs:
		_apply_mods(_buffs[id]["mods"])

	_bonuses_dirty = false

func _apply_mods(mods: Dictionary):
	damage_bonus           += int(mods.get("damage", 0))
	damage_pct_bonus       += float(mods.get("damage_pct", 0.0))
	speed_pct_bonus        += float(mods.get("speed_pct", 0.0))
	attack_speed_pct_bonus += float(mods.get("attack_speed_pct", 0.0))
	armor_bonus            += int(mods.get("armor", 0))
	physical_defence_bonus += int(mods.get("physical_defence", 0))
	magical_defence_bonus  += int(mods.get("magical_defence", 0))
	damage_taken_mult      *= maxf(0.1, 1.0 + float(mods.get("damage_taken_pct", 0.0)))

# ─────────────────────────────────────────────────────────────────────────────
#  PUBLIC API
# ─────────────────────────────────────────────────────────────────────────────

## Player move command (right-click on ground).
## Attack mode : walk there (MANUAL), hold for manual_resume_delay, then auto resumes.
## Defend mode : moves the guard point; blocked while engaged in a fight.
## Enemy units (team != "Team1") ignore this unless force = true, so boss/level scripts
## can still move them on purpose while the player never can.
func move_to(target_pos: Vector3, force: bool = false):
	if not is_player_unit() and not force:
		return
	if mode == "Defend":
		if combat_state == CombatState.ATTACKING:
			return
		defend_origin = target_pos
	if nav_agent:
		nav_agent.target_position = target_pos
	current_target = null
	_transition(CombatState.MANUAL)

func stop_moving():
	_halt_nav()
	velocity = Vector3.ZERO
	_transition(CombatState.IDLE)

## Right-click on an enemy: chase and focus that unit until it dies.
func set_attack_target(target: Node):
	if not is_instance_valid(target) or not is_enemy(target):
		return
	forced_target = target
	current_target = target
	target_recalc_timer = target_recalc_interval
	if nav_agent:
		nav_agent.target_position = target.global_position
	_transition(CombatState.CHASING)

## Returns the damage that got through (shield + health).
func take_damage(amount: int, dmg_type: UnitData.DamageType, attacker: Node = null) -> int:
	if spawn_timer > 0 or health <= 0 or amount <= 0:
		return 0

	var final_damage := amount
	var popup_kind: int = CombatText.DamageKind.PHYSICAL

	match dmg_type:
		UnitData.DamageType.PHYSICAL:
			var armor = get_armor()
			var phys_def = get_physical_defence()
			var multiplier = 100.0 / (100.0 + float(armor))
			final_damage = int(amount * multiplier)
			final_damage = max(final_damage - phys_def, 1)
			popup_kind = CombatText.DamageKind.PHYSICAL

		UnitData.DamageType.MAGICAL:
			var magic_res = get_magical_defence()
			final_damage = max(amount - magic_res, 1)
			popup_kind = CombatText.DamageKind.MAGICAL

		UnitData.DamageType.TRUE:
			final_damage = amount
			popup_kind = CombatText.DamageKind.TRUE_DAMAGE                       # ignores everything

	# NEW: buff layer ("takes 20% less damage" etc.)
	# Damage taken bonuses.
	if final_damage > 0:
		final_damage = maxi(int(round(final_damage * damage_taken_mult)), 1)

	var total := 0

	# ── SHIELD LAYER ─────────────────────────────────────────────
	if shield > 0:
		var absorbed = min(shield, final_damage)
		shield -= absorbed
		final_damage -= absorbed
		total += absorbed
	shield_regen_timer = shield_regen_delay

	# ── HEALTH LAYER ─────────────────────────────────────────────
	if final_damage > 0:
		health -= final_damage
		total += final_damage

	# Show the actual damage after mitigation and shield absorption.
	if total > 0:
		CombatText.show_damage(self, float(total), popup_kind)

	damage_taken.emit(total, attacker)

	if attacker:
		emit_signal("damaged", total, attacker)

	if health <= 0:
		if attacker is Unit:
			attacker.notify_kill(self)
		die()

	return total

func die():
	if _dying:
		return
	_dying = true
	cancel_choice()
	forced_target = null
	died.emit(self)
	queue_free()

func load_passives():
	if not data.passives:
		return
	for passive_scene in data.passives:
		var p = passive_scene.instantiate()
		p.unit = self
		passive_container.add_child(p)

func highlight(active: bool):
	if highlight_material == null:
		return
	if tween and tween.is_running():
		tween.kill()
	tween = create_tween()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	var target_color = original_color * (1.4 if active else 1.0)
	tween.tween_property(highlight_material, "albedo_color", target_color, 0.15)
