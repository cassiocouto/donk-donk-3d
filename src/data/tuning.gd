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

# --- Fighters (start stats; see src/data/roster.gd) ------------------------
const DONK_MAX_HP := 130.0
const DONK_MOVE_SPEED := 105.0
const DONK_DAMAGE := 24.0
const DONK_ATTACK_COOLDOWN := 0.62
const DONK_PIERCE := 1
const DONK_KNOCKBACK := 1.8
const PIXIE_MAX_HP := 80.0
const PIXIE_MOVE_SPEED := 128.0
const PIXIE_DAMAGE := 15.0
## For sparks this is the per-enemy re-hit delay (Quickdraw shortens it).
const PIXIE_ATTACK_COOLDOWN := 0.45

# --- Sparks (Pixie's signature weapon) -------------------------------------
const SPARK_COUNT := 4              # Split Shot adds one more each
const SPARK_ORBIT_RADIUS := 44.0  # with the hit radius, reaches enemies touching her
const SPARK_RADIUS_PER_PIERCE := 12.0  # Piercing widens the orbit
const SPARK_ORBIT_SPEED := 3.6      # rad/s at base projectile speed (Velocity scales it)
const SPARK_HIT_RADIUS := 20.0      # spark centre to enemy centre
const SPARK_HEIGHT := 14.0
const SPARK_KNOCKBACK := 55.0

## Playback speed of the hero's attack swing (only when standing still).
const PLAYER_ATTACK_ANIM_SPEED := 1.6
const PLAYER_MULTISHOT_SPREAD := 16.0  # degrees between fanned shots
const PROJECTILE_KNOCKBACK := 90.0

# --- Enemy / spawn ramp (t = seconds survived) ----------------------------
const ENEMY_CONTACT_DAMAGE := 9.0
const ENEMY_CONTACT_COOLDOWN := 0.5  # per-enemy, so contact doesn't drain every frame
const ENEMY_CONTACT_REACH := 7.0     # touch distance beyond the enemy's radius
const ENEMY_KNOCKBACK_ON_CONTACT := 60.0
const MAX_ENEMIES := 220

# --- Enemy types (src/data/enemies.gd) --------------------------------------
## Per-type numbers. hp / speed multiply the time ramp (enemy_hp, enemy_speed);
## damage multiplies ENEMY_CONTACT_DAMAGE; xp is the gem value; radius is the
## body circle (keep < half a cell); resist cancels that share of knockback.
## A type spawns once RunState.stage >= first_stage AND run time >= first_time;
## weight is its share of spawner picks and pack how many arrive together.
const ENEMY_TYPES := {
	"blob": {"hp": 1.0, "speed": 1.0, "damage": 1.0, "xp": 1, "radius": 9.0,
		"resist": 0.0, "first_stage": 1, "first_time": 0.0, "weight": 10.0, "pack": 1},
	"runner": {"hp": 0.45, "speed": 1.45, "damage": 0.7, "xp": 1, "radius": 8.0,
		"resist": 0.0, "first_stage": 1, "first_time": 40.0, "weight": 3.0, "pack": 4},
	"spitter": {"hp": 0.8, "speed": 0.9, "damage": 0.8, "xp": 2, "radius": 9.0,
		"resist": 0.0, "first_stage": 1, "first_time": 80.0, "weight": 2.0, "pack": 1},
	"brute": {"hp": 4.0, "speed": 0.65, "damage": 2.0, "xp": 4, "radius": 12.0,
		"resist": 0.85, "first_stage": 2, "first_time": 0.0, "weight": 1.5, "pack": 1},
	"splitter": {"hp": 1.4, "speed": 0.9, "damage": 1.0, "xp": 2, "radius": 10.0,
		"resist": 0.0, "first_stage": 2, "first_time": 0.0, "weight": 2.0, "pack": 1},
	"bat": {"hp": 0.6, "speed": 1.15, "damage": 0.8, "xp": 1, "radius": 8.0,
		"resist": 0.0, "first_stage": 2, "first_time": 0.0, "weight": 2.5, "pack": 3},
	"charger": {"hp": 2.2, "speed": 0.8, "damage": 1.8, "xp": 3, "radius": 11.0,
		"resist": 0.5, "first_stage": 3, "first_time": 0.0, "weight": 1.5, "pack": 1},
	"bomber": {"hp": 1.0, "speed": 1.1, "damage": 0.5, "xp": 2, "radius": 9.0,
		"resist": 0.0, "first_stage": 3, "first_time": 0.0, "weight": 1.5, "pack": 1},
	"shaman": {"hp": 1.6, "speed": 0.85, "damage": 0.5, "xp": 3, "radius": 9.0,
		"resist": 0.0, "first_stage": 4, "first_time": 0.0, "weight": 0.8, "pack": 1},
	"burrower": {"hp": 1.2, "speed": 1.0, "damage": 1.2, "xp": 2, "radius": 9.0,
		"resist": 0.0, "first_stage": 4, "first_time": 0.0, "weight": 1.5, "pack": 1},
	# Never picked by the spawner: what a splitter breaks into.
	"splitling": {"hp": 0.35, "speed": 1.25, "damage": 0.6, "xp": 1, "radius": 6.0,
		"resist": 0.0, "first_stage": 99, "first_time": 0.0, "weight": 0.0, "pack": 1},
}

