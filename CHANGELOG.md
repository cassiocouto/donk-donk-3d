# Changelog

All notable changes to Donk Donk are documented here.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.5.0] - 2026-11-30

The horde: ten enemy types with their own tricks, and elites.

### Added
- **The horde: ten enemy types**, all on Quaternius *Ultimate Monsters*
  models: **blob**; **runner** (fast, fragile, in packs of four); **brute**
  (slow tank that shrugs off knockback); **spitter** (plants itself at range
  and lobs globs — boulders block its view and its shots); **splitter** (breaks
  into two splitlings); **bat** (flies over the rocks, in packs); **charger**
  (winds up, then dashes in a straight line until a rock stops it); **bomber**
  (stops beside you, flashes, explodes — kill it first and it pops for its
  gem); **shaman** (keeps its distance and heals the horde); **burrower**
  (tunnels under the rocks unseen and untouchable, surfaces next to you).
- Types unlock by **stage and run time** (stage 1 brings runners and spitters
  over time; brutes, splitters and bats join on stage 2; chargers and bombers
  on 3; shamans and burrowers on 4) and are picked by weight
  (`Tuning.ENEMY_TYPES`, `src/data/enemies.gd`).
- **Elites**: any spawn may be **armoured** (3x HP, resists knockback),
  **fast** (1.5x speed) or **explosive** (blasts on death) — bigger, tinted,
  worth 4x XP, and a "heavy" kill. The chance grows with the stage.
- Followers keep their type and elite modifier through the gate.
- `tests/smoke_enemies`: every type spawns, moves, takes damage and dies; each
  behaviour and elite modifier; unlock table; no ground enemy on a boulder.

### Changed
- Spawn batches are paid out a few per frame (`SPAWN_MAX_PER_FRAME`), so a
  late-game batch while the gate charges no longer hitches.

### Fixed
- The flaky second-gate failure in `smoke_gate`: parsed input is delivered per
  *process* frame, and after a heavy frame the test's physics-frame wait could
  end before the press landed. The test now waits on process frames.

## [0.4.0] - 2026-11-30

Real art: the game stops being a blockout. Two finished heroes, the horde on a
real model, and one complete scenario — a forest clearing.

### Added
- **Real art pipeline**: vendored CC0 models in `assets/vendor/` (KayKit by
  Kay Lousberg, Quaternius) with licences and per-file sources,
  `tools/fetch_art.sh` to re-download them, and `tools/art_manifest.gd`
  mapping each stable asset path to its model. The generator wraps vendored
  models at the same paths the placeholders used.
- **Donk and Pixie on real rigged models** (KayKit Barbarian and Mage) and the
  blob enemy on Quaternius' Green Blob — all animated.
- Animations are played by **role** (`idle`, `walk`, `attack`, `hit`, `die`)
  through `ModelAnim`; heroes swing when standing still, flinch when hurt and
  fall when they die; enemies flinch when struck.
- **Two finished fighters** with their own starting stats and a signature
  weapon. **Donk** (130 HP, slow): heavy bolts that pierce one enemy and shove
  hard. **Pixie** (80 HP, quick): no bolts — four **sparks** orbit her and zap
  whatever they touch; the usual upgrades feed them (Split Shot adds a spark,
  Velocity spins them faster, Piercing widens the orbit, Quickdraw shortens the
  re-hit delay).
- Character Select shows each fighter's weapon and stats; **portraits of the
  finished fighters are rendered from their models** (dev tool
  `tools/render_portraits.tscn`, needs a GL context; committed PNGs).
- Release builds offer only finished fighters (`CharacterDef.finished`); the
  placeholder ones stay available in debug builds.
- **One complete scenario — the forest**: a stylised ground shader (grass
  patches, bare dirt, rock on steep faces), real rocks and pines as the
  obstacles on blocked cells, a **closed border** (an apron of ground past the
  edge and three rings of forest, so the camera never shows the void), wispy
  grass, ferns, clover, flowers and mushrooms that sway in the wind, a bright
  afternoon sky with a warm sun and light haze, and pollen/leaves drifting
  around the player.
