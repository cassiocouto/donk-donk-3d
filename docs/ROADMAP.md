# Roadmap — from vertical slice to a finished 1.0

Where Donk Donk goes from here, organised as milestones that each end in a
playable, shippable build. Order reflects dependencies (e.g. real art comes
before the enemy roster, so enemies are built once on their final models).
Nothing here is a promise — it's a planning aid. Keep the suite green and the
CHANGELOG updated at every step.

## What "finished" means (the 1.0 bar)

- [ ] **A run with an arc**: five stages, a **boss** on the last one, and a
      **victory screen** — not only death.
- [ ] **At least 2 fully finished playable characters**: real 3D model,
      distinct stats and a signature weapon.
- [ ] **At least 10 enemy types and 1 boss**, all on real models.
- [ ] **1 complete scenario** (biome): real terrain material, props, boulders,
      sky, lighting, fog, ambient particles and a closed map border.
- [ ] **Real 3D models from open repositories** replace the placeholders that
      ship (characters, enemies, props, gate).
- [ ] Settings, save file, audio, and a build published on itch.io.

## Guiding constraints (keep these true)

- **Placeholders stay code-generated and GPU-free.** The generator keeps
  running headless in CI. Real art replaces placeholders at the **same paths
  and node/animation names** — game code never learns which one it got.
- **Real art is open-licensed and credited.** Only assets whose licence allows
  redistribution in this repo (**CC0** preferred, CC-BY with credit accepted).
  Every vendored pack is listed with source URL and licence in `CREDITS.md`.
- **Single source of truth** for data (`src/data/`), **i18n from day one**,
  **controller-first**, and every new screen/system ships with a headless smoke
  check.
- **Generated maps stay verified** (connected, 3-wide start→gate corridor).

---

## Done

- [x] Vertical slice `0.1.0`: menus, roster, auto-shooter loop, XP and
      upgrades, retro pipeline, controller support, i18n (en, pt_BR).
- [x] **Procedural terrain maps** — slope-limited, BFS-verified reachable.
- [x] **Stages + gate** — boulder maps with a verified 3-wide start→gate
      corridor, charge-and-close gate, enemies carried through the door, run
      clock that never resets, flow-field pathing with separation.
- [x] Split `play.gd` — `Spawner` and `StageDirector` extracted.

---

## 0.2.0 — Polish the slice (fixes + game feel) ✅ released 2026-11-30

Known issues first:

- [x] **Projectiles vs boulders**: rocks block shots, and auto-targeting skips
      enemies without line of sight (`TerrainData.segment_clear`).
- [x] **Gate near the map edge** shows the void past the wall: keep the gate
      away from the border in `map_gen` (and see *closed border* in 0.4.0).
- [x] **Gems vacuumed on door close** instead of being lost.
- [x] Bump CI and the AGENTS.md download snippet to **Godot 4.7.2**.

Game feel ("juice"):

- [x] Floating damage numbers; enemy **hit-flash** (white overlay).
- [x] Short **hit-stop** on heavy kills; light **screen shake** (toggleable).
- [x] Death particles; gems pop out with a small arc.
- [x] Level-up pop (flash + scale punch on the HUD).
- [x] **Gate polish**: door-close animation, flash/fade on the transition, and
      a **stage-clear summary** (time, kills, XP, followers).
- [x] **Per-stage scaling**: boulder density and palette shift with the stage
      number, so stage 4 doesn't look like stage 1 (three density tiers × three
      maps; the ground tint cycles).
- [x] Debug overlay (FPS, enemy count, flow-field rebuilds) behind a dev key.

## 0.3.0 — Packaging (menus, save, onboarding) ✅ released 2026-11-30

- [x] **`SaveState` autoload** (`user://`): settings, best run, unlocks.
- [x] **Settings screen** (Main Menu + Pause): language, fullscreen, retro
      toggle, screen shake, volume sliders (wired, silent until 0.8.0).
      A resolution picker was left out — the window is freely resizable.
- [x] **Frost's unlock condition** (reach stage 3), shown on Character
      Select, persisted.
