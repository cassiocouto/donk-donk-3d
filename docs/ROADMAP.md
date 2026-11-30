# Roadmap — from vertical slice to a finished 1.0

Where Donk Donk goes from here, organised as milestones that each end in a
playable, shippable build. Order reflects dependencies (e.g. real art comes
before the enemy roster, so enemies are built once on their final models).
Nothing here is a promise — it's a planning aid. Keep the suite green and the
CHANGELOG updated at every step.

## What "finished" means (the 1.0 bar)

- [ ] **A run with an arc**: five stages, a **boss** on the last one, and a
      **victory screen** — not only death.
- [x] **At least 2 fully finished playable characters**: real 3D model,
      distinct stats and a signature weapon — 0.4.0.
- [ ] **At least 10 enemy types and 1 boss**, all on real models — the ten
      shipped in 0.5.0; the boss (Quaternius' Mushroom King fits the
      mushroom crew) is 0.7.0.
- [x] **1 complete scenario** (biome): real terrain material, props, boulders,
      sky, lighting, fog, ambient particles and a closed map border — 0.4.0.
- [x] **Real 3D models from open repositories** replace the placeholders that
      ship (characters, enemies, props, gate) — 0.4.0.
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

## 0.4.0 — Real art: open-licensed models + one complete scenario ✅ released 2026-11-30

### Pipeline

- [x] **One art family**: **KayKit** (Kay Lousberg, CC0) for the heroes,
      **Quaternius** (CC0) for monsters, rocks, trees, ground cover and the
      gate — chosen after a throwaway render test of the mix under the retro
      filter. KayKit comes from its official GitHub repos; Quaternius model by
      model from Poly Pizza (its Google Drive folders rate-limit scripts).
- [x] **Vendoring layout**: `assets/vendor/<pack>/` with each pack's
      `LICENSE.txt`, per-file sources in `assets/vendor/README.md`, and
      `tools/fetch_art.sh` to re-download everything. Stable-path scenes are
      thin wrappers (`Model` + `Shadow`).
- [x] **Generator respects real art** — via `tools/art_manifest.gd` rather than
      a skip list: it maps stable paths to vendored models (the generator builds
      the wrappers), lists `KEEP` files it must not touch, and holds the map art
      (gate frame, obstacles, border, ground cover).
- [x] **Animation mapping** by **role** (`idle`, `walk`, `attack`, `hit`,
      `die`): the role→clip map is stored on the model scene and played through
      `ModelAnim`, so it travels with the art. `EnemyDef` moves to 0.5.0, where
      it carries the stats of the 10 types.
- [x] `CREDITS.md` + in-game credits; AGENTS.md principle 1 describes vendored
      art.
- [x] Smoke check `tests/smoke_art`: every stable path loads, every mapped role
      is a real clip, no orphan vendored file, every pack has a licence.

### One complete scenario (biome) — the forest

- [x] **Terrain material**: a stylised shader (grass patches, dirt, rock on
      steep faces) instead of vertex colour — no textures needed.
- [x] **Obstacles** from real models: five rocks and two pines, one
      MultiMesh per mesh (`ScatterField`, formerly `BoulderField`).
- [x] **Props and dressing**: wispy grass, ferns, clover, flowers, mushrooms
      and bushes on free cells, off the gate ring. Thin blade grass and pale
      ruin columns were tried and dropped — they don't read from the camera.
- [x] **Closed border**: a ground apron past the edge and three rings of pines.
- [x] **Sky, light, fog**: procedural afternoon sky, warm sun, light haze.
- [x] **Ambient life**: drifting pollen/leaves; ground cover sways in the wind.
- [x] **Gate model**: a ruined stone arch with the same `Frame / Portal / Door /
      Ring` nodes.
- [x] Screenshots regenerated (`tests/capture_shots`) for the README.

### Two finished playable characters

- [x] **Donk** (KayKit Barbarian) and **Pixie** (KayKit Mage), with
      idle/run/attack/hit/death animations.
- [x] **Per-character stats and signature weapon** (`CharacterDef` +
      `Tuning`): Donk — heavy bolts that pierce and shove; Pixie — orbiting
      sparks fed by the usual upgrades.
- [x] `CharacterDef.finished`: release builds offer only finished fighters
      (`Roster.playable()`); the placeholders stay in debug builds.
- [x] Portraits rendered from the real models by a separate GL dev tool
      (`tools/render_portraits.tscn`), committed and protected by `KEEP`.

Known follow-ups: the placeholder fighters (Rusty, Bolt, Fern, Frost) still
need models, and Frost's stage-3 unlock only shows in debug builds until she's
finished; terrain scenes grew to ~2 MB each (the apron) — an indexed ground
mesh would shrink them.

## 0.5.0 — The horde: 10 enemies + elites ✅ released 2026-11-30

Every walker reuses the flow field; flyers and burrowers deliberately ignore
it. Enemy unlocks are staged by stage number **and** run time in `Tuning`.

- [x] **`EnemyDef` data** (`src/data/enemy_def.gd`, roster in
      `src/data/enemies.gd`, numbers in `Tuning.ENEMY_TYPES`): multipliers,
      XP, body radius, knockback resistance, first stage/time, weight, pack.
      Animation roles come with the model. All ten are Quaternius *Ultimate
      Monsters* (blob, big and flying rigs).
- [x] The 10 types (model in brackets):
  1. **Blob** [Green Blob] — the basic walker.
  2. **Runner** [Ninja] — fast, fragile, packs of four.
  3. **Brute** [Yeti] — slow tank, 85% knockback resistance.
  4. **Spitter** [Cactoro] — plants at range with line of sight and lobs
     globs; boulders block both.
  5. **Splitter** [Pink Slime] — breaks into two splitlings.
  6. **Bomber** [Mushnub Evolved] — stops beside you, blinks, explodes.
  7. **Charger** [Dino] — winds up and dashes until a rock stops it.
  8. **Shaman** [Wizard] — keeps its distance, heals nearby enemies (haste was
     left out: one clear job reads better).
  9. **Bat** [flying Demon] — flies over boulders, packs of three.
  10. **Burrower** [Mushnub] — tunnels unseen and untouchable, surfaces near
      you on a free spot.
- [x] **Elites**: armoured / fast / explosive on any type — bigger, an additive
      tint, 4x XP, heavy kill; chance grows per stage.
- [x] Smoke check `tests/smoke_enemies`: every type spawns, moves, takes damage
      and dies; each behaviour and modifier; the unlock table; no ground enemy
      on a boulder.
- [x] **Performance**: ~8 ms/frame of CPU at 220 mixed enemies (v0.4.0: 7.2 ms
      with blobs). Spawning was the hitch — a rigged model costs 0.6–1.4 ms to
      instance — so batches are **spread over frames** (`SPAWN_MAX_PER_FRAME`)
      instead of pooling, which stays on the shelf until deaths show up in a
      profile.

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
