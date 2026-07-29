# Roadmap / next steps

Where Donk Donk goes after the `0.1.0` vertical slice. Ordered roughly by
priority and dependency, not by promise. Nothing here is committed scope — it's
a planning aid.

## Guiding constraints (keep these true)

- **Placeholders stay code-generated and GPU-free.** The generator must keep
  running headless in CI (no Blender, no SubViewport captures). When real art
  arrives it replaces files at the **same paths / node & animation names** — no
  game-code churn.
- **Single source of truth** for data (`src/data/`), and **i18n from day one**
  (no hard-coded user-facing strings).
- Each new screen/system ships with a headless smoke check.

---

## Near term (polish the slice → `0.2.0`)

- [x] **Procedural terrain maps** — hills/valleys, slope-limited + BFS-verified
      reachable (see CHANGELOG). Follow-ups: biomes/palettes per map, terrain
      hazards, height-aware enemy pathing/AI, and letting slope affect move
      speed.

- [ ] **Persistence** (`user://` save): settings (language, retro toggle,
      fullscreen), best run stats, and character unlocks. New `SaveState`
      autoload.
- [ ] **Settings screen**: volume placeholders, language, retro toggle,
      resolution/fullscreen — reachable from Main Menu and Pause.
- [ ] **Unlock flow**: give Frost a real unlock condition (e.g. reach level N or
      survive M minutes) and persist it; wire the "denied" nudge to a hint.
- [ ] **Feel tuning pass**: knockback curves, spawn pacing, camera lerp, gem
      magnet acceleration. Add an in-editor debug overlay (FPS, enemy count).
- [ ] **Object pooling** for projectiles/enemies/gems if the 220 cap shows GC
      or spawn hitches on low-end hardware.
- [ ] **Damage/heal feedback**: floating numbers, brief enemy hit-flash
      (material emission tween), level-up pop.

## Mid term (content + depth → `0.3.0`)

- [ ] **Per-character starting stats & signature weapon** (data-only in
      `CharacterDef` + `Tuning`) so the roster plays differently.
- [ ] **More upgrades & weapon evolutions**; upgrade rarity weighting.
- [ ] **Enemy variety**: fast/tank/ranged blobs, simple elites, a timed
      mini-boss. New generator shapes (still primitive-based).
- [ ] **Pickups beyond XP**: heal orb, temporary magnet/nuke.
- [ ] **Meta-progression**: soft-currency dropped per run, a between-run upgrade
      board.
- [ ] **More locales** (add CSV columns): es, fr — proves the pipeline scales.

## Longer term (production → `1.0.0`)

- [ ] **Audio pass** (the deliberate gap): SFX + music, an `AudioManager`
      autoload, bus layout. Wire hooks now with no-op stubs.
- [ ] **Real art**: replace generated `.tscn`/`.png` placeholders with authored
      models/textures at the existing paths; optional pixel-texture + PS1 look.
- [x] **Controller support** — done (see CHANGELOG). Still open: an in-game
      **rebinding UI** and on-screen glyph hints that follow the active device.
- [ ] **Accessibility**: colour-blind-safe palettes, text scaling, screen-shake
      toggle, reduced-flash mode for the hurt vignette.
- [ ] **Steam/itch build hardening**: crash reporting, analytics opt-in,
      signed macOS build, CI that runs the export step.

## Tech debt / housekeeping

- [ ] Consider generating stable sub-resource IDs so regeneration is byte-for-byte
      reproducible (currently content-identical; Godot randomizes IDs).
- [ ] Split `play.gd` if it keeps growing (extract Spawner / RunClock nodes).
- [ ] Add a scene that exercises **every upgrade** applied to the player as a
      regression test.
- [ ] Wire `gdformat --check` as a blocking CI step once the style settles.

---

### How to pick something up

1. Skim [`docs/CONTRIBUTING.md`](CONTRIBUTING.md) for where things live.
2. Keep the constraints at the top of this file true.
3. Add/'update a headless smoke check under `tests/` and keep the suite green.
4. Note user-facing changes in [`../CHANGELOG.md`](../CHANGELOG.md) under
   `[Unreleased]`.