# Spitter: stops at range with line of sight and lobs shots (rocks block them).
const SPITTER_RANGE := 200.0
const SPITTER_COOLDOWN := 2.2
const ENEMY_SHOT_SPEED := 150.0
const ENEMY_SHOT_DAMAGE := 7.0
const ENEMY_SHOT_LIFETIME := 3.0
const ENEMY_SHOT_RADIUS := 6.0
# Splitter: breaks into this many splitlings on death.
const SPLIT_COUNT := 2
const SPLIT_SPREAD := 14.0
# Bomber: stops next to the player, flashes for FUSE seconds, then explodes.
const BOMBER_TRIGGER := 48.0
const BOMBER_FUSE := 0.9
const BOMBER_RADIUS := 70.0
const BOMBER_DAMAGE := 22.0
# Charger: winds up when in range with line of sight, then dashes straight.
const CHARGER_RANGE := 180.0
const CHARGER_WINDUP := 0.7
const CHARGER_DASH_SPEED := 330.0
const CHARGER_DASH_TIME := 0.65
const CHARGER_RECOVER := 1.0
# Shaman: keeps its distance and pulses a heal over nearby enemies.
const SHAMAN_KEEP_DIST := 170.0
const SHAMAN_PULSE := 3.0
const SHAMAN_RADIUS := 140.0
const SHAMAN_HEAL := 0.25          # share of each neighbour's max HP
# Bat: flies straight at the player over boulders (no mask, no flow field).
const BAT_FLY_HEIGHT := 20.0
# Burrower: travels underground (untargetable), surfaces near the player.
const BURROW_SURFACE_DIST := 70.0
const BURROW_SPEED_MULT := 1.4

# --- Elites: a modifier on any spawned type ----------------------------------
## Chance a spawn is elite at stage s: min(MAX, BASE + PER_STAGE * (s - 1)).
const ELITE_CHANCE_BASE := 0.02
const ELITE_CHANCE_PER_STAGE := 0.03
const ELITE_CHANCE_MAX := 0.25
const ELITE_SCALE := 1.3
const ELITE_XP_MULT := 4
const ELITE_ARMOURED_HP := 3.0
const ELITE_ARMOURED_RESIST := 0.7
const ELITE_FAST_SPEED := 1.5
const ELITE_EXPLOSION_RADIUS := 80.0
const ELITE_EXPLOSION_DAMAGE := 18.0
const SPAWN_RING_MIN := 360.0
const SPAWN_RING_MAX := 430.0
const SPAWN_PLACEMENT_TRIES := 8  # re-roll a spawn point that lands on a boulder
const SPAWN_PACK_SPREAD := 40.0   # a pack's members land within this of the first
const SPAWN_MAX_PER_FRAME := 6      # a batch is paid out over frames (no hitch)

# --- Horde steering (flow field + separation) -----------------------------
## Seconds between checks of the player's cell; the flow field is re-flooded
## when it changed (a rebuild is one BFS over the cell grid, ~1-2 ms).
const FLOW_REFRESH := 0.25
## Within this range AND with clear line of sight, enemies chase straight
## instead of following the field.
const FLOW_DIRECT_RANGE := 150.0
const ENEMY_SEPARATION_RADIUS := 20.0
const ENEMY_SEPARATION_STRENGTH := 45.0  # world units/sec at full overlap
const ENEMY_SEPARATION_MAX_NEIGHBOURS := 6

