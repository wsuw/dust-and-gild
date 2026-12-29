# 《尘与金》（Dust & Gild）Vertical Slice Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a playable, Steam-quality Godot 4 vertical slice of *Dust & Gild* — a first-person fixed-workbench antique furniture restoration, hidden-compartment treasure discovery, and spotlight auction game using real multi-part PBR `.glb` models generated via KOICAD.

**Architecture:** Strictly decoupled 4-layer Godot 4 (GDScript) project inside `/home/wsuw/dust-and-gild/`: pure headless-testable domain logic (`scripts/core/`), procedural PCM ASMR audio synthesizer (`scripts/audio/`), 3D object-space `ImageTexture3D` restoration shader + multi-part KOICAD `.glb` workbench (`scripts/workbench/`, `shaders/`), and tactile game-feel HUD/modals (`scripts/ui/`). All 3D models are authored in `tools/cad/` and built strictly into `/home/wsuw/dust-and-gild/.koicad_workspace` without modifying `/home/wsuw/koicad`.

**Tech Stack:** Godot 4.8-stable Standard (Linux x86_64 + macOS dual-machine compatible, GDScript, Forward+/Compatibility), KOICAD CLI (`/home/wsuw/koicad/.venv/bin/koicad` or `KOICAD_BIN`), Build123d / `koicad_sdk`, GLSL-like Godot Shading Language (`gdshader`), procedural `AudioStreamWAV`, headless Godot test runner.

**Spec:** `/home/wsuw/dust-and-gild/docs/superpowers/specs/2026-12-29-dust-and-gild-design.md`

## Global Constraints

- Project root is `/home/wsuw/dust-and-gild/` (standalone git repo). NEVER modify any file in `/home/wsuw/koicad/` or `/home/wsuw/safehouse-roguelite/`.
- All KOICAD builds MUST pass `--workspace /home/wsuw/dust-and-gild/.koicad_workspace` and `--strict` (0 interference, grounded).
- Godot engine binary is Godot 4.8-stable Standard (GDScript, zero `.NET` dependency), installed locally under `~/.local/bin/godot` on Linux (matching macOS `4.8-stable` Standard). Enforce `.gitattributes` LF line endings and `.gitignore` exclusion of `.godot/`, `.DS_Store`, and `.koicad_workspace/` for seamless Linux + macOS dual-machine Git sync.
- Pure core logic in `scripts/core/` MUST have zero dependency on 3D rendering nodes (`Node3D`/`MeshInstance3D`) and pass headless tests via `godot --headless --path /home/wsuw/dust-and-gild -s tests/run_tests.gd`.
- Opening cash `$180`; 3 antique pieces (`vintage_nightstand`, `carved_wooden_chair`, `antique_chest`); 4 tools (`prybar`, `sander`, `sprayer`, `hardware`); `88%` coverage auto-completes to `100%`; auction eligible at `>= 70%` restoration; masterwork `×1.25` at `>= 95%`; matching paint style `+15%`; max 3 auction hype pushes.
- Zero silent graybox: every tool interaction, hidden loot reveal, market click, and auction bid/gavel MUST trigger procedural ASMR SFX and visual/particle feedback.

## Review Focus

1. **Insufficient cash or duplicate market purchase**: Attempting to buy a listing costing more than current cash, or buying the same listing twice, returns `{ok: false}` and leaves `cash` and `active_piece` unchanged.
2. **Zero-sample mesh & 88% coverage snap idempotency**: `RestorationScorer` and `RestorationSurface` never divide by zero when a mesh has 0 samples, and once coverage crosses `>= 0.88`, auto-snapping to `1.0` fires the completion reward signal exactly once.
3. **Hidden compartment anti-exploit**: Prying an already-opened drawer/back-panel cannot re-trigger loot payouts or duplicate hidden treasure bonuses.
4. **Auction hype-push exhaustion & walk-out floor**: Exceeding 3 hype pushes is rejected; if a push scares off the top bidder, the bid safely falls back to the second-highest valid offer (never `$0` or negative) and closes cleanly.
5. **Corrupt or missing save recovery**: Loading a missing, malformed JSON, or schema-invalid `user://save.json` gracefully resets to default state (`cash = 180`, `day = 1`, all tool levels = `1`) without throwing runtime errors.

---

### Task 1: Godot 4.8-stable Installation & Cross-Platform Project Scaffold

