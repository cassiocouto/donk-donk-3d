# Tools — placeholder asset generator

Everything under `tools/` is **dev-only** and is never shipped in an export.

## What this does

`placeholder_gen.gd` procedurally builds and **saves every placeholder asset**
the game uses, purely from code — no Blender, no external DCC, no
hand-committed binaries that can't be reproduced. It reads the same
`src/data/roster.gd` the game uses, so the assets can never drift from the data.

The placeholders are **rough on purpose**. Real art replaces them through
**`art_manifest.gd`**: vendored CC0 models in `assets/vendor/` (sources in its
README, re-downloaded by `fetch_art.sh`) are wrapped by the generator at the
same stable paths — `Model` (fitted by `ArtFit`) + `Shadow` + an `anims`
role→clip map — so no game code changes. `KEEP` lists committed files the
generator must leave alone (portraits rendered from the models by
`render_portraits.tscn`, a separate dev tool that needs a GL context).

## How to run

### From the Godot editor (one button)

1. Open the project in Godot 4.7+.
2. Open `tools/gen_placeholders.gd` in the script editor.
3. **File > Run** (`Ctrl+Shift+X`).

It regenerates everything and asks the editor to rescan/re-import.

### Headless (one command)

```sh
godot --headless --script res://tools/gen_headless.gd
godot --headless --import          # let Godot import the new textures
```

Textures written in a pass can only be *loaded* after an import pass, so the
first-ever generation wants: **generate → import → generate → import**. After
that it is a single generate + import. The script is idempotent — re-running
just overwrites the outputs.

## What it produces (and where)