# --- XP gems ---------------------------------------------------------------
const GEM_VALUE := 1
const GEM_PICKUP_DISTANCE := 12.0
## A dropped gem pops out of the body on a short arc before it can be grabbed.
const GEM_POP_TIME := 0.35
const GEM_POP_DIST_MIN := 6.0
const GEM_POP_DIST_MAX := 18.0
const GEM_POP_HEIGHT := 14.0

# --- Game feel (juice) -------------------------------------------------------
## Floating damage numbers.
const DAMAGE_NUMBER_TIME := 0.6    # seconds on screen
const DAMAGE_NUMBER_RISE := 22.0   # world units risen over that time
const DAMAGE_NUMBER_MAX := 40      # alive at once; extra hits skip the number
## Enemy hit-flash (white overlay) duration.
const HIT_FLASH_TIME := 0.08
## Enemy flinch clip speed (short, so the horde keeps walking).
const ENEMY_HIT_ANIM_SPEED := 2.2
## Enemies start their walk cycle at a random point up to this many seconds in.
const ENEMY_ANIM_DESYNC := 1.0
## Hit-stop: the game runs at HITSTOP_TIME_SCALE for a few real seconds.
const HITSTOP_TIME_SCALE := 0.05
const HITSTOP_HURT := 0.06         # player struck
const HITSTOP_HEAVY_KILL := 0.08   # a "heavy" enemy (gate follower, later elites) dies
## Screen shake ("trauma" 0..1; offset = max * trauma^2, decays per second).
const SHAKE_MAX_OFFSET := 9.0
const SHAKE_DECAY := 2.2
const SHAKE_HURT := 0.45
const SHAKE_HEAVY_KILL := 0.3
## Stick travel that switches the button prompts to the gamepad (ignores drift).
const GLYPH_AXIS_THRESHOLD := 0.5
## Settings: one Left/Right press moves a volume by this much (0..1).
const SETTINGS_VOLUME_STEP := 0.1
## Credits licence page: pixels scrolled per Up/Down press.
const CREDITS_SCROLL_STEP := 120
## Debug overlay (F3 / Back) text refresh, seconds.
const DEBUG_REFRESH := 0.25
## Level-up beat: slow motion while the level pops, then the upgrade overlay.
const LEVELUP_BEAT_TIME := 0.45    # real seconds
const LEVELUP_SLOWMO := 0.3

# --- Arena -----------------------------------------------------------------
## Half-extent of the playable square (world units from centre).
const ARENA_HALF_SIZE := 900.0

# --- Obstacles (boulder cells on the terrain grid) -------------------------
## Collision radii for circle-vs-cell movement (must stay < half a cell so a
## 1-cell gap is passable).
const PLAYER_RADIUS := 8.0
const ENEMY_RADIUS := 9.0