- [x] **Input glyphs follow the active device** (gamepad vs keyboard prompts).
- [x] **First-run tutorial**: contextual hints ("follow the beam", "stay in the
      ring", "press A to close the door").
- [x] **Auto-pause** on window focus loss and on controller disconnect.
- [x] Version string on the main menu; credits screen (entries mirrored from
      `CREDITS.md` through i18n keys) with the engine's licence page.

## 0.4.0 — Real art: open-licensed models + one complete scenario

### Pipeline (do this first)

- [ ] **Pick one art family** so the game looks coherent. Low-poly CC0 packs fit
      the retro pipeline. Candidates (verify each licence on download):
  - **KayKit** (Kay Lousberg, CC0): rigged/animated adventurers, skeletons,
    dungeon and nature packs.
  - **Quaternius** (CC0): *Ultimate Monsters*, animated characters, nature
    packs.
  - **Kenney** (CC0): nature kit, props, particles, UI.
  - **Poly Haven / ambientCG** (CC0): terrain textures and sky HDRIs.
  - Poly Pizza aggregates many of the above — licences vary per model, check
    each.
- [ ] **Vendoring layout**: raw packs in `assets/vendor/<pack>/` (glTF +
      licence file); the stable-path `.tscn` (e.g. `assets/enemies/blob.tscn`)
      becomes a thin wrapper that instances the glTF and keeps the expected
      node names (`AnimationPlayer`, `Shadow`, …).
- [ ] **Generator respects real art**: an override manifest (e.g.
      `tools/art_overrides.txt`) lists paths the placeholder generator must not
      overwrite; the generator still builds everything else.
- [ ] **Animation mapping**: `CharacterDef.idle_anim` / `walk_anim` already
      decouple names; add the same for enemies (idle/walk/attack/hit/die) in a
      small `EnemyDef`.
- [ ] `CREDITS.md` + in-game credits; update AGENTS.md principle 1 to describe
      vendored art.
- [ ] Smoke check: every stable asset path loads and exposes the expected
      nodes/animations (catches a broken drop-in).

### One complete scenario (biome)

- [ ] **Terrain material**: textured splat by slope/height (grass, dirt, rock)
      instead of vertex colour.
- [ ] **Boulders** from real rock models (3–5 variants mixed in the
      `BoulderField` MultiMesh — one MultiMesh per variant).
- [ ] **Props and dressing**: trees, bushes, grass clumps, ruins — scattered
      by `map_gen` on free cells, never blocking the verified corridor.
- [ ] **Closed border**: cliffs or a tree wall around the arena so the camera
      never shows the void.
- [ ] **Sky, light, fog**: HDRI or procedural sky, a tuned sun, distance fog.
- [ ] **Ambient life**: leaves/fireflies particles, swaying foliage.
- [ ] **Gate model**: real ruin/portal model with the same `Frame / Portal /
      Door / Ring` nodes.
- [ ] Map screenshots regenerated (`tests/capture_shots`) for the README.

### Two finished playable characters

- [ ] **2 characters on real rigged models** with idle/walk/attack/hit/death
      animations (e.g. Donk and Pixie).
- [ ] **Per-character stats and signature weapon** (data in `CharacterDef` +
      `Tuning`): e.g. Donk — piercing bolts; Pixie — orbiting sparks.
- [ ] Character Select shows only **finished** fighters in release builds
      (`CharacterDef.finished` flag); the rest stay as dev-only placeholders.
- [ ] Portraits rendered from the real models (offline, committed as PNG with
      credit) or redrawn — the generator stays GPU-free either way.

## 0.5.0 — The horde: 10 enemies + elites

Every walker reuses the flow field; flyers and burrowers deliberately ignore
it. Enemy unlocks are staged by run time / stage number in `Tuning`.

- [ ] **`EnemyDef` data** (`src/data/enemies.gd`): stats, model path, anim
      names, behaviour id, first stage it appears — the roster pattern, applied
      to enemies.
- [ ] The 10 types:
  1. **Blob** — the current basic walker.
  2. **Runner** — fast, fragile, comes in packs.
  3. **Brute** — slow tank, resists knockback.
  4. **Spitter** — stops at range and lobs projectiles (blocked by boulders).
  5. **Splitter** — splits into two small blobs on death.
  6. **Bomber** — telegraphs and explodes next to the player.
  7. **Charger** — winds up and dashes in a straight line (stops on rocks).
  8. **Shaman** — keeps distance, heals or hastes nearby enemies.
  9. **Bat** — flies over boulders (ignores the mask and flow field).
  10. **Burrower** — travels underground, surfaces near the player.
- [ ] **Elites**: modifier layer on any type (armoured, fast, explosive on
      death) with a visual tint/aura and better drops.
- [ ] Smoke check: every `EnemyDef` spawns, moves, takes damage and dies; the
      spawner never places one on a boulder.
- [ ] Performance check at `MAX_ENEMIES` with mixed types; add **object
      pooling** if spawns or deaths hitch.

## 0.6.0 — Run content (reasons to explore)

- [ ] **Chests** (cost scales with stage, opened with `interact`), **items**
      with stacking passive effects, and **shrines** (risk/reward choices).
- [ ] **Pickups beyond XP**: heal orb, magnet, screen-nuke.
- [ ] **More upgrades + weapon evolutions** (two maxed upgrades → one evolved
      weapon); rarity weighting.
- [ ] **Meta-progression**: currency kept after a run, a between-run upgrade
      board (persisted in `SaveState`).
- [ ] Smoke check that applies **every upgrade and item** to the player.

## 0.7.0 — Boss and victory

- [ ] **Boss** on stage 5 (e.g. a **Rock Golem**): spawns when the gate starts
      charging, the gate ring becomes the arena. Phases with telegraphed
      slams, minion summons, and thrown boulders that become temporary
      obstacles (flow field rebuilds around them).
- [ ] Boss HP bar and intro banner on the HUD.
- [ ] **Victory screen**: stats, characters/items used, unlocks earned.
- [ ] **Endless mode** after victory (optional): keep chaining stages.
- [ ] Smoke check: boss spawns, reaches each phase, dies, victory fires.

## 0.8.0 — Audio (the deliberate gap)

- [ ] `AudioManager` autoload, bus layout (Master / Music / SFX / UI), volume
      from Settings.
- [ ] SFX: shot, hit, kill, gem, level-up, gate charge/ready/close, boss cues.
- [ ] Music: menu, stage loop, gate-charging intensity layer, boss, victory.
- [ ] Open-licensed sources (e.g. Kenney audio, OpenGameArt CC0) credited in
      `CREDITS.md`.

## 1.0.0 — Launch

- [ ] **Accessibility**: colour-blind-safe gate/elite colours, text scaling,
      reduced-flash mode, screen-shake toggle (from 0.2.0).
- [ ] **Rebinding UI** for gamepad and keyboard.
- [ ] **More locales** (es, fr) to prove the pipeline scales.
- [ ] **CI exports** Windows / Linux / macOS and uploads to itch.io with
      `butler` on every tag.
- [ ] itch.io page: gameplay GIF, cover, 5 screenshots, controls, credits.
- [ ] Low-end hardware pass (integrated GPU, 220 enemies, retro on/off).
- [ ] "Thanks for playing" screen and a final CHANGELOG/README pass.

---

## Tech debt / housekeeping

- [ ] Stable sub-resource IDs so regeneration is byte-for-byte reproducible.
- [ ] Move `map_gen` into `src/` for **runtime map generation** (endless
      variety instead of 3 committed variants) — it's fast enough.
- [ ] Wire `gdformat --check` as a blocking CI step.

---

### How to pick something up

1. Skim [`docs/CONTRIBUTING.md`](CONTRIBUTING.md) for where things live.
2. Keep the constraints at the top of this file true.
3. Add/update a headless smoke check under `tests/` and keep the suite green.
4. Note user-facing changes in [`../CHANGELOG.md`](../CHANGELOG.md) under
   `[Unreleased]`.