**Files:**
- Create: `~/.local/bin/godot` (downloaded official Godot 4.8-stable Linux x86_64 Standard binary)
- Create: `project.godot`
- Create: `.gitignore`
- Create: `.gitattributes`
- Create: `tests/run_tests.gd`

**Interfaces:**
- Produces: Executable `godot --version` returning `4.8.stable...`, valid Godot 4.8 project root `/home/wsuw/dust-and-gild/project.godot`, cross-OS Git rules (`.gitignore` + `.gitattributes`), and headless test harness `tests/run_tests.gd` exiting `0` on pass and `1` on failure.

- [ ] **Step 1: Install Godot 4.8-stable Standard Linux x86_64 to `~/.local/bin/godot`**

Download official `Godot_v4.8-stable_linux.x86_64.zip` from GitHub Releases with `curl -L`, extract via `python3 -m zipfile`, chmod `+x`, and install to `~/.local/bin/godot`.
Verify: `~/.local/bin/godot --version` prints `4.8.stable.official...`.

- [ ] **Step 2: Create `project.godot`, `.gitignore`, `.gitattributes`, and directory scaffold**

Create `project.godot` configured for Godot 4.8 (`config/name="Dust & Gild"`, `config/features=PackedStringArray("4.8", "Forward Plus")`, `run/main_scene="res://scenes/main.tscn"`, `window/size/viewport_width=1440`, `window/size/viewport_height=900`, `rendering/anti_aliasing/quality/msaa_3d=2`). Ignore `.godot/`, `.DS_Store`, `.koicad_workspace/`, and temporary exports in `.gitignore`, and pin `* text=auto eol=lf` in `.gitattributes`. Create directories `scripts/core`, `scripts/audio`, `scripts/workbench`, `scripts/ui`, `shaders`, `scenes`, `assets/models`, `assets/textures`, `tools/cad`, `tests`.

- [ ] **Step 3: Create minimal headless test runner `tests/run_tests.gd` (`extends SceneTree`)**

Implement a lightweight `assert_eq`, `assert_true`, `assert_approx` harness that runs registered test callables, prints pass/fail counts, and calls `quit(0)` or `quit(1)`.

- [ ] **Step 4: Verify headless Godot executes `tests/run_tests.gd`**

Run: `~/.local/bin/godot --headless --path /home/wsuw/dust-and-gild -s tests/run_tests.gd`
Expected: Exit code `0`, prints `0 failed`.

- [ ] **Step 5: Commit**

```bash
git add project.godot .gitignore docs/ tests/run_tests.gd
git commit -m "chore: scaffold Godot 4 project, design docs, and headless test runner"
```

---

### Task 2: KOICAD Multi-Part Real 3D Furniture Pipeline (3 Antique Pieces + PBR Textures)

**Files:**
- Create: `tools/cad/vintage_nightstand.py`
- Create: `tools/cad/carved_wooden_chair.py`
- Create: `tools/cad/antique_chest.py`
- Create: `tools/cad/build_assets.sh`
- Output: `assets/models/vintage_nightstand.glb`
- Output: `assets/models/carved_wooden_chair.glb`
- Output: `assets/models/antique_chest.glb`
- Output: `assets/textures/{oak_natural,walnut,brass}/*` (copied from KOICAD built-in seamless PBR maps)

**Interfaces:**
- Produces: 3 multi-part PBR `.glb` files with deterministic snake_case node names:
  - `vintage_nightstand.glb`: `frame_body`, `drawer_top` (pryable), `drawer_bottom`, `handle_top`, `handle_bottom` (hardware slots), `leg_fl/fr/bl/br`, `hidden_pocket_watch` (loot inside upper drawer cavity)
  - `carved_wooden_chair.glb`: `seat_panel`, `backrest_frame`, `leg_fl/fr/bl`, `leg_br_broken` (broken leg slot), `underseat_panel` (pryable hidden panel), `hidden_bond_roll`
  - `antique_chest.glb`: `cabinet_shell`, `drawer_1..4`, `back_panel_loose` (pryable rear panel), `handle_1..4` (hardware slots), `hidden_gold_bar`

- [ ] **Step 1: Fetch live KOICAD SDK contract**

Run: `/home/wsuw/koicad/.venv/bin/koicad sdk-doc --format markdown > /tmp/koicad_sdk_doc.md` and inspect allowed materials, part naming, and `kc.Assembly` API.