## Map generator: boulder clusters. Counts/sizes are in CELLS.
## Boulder coverage per density tier: stop adding clusters past this fraction
## of the cells. Stage N plays a map of tier min(N-1, last) — see map_tier().
const MAP_DENSITY_TIERS: Array[float] = [0.10, 0.16, 0.20]
const MAP_MAX_CLUSTERS := 160        # hard cap per attempt
const MAP_RIDGE_CHANCE := 0.6        # ridge (wall) vs blob (pile)
const MAP_RIDGE_LEN_MIN := 5
const MAP_RIDGE_LEN_MAX := 13
const MAP_RIDGE_WOBBLE := 0.35       # radians of heading drift per ridge step
const MAP_BLOB_RADIUS_MIN := 1.0
const MAP_BLOB_RADIUS_MAX := 2.6
const MAP_BLOB_EDGE_KEEP := 0.7      # chance an outer blob cell survives (ragged edge)
const MAP_EDGE_CLEAR := 1            # free ring of cells along the map border
const MAP_START_CLEAR := 5.0         # free disc radius around the start cell
const MAP_GATE_CLEAR := 3            # gate needs a free (2r+1)^2 footprint
const MAP_GATE_EDGE_MARGIN := 9      # gate cell keeps this many cells off the border
const MAP_MIN_PATH_WIDTH := 3        # start->gate path must be this many cells wide
const MAP_GEN_RETRIES := 16          # re-roll layouts that fail verification
const MAP_GATE_PAD_FALLOFF := 3.0    # cells of blend around the flattened gate pad
# Map art (tools/map_gen.gd + tools/art_manifest.gd)
const MAP_APRON_CELLS := 14          # ground drawn past the playable edge
const MAP_BORDER_RINGS := 3          # rings of border trees outside the grid
const MAP_BORDER_THINNING := 0.2     # each ring keeps this much less
const MAP_OBSTACLE_SINK := 3.0       # obstacles sink a little into slopes
const MAP_DRESSING_PER_CELL := 0.5   # chance a free cell gets ground cover
# Ambient pollen/leaves around the player (src/entities/ambient_life.gd)
const AMBIENT_PARTICLES := 70
const AMBIENT_LIFETIME := 9.0
const AMBIENT_BOX := Vector3(420, 60, 320)   # half-extents around the player
# Wind sway of ground cover (src/shaders/sway.gdshader)
const SWAY_STRENGTH := 0.12          # bend per unit of model height
const SWAY_SPEED := 1.6

# --- Stage gate ------------------------------------------------------------
## World radius of the gate zone (charging + closing only count inside it).
const GATE_RADIUS := 100.0
## Seconds of standing in the zone to fully charge the gate.
const GATE_CHARGE_TIME := 30.0
## Spawn batch multiplier while the gate is charging.
const GATE_SPAWN_MULT := 2.5
## Enemies inside the zone when the door closes follow you to the next stage
## with their remaining HP multiplied by this.
const GATE_CARRY_HP_MULT := 1.5
## Ring (around the next stage's start) where those followers reappear.
const GATE_CARRY_RING_MIN := 160.0
const GATE_CARRY_RING_MAX := 240.0
## The HUD's gate pointer hides once the player is this close to the gate.
const GATE_POINTER_HIDE_DIST := 280.0

# --- Stages ----------------------------------------------------------------
const TOAST_TIME := 3.5         # seconds an unlock toast stays on the HUD
## First-run tutorial: seconds a tip stays up, and when "find the gate" shows.
const TUTORIAL_TIP_TIME := 7.0
const TUTORIAL_FIND_GATE_DELAY := 10.0
## Reaching this stage in any run unlocks Frost for good.
const FROST_UNLOCK_STAGE := 3
const GATE_DOOR_TIME := 0.9     # door slam + gem vacuum before the summary (sim paused)
const STAGE_SUMMARY_INPUT_DELAY := 0.4  # summary ignores input this long (no mash-skip)
const STAGE_BANNER_TIME := 2.5  # seconds the "Stage N" banner stays up
const STAGE_FADE_TIME := 0.6    # fade-in from black after the door closes
## Per-stage ground tint (multiplies the terrain's vertex colours and the
## boulders), cycling: stage 1 = first entry. Keeps stage 4 from looking like 1.
## How much of the stage tint the scattered models take (the ground takes all).
const STAGE_TINT_PROPS := 0.6
const STAGE_TINTS: Array[Color] = [
	Color(1.0, 1.0, 1.0),     # untouched green
	Color(1.12, 0.92, 0.66),  # autumn
	Color(0.74, 0.86, 1.12),  # frost dusk
	Color(1.08, 0.72, 0.70),  # ember
]


## Boulder-density tier for stage `stage` (1-based): denser every stage until
## the last tier.
static func map_tier(stage: int) -> int:
	return clampi(stage - 1, 0, MAP_DENSITY_TIERS.size() - 1)


## Ground tint for stage `stage` (1-based), cycling through STAGE_TINTS.
static func stage_tint(stage: int) -> Color:
	return STAGE_TINTS[(maxi(stage, 1) - 1) % STAGE_TINTS.size()]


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


## Chance a spawn at stage `stage` is an elite.
static func elite_chance(stage: int) -> float:
	return minf(ELITE_CHANCE_MAX, ELITE_CHANCE_BASE + ELITE_CHANCE_PER_STAGE * (maxi(stage, 1) - 1))