- **The gate is a ruined stone arch** (Quaternius) — same Frame / Portal /
  Door / Ring nodes, so the charge, door and beam work as before.
- `tests/smoke_art`: every stable asset path loads and every role maps to a
  real clip; no orphan vendored files; every pack ships its licence.

### Changed
- `BoulderField` became **`ScatterField`**: one MultiMesh per mesh of a
  vendored model (rocks, trees, ground cover), built at runtime from the source
  model so terrain scenes never copy meshes. Stage tints now shift the ground
  fully and the scattered models part-way.
- The arena lost its walls (the forest border closes it) and its night sky.
- Credits list the art packs (CREDITS.md and the in-game screen).

## [0.3.0] - 2026-11-30

Packaging: the game now remembers you, explains itself and talks to you in
your device's language.

### Added

- **Save file** (`user://save.cfg`, new `SaveState` autoload): settings, the
  best run (time, stage, level, kills), the number of runs, earned unlocks and
  whether the tutorial is done.
- **Settings screen** from the Main Menu and the Pause menu: language,
  fullscreen, retro pixel filter, screen shake, and Master / Music / Effects
  volume (the audio buses exist; they stay silent until the audio pass).
  Every change applies live and is saved.
- **Frost unlocks** the first time you reach **stage 3** — a toast announces
  it, and Character Select tells you the condition while she's locked.
- **Best run on Game Over**: each stat that beat your record is marked
  **NEW BEST**, and the best run so far is shown.
- **Button prompts follow your device**: every hint names the gamepad button
  ("A", "Start") or the key ("Enter", "F", "Esc") of whatever you used last,
  in your language.
- **First-run tutorial**: short tips (move, find the gate, start it, hold the
  ring, close the door) until you first reach stage 2.
- **Auto-pause** when the window loses focus or a controller disconnects.
- **Credits screen** (Main Menu → Credits) with a licence page carrying the
  Godot Engine MIT notice and its third-party components; `CREDITS.md` keeps
  the same entries.

### Changed

- The pause menu is a list: Resume / Settings / Quit to Menu.
- Character Select reopens on the fighter you last played.
- Tests: every scene uses its own save file (never the player's);
  `run_headless.sh` also fails on any `SCRIPT ERROR`, and CI runs that script.
  New `smoke_save` test.

## [0.2.0] - 2026-11-30

The slice becomes a stage-based run (Megabonk × Risk of Rain 2) and gets its
first polish pass: feedback on every hit, a proper door-closing moment, and
maps that get harder as you go.

### Added

- **Game feel.** Floating **damage numbers** and a white **hit-flash** on every
  enemy hit; an expanding ring on each death; **hit-stop** and **screen shake**
  when you're struck or a gate follower dies (shake can be turned off via
  `GameConfig.screen_shake`, exposed in Settings in 0.3.0); gems **pop out**
  of the body on a short arc; a **level-up beat** (the level label punches, a
  ring bursts, the game slows for a moment) before the upgrade cards appear.
- **Closing the door is a moment now.** The sim pauses, the door slams shut,
  the screen flashes, every **gem left on the floor is vacuumed** into you
  (their XP lands in the next stage — nothing is lost at the door any more),
  and a **stage-clear summary** shows the time on the stage, kills, followers
  and gems before **A / Enter / F** takes you on.
- **Maps get denser every stage.** Nine maps in three boulder-density tiers
  (10/16/20 %): stage 1 is open, stage 2 tighter, stage 3 onward the densest.
  Each stage also gets its own **ground tint** (green, autumn, frost, ember).
- **Debug overlay** (F3 / gamepad **Back**, debug builds only): FPS, draw
  calls, entity counts, flow-field rebuilds, current map and tier, time scale.