- [ ] **Step 2: Author `tools/cad/vintage_nightstand.py`, `tools/cad/carved_wooden_chair.py`, and `tools/cad/antique_chest.py`**

Each script defines a `@kc.model(name=..., domain="furniture")` function in `mm` (`+Z` up, `Z = 0` ground) with exact clearances (`>= 1.5 mm` between moving drawers/panels and shell so `--strict` volumetric interference is `0.0 mm³`), named parts matching the Interfaces block above, and realistic antique furniture proportions.

- [ ] **Step 3: Build & strictly verify all 3 models via KOICAD CLI (`--strict`) and export `.glb`**

Create `tools/cad/build_assets.sh` invoking `/home/wsuw/koicad/.venv/bin/koicad --workspace /home/wsuw/dust-and-gild/.koicad_workspace build <file> --mesh-quality high --strict` and copying exported `.glb` into `assets/models/` plus built-in seamless wood/metal PBR maps into `assets/textures/`.
Run: `bash tools/cad/build_assets.sh`
Expected: All 3 builds pass `--strict` (`passed: true`, `0` interferences, `0` floating parts), all 3 `.glb` files exist and are non-empty, and rendered verification PNGs inspected via `read_file` confirm clean antique furniture proportions.

- [ ] **Step 4: Commit**

```bash
git add tools/cad/ assets/models/ assets/textures/
git commit -m "feat(assets): generate 3 strict multi-part antique furniture GLBs via KOICAD"
```

---

### Task 3: Pure Core Domain Logic (Catalog, Market, Scorer, Auction, Save — Headless TDD)

**Files:**
- Create: `scripts/core/furniture_catalog.gd`
- Create: `scripts/core/market_logic.gd`
- Create: `scripts/core/restoration_scorer.gd`
- Create: `scripts/core/auction_engine.gd`
- Create: `scripts/core/save_manager.gd`
- Create: `scripts/core/game_state.gd`
- Modify: `tests/run_tests.gd`

**Interfaces:**
- Produces:
  - `FurnitureCatalog.get_piece(id: String) -> Dictionary`, `get_all_pieces() -> Array`, `get_paints() -> Array`, `get_paint(id: String) -> Dictionary`, `get_upgrade_def(tool_id: String, next_level: int) -> Dictionary`, `roll_hidden_loot(piece_id: String, prybar_level: int, rng: RandomNumberGenerator) -> Dictionary`
  - `MarketLogic.generate_listings(day: int, rng: RandomNumberGenerator) -> Array`, `inspect_listing(listings: Array, idx: int, cash: int) -> Dictionary`, `buy_listing(listings: Array, idx: int, cash: int) -> Dictionary`
  - `RestorationScorer.compute_score(state: Dictionary) -> Dictionary` returning `{percent: float, grade: String, base_estimate: int, style_match: bool, masterwork: bool, can_auction: bool}`
  - `AuctionEngine.create_session(piece_id: String, score_info: Dictionary, paint_id: String, loot_value: int, rng: RandomNumberGenerator) -> Dictionary`, `push_hype(session: Dictionary, rng: RandomNumberGenerator) -> Dictionary`, `accept_current_bid(session: Dictionary) -> Dictionary`
  - `SaveManager.save_profile(data: Dictionary, path: String = "user://save.json") -> bool`, `load_profile(path: String = "user://save.json") -> Dictionary`, `default_profile() -> Dictionary`
  - `GameState` (`Node`, autoload or root controller holding live `profile`, `listings`, `active_job`, `auction_session` and emitting clean signals)

- [ ] **Step 1: Write failing headless tests in `tests/run_tests.gd`**

