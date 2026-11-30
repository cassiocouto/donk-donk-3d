extends RefCounted
class_name ArtManifest
## Which vendored (real) art replaces which generated placeholder — the one
## file to edit when a model changes. Read by `PlaceholderGen` and `MapGen`
## only; game code never sees it.
##
## Real art lives in `assets/vendor/` (CC0, credited in CREDITS.md, fetched by
## `tools/fetch_art.sh`). The generator turns each entry below into the same
## stable paths and node names the placeholders use, so swapping art never
## touches gameplay code:
##   * MODELS — a thin wrapper scene at the stable path: the model instanced as
##     "Model" (scaled to `height` world units, turned by `yaw_deg`) plus a
##     contact "Shadow". The wrapper's root carries an `anims` meta that maps
##     animation ROLES (idle, walk, attack, hit, die) to the model's clip names,
##     so callers play roles (see `ModelAnim`), never clip names.
##   * KEEP — generated outputs the generator must not overwrite (real art that
##     was produced outside it, e.g. portraits rendered from the models).
##   * GATE_FRAME / OBSTACLES / BORDER / DRESSING — map art, baked into the
##     terrain scenes by `MapGen`.
## Delete an entry and the placeholder comes back on the next regeneration.

const V := "res://assets/vendor/"
const Q := V + "quaternius/"

## Characters face -Z in game (the Player uses look_at); KayKit models face +Z,
## hence yaw 180. Enemies face +Z (Enemy sets rotation from atan2(x, z)).
const MODELS := {
	"res://assets/characters/donk.tscn": {
		"source": V + "kaykit/barbarian.glb", "height": 36.0, "yaw_deg": 180.0,
		"shadow": 12.0,
		"anims": {"idle": "Idle", "walk": "Running_A", "attack": "1H_Melee_Attack_Chop",
			"hit": "Hit_A", "die": "Death_A"},
	},
	"res://assets/characters/pixie.tscn": {
		"source": V + "kaykit/mage.glb", "height": 36.0, "yaw_deg": 180.0,
		"shadow": 12.0,
		"anims": {"idle": "Idle", "walk": "Running_A", "attack": "Spellcast_Shoot",
			"hit": "Hit_A", "die": "Death_A"},
	},
	"res://assets/enemies/blob.tscn": {
		"source": Q + "monsters/green_blob.glb", "height": 16.0, "yaw_deg": 0.0,
		"shadow": 10.0,
		"anims": {"idle": "CharacterArmature|Idle", "walk": "CharacterArmature|Walk",
			"attack": "CharacterArmature|Bite_Front", "hit": "CharacterArmature|HitRecieve",
			"die": "CharacterArmature|Death"},
	},
}

## Committed files the generator must leave alone: portraits of finished
## fighters, rendered from their models by `tools/render_portraits.tscn`
## (needs a GL context, so it's a separate dev tool, not the generator).
const KEEP: Array[String] = [
	"res://assets/characters/donk_portrait.png",
	"res://assets/characters/pixie_portrait.png",
]

## The gate's "Frame" (the Portal / Door / Ring nodes stay generated). `width`
## is the arch's outer width in world units; the placeholder frame is ~66.
const GATE_FRAME := {"source": Q + "ruins/arch.glb", "width": 80.0}

## Obstacles: one per blocked cell, picked by weight. `fit` "foot" scales the
## model's footprint to `size` cells; "height" scales its height to `size`
## cells (trees). `tilt` adds a little random lean (degrees).
const OBSTACLES := [
	{"source": Q + "rocks/rock_a.glb", "weight": 3.0, "fit": "foot", "size": 1.15},
	{"source": Q + "rocks/rock_b.glb", "weight": 3.0, "fit": "foot", "size": 1.1},
	{"source": Q + "rocks/rock_c.glb", "weight": 2.0, "fit": "foot", "size": 1.05},
	{"source": Q + "rocks/rock_d.glb", "weight": 2.0, "fit": "foot", "size": 1.05},
	{"source": Q + "rocks/rock_e.glb", "weight": 1.0, "fit": "foot", "size": 0.95},
	{"source": Q + "trees/pine_a.glb", "weight": 1.2, "fit": "height", "size": 3.2},
	{"source": Q + "trees/pine_b.glb", "weight": 0.8, "fit": "height", "size": 3.6},
]

## The closed border: trees on rings of cells just outside the playable grid.
const BORDER := [
	{"source": Q + "trees/pine_a.glb", "weight": 2.0, "fit": "height", "size": 3.6},
	{"source": Q + "trees/pine_b.glb", "weight": 1.0, "fit": "height", "size": 4.0},
	{"source": Q + "rocks/rock_b.glb", "weight": 0.6, "fit": "foot", "size": 1.4},
]

## Walk-through ground cover on free cells — only models that read from the
## game's high camera (thin grass blades turn into stray sticks at retro
## resolution, so the ground shader carries the "grass"). `size` is the height in cells;
## `sway` > 0 bends it in the wind (vertex shader, scaled by height).
const DRESSING := [
	{"source": Q + "dressing/grass_wispy.glb", "weight": 4.0, "fit": "height", "size": 0.5, "sway": 1.0},
	{"source": Q + "dressing/fern.glb", "weight": 1.5, "fit": "height", "size": 0.45, "sway": 0.5},
	{"source": Q + "dressing/clover.glb", "weight": 2.0, "fit": "height", "size": 0.35, "sway": 0.6},
	{"source": Q + "dressing/flowers.glb", "weight": 1.0, "fit": "height", "size": 0.5, "sway": 0.8},
	{"source": Q + "dressing/mushroom.glb", "weight": 0.6, "fit": "height", "size": 0.25, "sway": 0.0},
	{"source": Q + "dressing/bush.glb", "weight": 0.8, "fit": "height", "size": 0.7, "sway": 0.3},
]

## Optional ruins around the gate ring: {"source", "height", "count"}. Empty —
## the pale column we tried read as furniture from the game camera.
const GATE_RUINS := {}


static func model(path: String) -> Dictionary:
	return MODELS.get(path, {})


static func keeps(path: String) -> bool:
	return path in KEEP