- **Stages and the gate** — the single arena becomes a chain of stages
  (Megabonk × Risk of Rain 2). Each stage is a generated map: explore it, find
  the **gate** (marked by a light beam, and by an arrow at the screen edge when
  it's off-screen), press **A / F** inside its ring to start charging, hold the
  ring while the horde spawns **×2.5**, then press **A / F** again to **close
  the door behind you**. The next stage loads on a different map with your
  level, upgrades and HP intact — and every enemy that was inside the ring when
  the door shut follows you through with **+50% of its remaining HP**.
  - The difficulty clock is now the **total run time** (`RunState.run_time`): it
    never resets between stages, so each stage starts as hard as the last ended.
  - HUD: stage number, gate charge bar with context prompts, gate pointer,
    "Stage N" banner and a fade between stages. Game Over shows the stage
    reached.
  - New `interact` input action: gamepad **A**, keyboard **F**.
- **Boulders.** Maps now carry a per-cell obstacle mask: wobbly ridges that form
  chokepoints and ragged blobs that break up the open ground. Nothing walks
  through them — the player and enemies slide along the rocks. The generator
  keeps the start and gate clear, places the gate in the free cell farthest from
  the start, and **proves** every free cell is connected and that a path at
  least **3 cells wide** joins start and gate (layouts that fail are re-rolled).
  Boulders render as one MultiMesh per map from a new generated placeholder.
- **Smarter horde.** Enemies follow a **flow field** — one BFS from the
  player's cell, re-flooded when the player changes cell (checked every
  0.25 s) — to walk around boulders, chase straight when close with line of
  sight, and push apart with a cheap **separation** force instead of stacking.
- Tests: `smoke_map` re-proves the boulder mask and the wide start→gate
  corridor; new `smoke_flow` (the field always leads to the player; enemies path
  around rocks) and `smoke_gate` (activate → charge → close → next stage, with
  the right enemies carried along). Each test scene now runs under a timeout.

- **Procedural terrain maps with guaranteed reachability.** A new generator
  (`tools/map_gen.gd`) builds maps with multiple hills and valleys from smooth
  radial features, flattens the border, then **slope-limits** the heightmap so
  every adjacent step is walkable — making the whole surface one connected
  manifold with **no unreachable or trappable zones**. A BFS flood-fill
  *verifies* 100% reachability before saving. GPU-free, deterministic, 3
  variants; the game picks one per run.
  - `TerrainData` resource with a bilinear `height_at()` sampler; `Maps`
    single-source constants.
  - Player, enemies, gems and projectiles ride the terrain surface; the camera
    follows the player's height. The arena env was slimmed to sky/moon/walls;
    ground + props now come from the terrain.
  - `tests/smoke_map` independently re-verifies reachability, bounded slope and
    relief for every variant (wired into `run_headless.sh` + CI).

- **Gamepad support** across every screen (Xbox-style layout, auto-mapped by
  Godot): left stick / D-pad to move and navigate, A confirm, B back, Start
  pause, X cycle language, Y quit-to-menu from pause, splash advances on any
  button. Joypad events added to the Input Map alongside the keyboard bindings;
  movement deadzone tuned to 0.2.
- **Camera rotation**: orbit the follow camera with **Q/E**, the right stick, or
  the shoulder buttons (LB/RB). Movement is now **camera-relative**, so pushing
  "up" always heads away from the camera regardless of angle.
- **`AGENTS.md`**: a contributor/AI-agent guide (commands, conventions, the
  headless gotchas). Establishes **gamepad as the primary input device**;
  keyboard/mouse are the secondary path.

### Changed

- **Boulders block shots.** Projectiles stop at a rock (with a chip burst) and
  the auto-aim ignores enemies hidden behind one, so no shot is wasted.
- **The gate keeps off the arena wall** (at least 9 cells from the border), so
  the charge fight no longer happens with the camera staring past the edge.
- CI and the docs target **Godot 4.7.2**.
- `play.gd` is split: `StageDirector` (terrain, flow field, gate, stage
  transitions) and `Spawner` (difficulty ramp, gate pressure) are their own
  nodes under `src/systems/`; the play scene remains the entity hub.
