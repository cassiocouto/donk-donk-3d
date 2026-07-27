extends RefCounted
class_name Tuning
## Central gameplay tuning — the numbers from the design bible in one place.
##
## World scale note: the original prototype worked in pixels; here 1 world unit
## ~= 1 old pixel, kept on the XZ plane (Y is up). These are the starting point
## for feel, not gospel — tweak freely.

# --- Player base stats (upgrades mutate copies of these) -------------------
const PLAYER_MAX_HP := 100.0
const PLAYER_MOVE_SPEED := 115.0
const PLAYER_PICKUP_RADIUS := 56.0
const PLAYER_DAMAGE := 18.0
const PLAYER_ATTACK_COOLDOWN := 0.5
const PLAYER_PROJECTILE_SPEED := 300.0
const PLAYER_PROJECTILE_COUNT := 1
const PLAYER_ATTACK_RANGE := 220.0
const PLAYER_PIERCE := 0
const PLAYER_HURT_IFRAMES := 0.6
const PLAYER_XP_TO_LEVEL := 5
const PLAYER_MULTISHOT_SPREAD := 16.0  # degrees between fanned shots
const PROJECTILE_KNOCKBACK := 90.0

# --- Enemy / spawn ramp (t = seconds survived) ----------------------------
const ENEMY_CONTACT_DAMAGE := 9.0
const ENEMY_CONTACT_COOLDOWN := 0.5  # per-enemy, so contact doesn't drain every frame
const ENEMY_KNOCKBACK_ON_CONTACT := 60.0
const MAX_ENEMIES := 220
const SPAWN_RING_MIN := 360.0
const SPAWN_RING_MAX := 430.0

# --- XP gems ---------------------------------------------------------------
const GEM_VALUE := 1
const GEM_PICKUP_DISTANCE := 12.0

# --- Arena -----------------------------------------------------------------
## Half-extent of the playable square (world units from centre).
const ARENA_HALF_SIZE := 900.0


## Seconds between spawn batches at survival time `t`.
static func spawn_interval(t: float) -> float:
	return maxf(0.28, 1.25 - t * 0.018)


## How many enemies appear per batch at time `t`.
static func batch_size(t: float) -> int:
	return 1 + int(t / 22.0)


## Enemy HP at time `t`.
static func enemy_hp(t: float) -> float:
	return 18.0 + t * 0.7


## Enemy move speed at time `t` (always slower than the player).
static func enemy_speed(t: float) -> float:
	return 42.0 + minf(34.0, t * 0.3)


## Level-up curve: next threshold from the current one.
static func next_xp_to_level(current: int) -> int:
	return int(current * 1.35) + 2
