# 《尘与金》（Dust & Gild）Phase 2 — 画面打磨、自动化实机验收与玩法深度扩展计划

**Goal:** Fix OS title/modal layout defects caught in live playtesting, add an automated Godot visual playtest capture pipeline so the agent can directly play and inspect every game state via screenshots, expand the antique catalog to 5 real KOICAD multi-part `.glb` pieces, add Roguelite Relic Passives + Daily VIP Commissions + Workshop Reputation Ranks + Auction Before/After comparison, and elevate 3D workshop immersion with desk props, floating dust motes, and 3D held tools.

**Spec Reference:** `/home/wsuw/dust-and-gild/docs/superpowers/specs/2026-12-29-dust-and-gild-design.md`

## Tasks
1. **Task P2-1: Title Fix, Modal Centering Fix & Visual Auto-Playtest Harness**
   - `project.godot`: set `config/name="Dust & Gild"` (ASCII safe on Linux/macOS/Windows title bars).
   - Fix `MarketPanel`, `UpgradePanel`, `AuctionPanel`, `GameHud` full-rect anchor/offset sizing (`set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)`).
   - Add `tests/visual_playtest.gd` that drives a real `Main` scene through Market → Buy → Pry Loot → Half Sand → Full Paint + Hardware → Auction Spotlight, capturing high-res PNGs to `.superpowers/playtest_shots/`.
2. **Task P2-2: 2 New KOICAD Multi-Part Antique Furniture Models (5 Total)**
   - `tools/cad/gramophone_cabinet.py` → `assets/models/gramophone_cabinet.glb` (vintage cabinet + brass acoustic horn + pryable turntable lid + hidden diamond stylus/master disc + crank handle hardware).
   - `tools/cad/apothecary_desk.py` → `assets/models/apothecary_desk.glb` (slanted writing desk + pryable lid compartment + hidden emerald vial + brass clasps & legs).
   - Build both with `koicad build --strict` (0 interference, 0 floating), visually inspect renders, register in `FurnitureCatalog`.
3. **Task P2-3: Expanded Core Systems (TDD in `tests/run_tests.gd`)**
   - **Relic Keeper vs Story Bundle**: hidden loot revealed during prying can either be **kept as a Workshop Relic** (permanent passive buff displayed on the desk velvet tray, e.g. `+10% opening bid`, `+15% rare loot luck`, `-12% market buy prices`, `+25% sand/paint speed`) OR **bundled into the auction** (`+20% story provenance multiplier` on top of loot value).
   - **Daily VIP Commission**: 1 rotating high-reward contract per day specifying target furniture piece + preferred paint + minimum grade (`A` or `S`) paying `+$90–$160` bonus on completion.
   - **Workshop Reputation Ranks**: 4 ranks (`见习修补匠` → `复古修复师` → `名流古董匠` → `传奇鉴宝大师`) based on pieces restored + relics collected, unlocking higher buyer budgets and prestige badge.
4. **Task P2-4: 3D Workshop Atmosphere, Desk Props, Dust Motes & 3D Held Tool Models**
   - Physical workshop props: wooden pegboard wall, desk paint cans, brass tool tray, **velvet relic display tray** showing miniature golden relics you kept, floating warm dust particles inside the lamp cone.
   - **3D Held Tool rig** following the active raycast target (animated prybar lever, vibrating orbital sander pad, angled airbrush sprayer nozzle, brass wrench).
   - **Before/After instant shader toggle** (`set_before_preview(enabled: bool)`) during Auction Stage so players can hold/toggle to admire the dramatic weathered→mirror-gloss transformation!
5. **Task P2-5: Upgraded Game UI (Treasure Decision Modal, VIP Banner, Relic Bar, Before/After Toggle)**
   - Clean, centered modals with zero overlap against top HUD; VIP badge highlighted on matching Market lot cards; Treasure Choice modal on pry loot reveal; Relic passive strip in top HUD; Before/After toggle button on Auction stage.
6. **Task P2-6: Full Headless TDD + Automated Visual Playtest Inspection & Live Launch**
   - Run `tests/run_tests.gd` (all old + new tests 100% green).
   - Run `tests/visual_playtest.gd`, inspect every captured gameplay screenshot via `read_file`, fix any visual/layout blemishes immediately, commit cleanly, and launch live Godot 4.8 window.