Add tests pinning:
- `test_market_buy_and_inspect_guards` (Review Focus #1: insufficient funds and duplicate buy rejected without mutating cash; `$10` knock-test reveals clue once)
- `test_restoration_scorer_thresholds_and_zero_samples` (Review Focus #2: `0` samples never divides by zero; `0.88` snaps to `1.0`; `<70%` blocks auction; `>=95%` applies `×1.25` masterwork; style match `+15%`)
- `test_hidden_loot_single_claim` (Review Focus #3: second pry on same part returns `already_opened: true` and `0` bonus)
- `test_auction_hype_push_and_walkout_floor` (Review Focus #4: max 3 hype pushes; walk-out falls back to next bidder > 0 and closes cleanly)
- `test_save_manager_roundtrip_and_corrupt_recovery` (Review Focus #5: valid save roundtrips; missing/corrupt JSON resets to `$180`, Day `1`, tool levels `1`)

- [ ] **Step 2: Run headless tests to verify RED**

Run: `~/.local/bin/godot --headless --path /home/wsuw/dust-and-gild -s tests/run_tests.gd`
Expected: FAIL (missing core scripts).

- [ ] **Step 3: Implement `scripts/core/*.gd`**

Implement all 6 pure GDScript modules matching exact signatures and spec values (`$180` starting cash, `$10` knock-test cost, `88%` snap, `70%` auction threshold, `95%` masterwork `×1.25`, `+15%` style bonus, 3 distinct buyer personas, 3-tier tool upgrades).

- [ ] **Step 4: Run headless tests to verify GREEN**

Run: `~/.local/bin/godot --headless --path /home/wsuw/dust-and-gild -s tests/run_tests.gd`
Expected: PASS (0 failed).

- [ ] **Step 5: Commit**

```bash
git add scripts/core/ tests/run_tests.gd
git commit -m "feat(core): implement headless-tested market, restoration scorer, auction, and save modules"
```

---

### Task 4: Procedural ASMR Audio Engine (`scripts/audio/sfx_synth.gd`)

**Files:**
- Create: `scripts/audio/sfx_synth.gd`
- Modify: `tests/run_tests.gd`

**Interfaces:**
- Produces: `SfxSynth` (`Node`) with `play_sfx(name: String, pitch_jitter: float = 0.06) -> void`, `set_loop_active(name: String, active: bool, intensity: float = 1.0) -> void`, `set_muted(muted: bool) -> void`, `is_muted() -> bool`, and pure static generator `SfxSynth.build_wav_bank() -> Dictionary` returning valid `AudioStreamWAV` clips for `wood_thud`, `pry_creak`, `pry_snap`, `sand_loop`, `spray_loop`, `loot_chime`, `hardware_click`, `stage_complete`, `bid_paddle`, `gavel_slam`, `coin_burst`, `ui_click`.

- [ ] **Step 1: Write failing headless test `test_sfx_synth_builds_all_clips`**

Assert `SfxSynth.build_wav_bank()` contains all 12 clip names, each is an `AudioStreamWAV` with `data.size() > 1000`, and `sand_loop` / `spray_loop` have `loop_mode == AudioStreamWAV.LOOP_FORWARD`.

- [ ] **Step 2: Run headless test to verify RED**

Run: `~/.local/bin/godot --headless --path /home/wsuw/dust-and-gild -s tests/run_tests.gd`
Expected: FAIL.

- [ ] **Step 3: Implement `scripts/audio/sfx_synth.gd`**

Synthesize 44.1kHz 16-bit mono PCM waveforms in memory (bandpass-filtered pink/white noise for sanding & air-spraying, low-pass percussive envelopes for wood thud & gavel, woody resonant creak sweep for prybar, bright pentatonic bell arpeggio for hidden treasure & completion sparkle, metallic coin cascade).

- [ ] **Step 4: Run headless test to verify GREEN**

Run: `~/.local/bin/godot --headless --path /home/wsuw/dust-and-gild -s tests/run_tests.gd`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add scripts/audio/sfx_synth.gd tests/run_tests.gd
git commit -m "feat(audio): add procedural 44.1kHz ASMR SFX synthesizer"
```

---

### Task 5: 3D Object-Space Restoration Shader & Interactive Multi-Part Furniture Loader

**Files:**
- Create: `shaders/restoration.gdshader`
- Create: `scripts/workbench/restoration_surface.gd`
- Create: `scripts/workbench/furniture_piece.gd`
- Modify: `tests/run_tests.gd`

**Interfaces:**
- Consumes: `assets/models/*.glb`, `assets/textures/*`, `FurnitureCatalog`, `RestorationScorer`
- Produces:
  - `RestorationSurface` (`RefCounted` / helper): `setup(aabb: AABB, sample_points: PackedVector3Array, resolution: int = 32)`, `apply_brush(local_pos: Vector3, radius: float, channel: int, strength: float) -> Dictionary` returning `{changed: bool, sanded_ratio: float, painted_ratio: float, just_snapped_sand: bool, just_snapped_paint: bool}`, `get_mask_texture() -> ImageTexture3D`
  - `FurniturePiece` (`Node3D`): `load_from_catalog(piece_id: String, rng: RandomNumberGenerator, prybar_level: int)`, `apply_tool_hit(tool_id: String, world_pos: Vector3, hit_node: Node, delta: float, brush_radius: float, paint_def: Dictionary) -> Dictionary`, `get_restoration_snapshot() -> Dictionary`, signals `pry_opened(part_name: String, loot: Dictionary)`, `hardware_installed(part_name: String)`, `coverage_snapped(kind: String)`

- [ ] **Step 1: Write failing headless test `test_restoration_surface_brush_and_88_snap`**

Construct `RestorationSurface` with a `1×1×1` AABB and 64 synthetic surface sample points; verify brushing in `channel = 0` (sand) raises `sanded_ratio`, brushing `>= 88%` triggers `just_snapped_sand == true` ONCE and snaps `sanded_ratio == 1.0`, and subsequent brushes keep `just_snapped_sand == false`. Verify paint channel (`channel = 1`) requires sanded surface before accepting paint (or paints cleanly on sanded areas).

- [ ] **Step 2: Run headless test to verify RED**

Run: `~/.local/bin/godot --headless --path /home/wsuw/dust-and-gild -s tests/run_tests.gd`
Expected: FAIL.

- [ ] **Step 3: Implement `shaders/restoration.gdshader`, `scripts/workbench/restoration_surface.gd`, and `scripts/workbench/furniture_piece.gd`**

- `restoration.gdshader`: uses local `VERTEX` normalized against `uniform vec3 aabb_min` and `uniform vec3 aabb_size` to sample `uniform sampler3D mask_tex` (`r = sanded`, `g = painted`) + Triplanar projection of wood albedo/normal/roughness textures + procedural grime/peeling-paint noise overlay + `uniform vec3 paint_color`, `uniform float paint_roughness`, `uniform float paint_metallic`, and `uniform float flash_intensity` for the completion gleam.
- `restoration_surface.gd`: builds `32×32×32` `Image.FORMAT_RG8` slices into an `ImageTexture3D`, updates only touched Z-slices on brush strokes, tracks exact surface coverage against mesh-sampled points, and auto-fills mask channel to `255` once `>= 0.88`.
- `furniture_piece.gd`: instantiates the KOICAD `.glb`, computes combined local AABB, creates `StaticBody3D` trimesh colliders per part, tags pryable parts (`drawer_top`, `underseat_panel`, `back_panel_loose`) with subtle outline/pulse hint, animates drawer slide-out / back-panel pop-off on pry completion with hidden treasure pop-up + golden `OmniLight3D`, and handles broken leg / rusty handle replacement into gleaming brass/oak parts.

- [ ] **Step 4: Run headless test to verify GREEN**

Run: `~/.local/bin/godot --headless --path /home/wsuw/dust-and-gild -s tests/run_tests.gd`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add shaders/ scripts/workbench/restoration_surface.gd scripts/workbench/furniture_piece.gd tests/run_tests.gd
git commit -m "feat(workbench): add 3D object-space restoration shader and multi-part KOICAD GLB loader"
```

---

### Task 6: Warm First-Person Workbench Scene, Camera Rig, Particles & 4-Tool Controller

**Files:**
- Create: `scripts/workbench/workbench_controller.gd`
- Create: `scenes/main.tscn`

**Interfaces:**
- Consumes: `FurniturePiece`, `SfxSynth`, `GameState`, `FurnitureCatalog`
- Produces: Playable 3D workshop scene (`scenes/main.tscn`) with fixed first-person camera (`Camera3D`), smooth right-drag turntable yaw + clamped pitch (`-12°..38°`), scroll zoom, trauma camera shake, warm overhead desk lamp (`SpotLight3D`), rim light, `WorldEnvironment` (ACES Filmic + subtle Glow), oak workbench & circular turntable plinth, GPU particles (`sawdust_particles`, `paint_mist_particles`, `sparkle_particles`), and spotlight auction lighting mode (`set_auction_mode(enabled: bool)`).

- [ ] **Step 1: Implement `scripts/workbench/workbench_controller.gd`**

Handle right-mouse turntable orbit, scroll zoom, left-mouse continuous raycast for `1` Prybar (hold charge + shake + creak → snap), `2` Sander (drag paint + wood dust particles + sand loop SFX), `3` Sprayer (drag paint + mist particles + spray loop SFX), `4` Hardware Kit (click slot to install gleaming brass/wood part + sparkle burst + click SFX), plus `1–4` hotkeys and smooth spotlight auction lighting/rotation transition.

- [ ] **Step 2: Author `scenes/main.tscn`**

Assemble `Main` root with `WorldEnvironment`, `DirectionalLight3D` (subtle cool window fill), warm overhead `SpotLight3D` + auction `SpotLight3D`, workshop room backdrop + oak workbench desk + turntable disc, `Camera3D`, 3 `GPUParticles3D` nodes, `SfxSynth`, `GameState`, and `CanvasLayer` UI mount.

- [ ] **Step 3: Verify `scenes/main.tscn` loads cleanly in headless Godot with zero parse/runtime errors**

Run: `~/.local/bin/godot --headless --path /home/wsuw/dust-and-gild --quit-after 3`
Expected: Exit code `0`, zero `SCRIPT ERROR` / `ERROR` lines in stderr.

- [ ] **Step 4: Commit**

```bash
git add scenes/main.tscn scripts/workbench/workbench_controller.gd
git commit -m "feat(scene): build warm first-person workbench, turntable camera, and 4-tool controller"
```

---

### Task 7: Tactile Game HUD, Market Picker, Spotlight Auction Stage, Upgrades & Final Verification

**Files:**
- Create: `scripts/ui/game_hud.gd`
- Create: `scripts/ui/market_panel.gd`
- Create: `scripts/ui/auction_panel.gd`
- Create: `scripts/ui/upgrade_panel.gd`
- Modify: `scenes/main.tscn`

**Interfaces:**
- Consumes: `GameState`, `WorkbenchController`, `SfxSynth`, `FurnitureCatalog`, `MarketLogic`, `AuctionEngine`
- Produces: Complete end-to-end interactive UI overlays (zero SaaS dashboard tables):
  - Top floating bar: Cash (`$`), Day counter, live Restoration `%` + Star Grade (`C..S+`) + sub-step pills (暗格 / 打磨 / 喷漆 / 配件), Mute toggle, Tool Upgrade button, and "推上拍卖台" CTA (enabled at `>= 70%`).
  - Bottom tactile dock: 4 large tool hotbar cards (`[1] 撬棍`, `[2] 砂光机`, `[3] 喷漆枪`, `[4] 配件箱`), contextual paint finish swatches when Sprayer selected, pry charge ring near reticle, and animated floating callouts (`+$95 百年怀表!`, `打磨完成!`, `大师翻新!`).
  - Market Modal: 3 atmospheric antique lot cards with `$10` knock-test hollow sound clue & buy button (plus "免费刷新" if player has no active piece and low cash safety net).
  - Auction Stage Overlay: 3 stylized buyer cards with live speech bubbles & bid animations, current bid readout, "落锤成交" vs "鼓动抬价 (剩余 N 次)" tension buttons, and final profit breakdown receipt.
  - Upgrade Drawer: 3-tier upgrades for Sander, Prybar, and Sprayer showing real cost & gameplay effect.

- [ ] **Step 1: Implement `scripts/ui/game_hud.gd`, `scripts/ui/market_panel.gd`, `scripts/ui/auction_panel.gd`, and `scripts/ui/upgrade_panel.gd`**

Build clean programmatic Godot `Control` UIs with warm wood/brass/dark-slate `StyleBoxFlat` themes, hover/press animations, and `SfxSynth` feedback on every interaction. Wire into `scenes/main.tscn`.

- [ ] **Step 2: Run full headless test suite & scene boot verification**

Run:
```bash
~/.local/bin/godot --headless --path /home/wsuw/dust-and-gild -s tests/run_tests.gd && ~/.local/bin/godot --headless --path /home/wsuw/dust-and-gild --quit-after 3
```
Expected: All unit tests PASS (`0 failed`), main scene boots with exit code `0` and zero script errors.

- [ ] **Step 3: Launch live Godot window for playtest verification**

Launch `~/.local/bin/godot --path /home/wsuw/dust-and-gild` (desktop window on `DISPLAY=:0`) so the user can immediately playtest the first-person workbench!

- [ ] **Step 4: Commit**

```bash
git add scripts/ui/ scenes/main.tscn
git commit -m "feat(ui): complete tactile HUD, antique market, spotlight auction stage, and tool upgrades"
```