| Output | Path | Notes |
| --- | --- | --- |
| Character models | `assets/characters/<id>.tscn` | Real art wrapper when the manifest maps it (Donk, Pixie); otherwise a low-poly box blockout, `AnimationPlayer` with looping `idle` + `walk`. Both carry an `anims` role map. |
| Character portraits | `assets/characters/<id>_portrait.png` | 2D pixel bust drawn from the palette (used by the selection grid). |
| Enemy blob | `assets/enemies/blob.tscn` | Real art wrapper (Quaternius Green Blob); placeholder: squashed ellipsoid, emissive eyes, `waddle` loop. |
| XP gem | `assets/props/gem.tscn` | Faceted octahedron, emissive, `spin` + bob loop. |
| Props | `assets/props/{tree,rock,crystal}.tscn` | Reusable low-poly scatter scenes. |
| Boulder | `assets/props/boulder.tscn` | Faceted jittered-box rock, one `Mesh` node — the obstacle fallback when the manifest lists no obstacle models. |
| Gate | `assets/props/gate.tscn` | `Frame` (the manifest's ruined arch, or placeholder pillars), glowing `Portal`, solid `Door`, ground `Ring` (radius `Tuning.GATE_RADIUS`). The gate entity toggles/tints these by name. |
| Beam | `assets/props/beam.tscn` | Tall translucent emissive cylinder (`Mesh`) marking the gate; tinted per gate state. |
| Arena | `assets/env/arena.tscn` | Afternoon procedural sky, ambient, light fog, warm sun with shadows. No walls — each terrain closes its own border. Doubles as the menu backdrop. |
| Logo | `assets/ui/logo.png` | Chunky pixel "DONK DONK" wordmark (yellow / orange). |
| App icon | `assets/ui/icon.png` | 128×128 blocky emblem. |

## Terrain / map generator (`map_gen.gd`)

A second generator builds the playable **terrain maps** — multiple hills and
valleys, guaranteed free of unreachable or trappable zones.

### Run it

- **Editor:** open `tools/gen_map.gd`, then **File > Run**.
- **Headless:**
  ```sh
  godot --headless --script res://tools/gen_map_headless.gd
  godot --headless --import
  ```

### What it produces

Per variant `i` (count in `src/data/maps.gd`: `PER_TIER` variants for each of
`TIERS` boulder-density tiers; variant `i` is tier `i / PER_TIER`, generated at
`Tuning.MAP_DENSITY_TIERS[tier]` coverage):

| Output | Path | Notes |
| --- | --- | --- |
| Terrain scene | `assets/env/terrain_<i>.tscn` | Flat-shaded ground (+ an apron past the edge) drawn by `src/shaders/terrain.gdshader`, and `ScatterField`s: `Obstacles` (a rock or pine per blocked cell), `Border` (three rings of forest outside the grid), `Dressing` (swaying ground cover on free cells). |
| Ground material | `assets/env/terrain_material.tres` | The shared terrain shader material + its noise. |
| Terrain data | `assets/env/terrain_<i>.tres` | `TerrainData` — a sampleable heightmap (`height_at()`), the per-cell boulder mask, `start_cell` and `gate_cell`, used at runtime so entities ride the surface and collide with rocks. |

Import first (it loads the vendored `.glb` files) and run the placeholder
generator before it when both changed. Scatter fields store the **source model
path + mesh index**, not the mesh, so a changed model shows up without a map
regeneration — but a changed *fit* (size in the manifest) needs one.

### How reachability is guaranteed

1. Build a heightmap from smooth radial **hills (+)** and **basins (−)**.
2. Flatten the border so the edge (and the forest apron past it) is level.
3. **Slope-limit** it: a thermal-style relaxation clamps every adjacent step to
   at most `max_step` (a walkable slope). That makes the surface a single
   connected, walkable manifold.
4. **Verify**: a BFS flood-fill from the centre must reach 100% of cells before
   the map is saved. `tests/smoke_map` re-checks this independently (from
   several starts) in CI.

Because entities snap their Y to the surface (no gravity, no falling), a
walkable surface means every point is reachable — no traps.

### Boulders, start and gate

After the heights, `_scatter_obstacles` lays boulder clusters on the 64×64 cell
grid by rule (all numbers are `MAP_*` in `src/data/tuning.gd`):

1. **Start**: a random cell with room for its free disc (`MAP_START_CLEAR`).
2. **Clusters**: ridges (wobbly walls — the chokepoints) and blobs (ragged
   piles) until `MAP_BLOCKED_FRACTION` of cells are covered; never in the start
   disc or the border ring.
3. **Fill** free pockets the start can't reach, so all free cells connect.
4. **Gate**: the free cell with the greatest BFS distance from the start whose
   `(2·MAP_GATE_CLEAR+1)²` footprint is free.
5. **Prove** a `MAP_MIN_PATH_WIDTH`-wide corridor: BFS through cells whose whole
   3×3 square is free must reach the gate. Otherwise the layout is re-rolled
   (up to `MAP_GEN_RETRIES` times).
6. **Pad**: flatten the heights under the gate before slope-limiting.

The generator prints each variant's verdict (`reachable=100% wide_path=true
blocked=… start=… gate=… (bfs …)`); `tests/smoke_map` re-proves it all with an
independent BFS.

GPU-free like the rest of the tooling. Deterministic per seed; re-running
overwrites.

## Design notes

- **Single source of truth**: the roster lives in `src/data/roster.gd`. Add a
  fighter there (plus its `char.*` strings in `locales/translations.csv`) and
  re-run — a model, portrait and grid tile all appear.
- **Rigging approach**: node hierarchy + `AnimationPlayer` keying each part's
  transform (the simplest fully-procedural option). No `Skeleton3D`/skinning.
- **Headless-safe**: portraits, the logo and the icon are drawn to `Image`s
  rather than rendered from a `SubViewport`, so generation needs no GPU and runs
  in CI. The live 3D model (idle preview on Character Select, gameplay avatars)
  still comes from the generated `.tscn`.
- **Deterministic arena**: props scatter with a fixed RNG seed, so regeneration
  reproduces the same layout.