- Decorative props are scattered only on free cells, away from the start and
  gate; the small walk-through rock prop is no longer scattered so it can't be
  mistaken for a boulder.
- The pause menu and level-up overlay consume their confirm press, so the **A**
  that closes them can't also trigger the gate.
- The arena hint now lists the gamepad bindings first.

- **Bumped the engine target to Godot 4.7** (`4.7.x`); CI now provisions
  Godot 4.7.1. No source changes were needed for the migration — the project
  imports, boots and passes both smoke tests unchanged under 4.7.

Further planned work is tracked in [`docs/ROADMAP.md`](docs/ROADMAP.md).

## [0.1.0] - 2026-07-27

First playable vertical slice — the full Splash → … → Game Over → Retry loop
runs from a clean checkout with only Godot 4.3 installed.

### Added

- **Project scaffolding**: `project.godot` (16:9 1280×720 window, resizable,
  F11 fullscreen), Input Map actions, GL Compatibility renderer, Godot
  `.gitignore`.
- **Autoloads**: `SceneManager` (faded screen switching), `Locale` (i18n with
  key/English fallback + language cycling), `GameConfig` (window + retro
  toggles), `RunState` (baton between screens).
- **Data layer (single source of truth)**: `CharacterDef` resource, the 6-fighter
  `Roster`, gameplay `Tuning` constants, and the `Upgrades` pool.
- **Internationalization**: `locales/translations.csv` with English + pt-BR,
  imported to `.translation`; in-menu language toggle (L).
- **Placeholder generator** (`tools/placeholder_gen.gd`): procedurally builds and
  saves every asset — animated low-poly character blockouts (idle/walk),
  2D portrait busts, enemy blob (waddle), XP gem (spin), reusable props
  (tree/rock/crystal), the night arena environment, the pixel "DONK DONK"
  wordmark and app icon. Runs from the editor or one-command headless; **GPU-free**.
- **Screens**: Splash (fading logo + blink prompt), Main Menu (live orbiting 3D
  backdrop), Character Select (portrait grid + live 3D idle preview on a pedestal
  + locked Frost), Play (arena), Game Over (run stats + Retry / Main Menu).
- **Gameplay loop**: WASD/arrow movement, 3/4 top-down follow camera, auto-attack
  with fanned multishot projectiles, difficulty-ramped enemy spawner, contact
  damage with i-frames, XP gems with magnet pickup, level-up with three random
  upgrade cards, HUD (XP/HP/level/timer/kills), hurt vignette, pause menu.
- **Optional retro low-res render**: 640×360 SubViewport upscaled nearest,
  toggle live with F10.
- **Tooling & docs**: headless smoke tests (`tests/`), a screenshot capture
  harness, GitHub Actions CI (import + smoke tests + optional gdlint),
  export presets for Windows/Linux/macOS, `.gdlintrc`, README (with a Windows +
  Ubuntu dev-environment guide), `tools/README.md`, and `docs/CONTRIBUTING.md`.

### Known limitations

- No audio (intentional for this milestone).
- All art is placeholder (code-generated) and meant to be swapped for real art.
- No persistence: unlocks, settings and high scores are not saved yet.
- Frost is permanently locked (content stub).

[Unreleased]: https://github.com/cassiocouto/donk-donk-3d/compare/v0.5.0...HEAD
[0.5.0]: https://github.com/cassiocouto/donk-donk-3d/compare/v0.4.0...v0.5.0
[0.4.0]: https://github.com/cassiocouto/donk-donk-3d/compare/v0.3.0...v0.4.0
[0.3.0]: https://github.com/cassiocouto/donk-donk-3d/compare/v0.2.0...v0.3.0
[0.2.0]: https://github.com/cassiocouto/donk-donk-3d/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/cassiocouto/donk-donk-3d/releases/tag/v0.1.0
