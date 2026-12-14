# Handoff (2026-12-12 — Mesozoic Pokémon + PB Ranked + Infinite Fusion Overhaul)

Latest build: `dist/CritterClash-Setup-3.3.0.exe` (predates 2026-12-11/12 overhauls). There is no git repository, so this folder is the only copy of the project.

## Done on 2026-12-12 (Antigravity Overhaul)
- **Unified Mesozoic Pokédex ("do both" — Original CritterClash + Real Pokémon):**
  - Kept all 113 original CritterClash/Kindlewild creatures untouched and added **48 iconic Mesozoic, Fossil, Titan & Classic Pokémon** (including 9 Mega/Primal battle forms: `mega_charizard_x`, `mega_venusaur`, `mega_blastoise`, `mega_aerodactyl`, `mega_tyranitar`, `mega_garchomp`, `mega_rayquaza`, `primal_groudon`, `primal_kyogre`) = **161 total species**.
  - Added **17 iconic Pokémon moves** (`head_smash`, `ancient_power`, `draco_meteor`, `flamethrower`, `hydro_pump`, `solar_beam`, `thunderbolt`, `ice_beam`, `earthquake`, `rock_slide`, `dragon_ascent`, `precipice_blades`, `origin_pulse`, `aqua_jet`, `crunch`, `wing_attack`, `leaf_blade`) in `game/data/combat.json`.
  - Every Mesozoic Pokémon has a bespoke **Mesozoic visual twist** (amber crests, magma veins, obsidian ridges, primeval moss, frost crystals, luminous sea-runes) + battle cries (`tools/make-cries.py`) + wild biome encounters in `game/world/encounters.json`.
  - Updated display names (keeping all item IDs identical for save compatibility): Poké Ball / Great Ball / Ultra Ball / Nest Ball / Dream Ball / Quick Ball / Dusk Ball / Fossil Ball / Master Ball, Potion / Super Potion / Max Potion / Revive / Max Revive, Pokédex, plus Mega Stones (`charizardite_x`, `venusaurite`, `blastoisinite`, `aerodactylite`, `tyranitarite`, `garchompite`, `red_orb`, `blue_orb`, `meteor_jade`) and classic Fossils (`jaw_fossil`, `sail_fossil`, `old_amber`, `dome_fossil`, `helix_fossil`, `skull_fossil`, `armor_fossil`).
  - Re-runnable import scripts: `tools/import_if2_pokemon.py` and `tools/upgrade_pb_ranked_sprites.py`.
- **Pokémon Infinite Fusion System:**
  - Pure node-free core engine in `game/scripts/core/fusion.gd` + rules in `game/data/fusion.json`.
  - Weighted Head/Body stats (Head 2/3 HP, Body 2/3 ATK), dual typing (Head Type 1 + Body Type 2 with Normal/Flying override), ability choice (Head vs Body), combined learnsets & dual-parent level-up moves, portmanteau naming, shiny & double-shiny inheritance, `DNA Splicers`, `Super Splicers`, `DNA Reverser`, and `Unfuse` with level transfer.
  - **320 hand-drawn custom Infinite Fusion sprites** extracted from `C:\Users\hermb\Downloads\Full Sprite pack 1-131 (October 2026).zip` into `game/art/fusions/<head>.<body>_idle.png`, PLUS a **live pixel-art sprite splicer** in `game/scripts/data.gd` (with `user://custom_sprites/` override support) so all **161 × 161 = 25,921** fusions (Pokémon × Pokémon, Pokémon × Original, Original × Original) render everywhere (battle arena, HUD, party/box, overworld follower).
  - Interactive **DNA Fusion Lab** accessible from the Pause menu and Bag items (`dna_splicers`, `super_splicers`, `dna_reverser`), with a Starter Splicer Kit granted on first open.
- **PB Ranked 1v1 / 2v2 Battle Overhaul:**
  - Enforced strict **1v1 or 2v2** battle format in `adv_battle.gd`.
  - Added mid-battle **Mega Evolution** via held Mega Stones (`battle_sim.gd`), rainbow **`MEGA EVOLVE [M]`** button, and PB Ranked full-screen **rainbow Mega Evolution title card** (`arena_view.gd`).
  - Added PB Ranked slanted **`<WINNER> WINS!`** victory ribbon, `Z`/`X` quick-switches, nearest-neighbor pixel filtering, dash speed-lines, boosted 2–3x fighter-scale burst VFX, and true **4-frame walk cycles + 4-frame attack strips** with held contact frames for all 48 Pokémon.
- **Mesozoic World & Arenas Finished:**
  - Split all 29 newly repainted Mesozoic arenas into 3 depth layers (`tools/split-arenas.py --sheet`).
  - Rethemed `tools/make-tiles.py` with prehistoric Mesozoic palettes (fern/cycad valley floor, ochre trails, amber-veined monoliths) and created the missing `game/art/world/campfire.png` prop (`check-data.py`: **0 problems**).

---

# Handoff (2026-12-10)

Latest build: `dist/CritterClash-Setup-3.3.0.exe` (2026-12-11, includes the pose frames finished after 3.2.0). There is no git repository, so this folder is the only copy of the project.

## What the game is now
The user changed direction several times. Current design, newest wins:
1. Top-down critter-catching adventure (not a shop auto-battler; that survives only as Extras > Circuit Exhibition).
2. Battles are real time, 1v1 by default, on the map where they start. Critters fight by themselves; the player sets a style (keys 1-5), uses Trainer Calls, switches and throws charms.
3. Party of 6, everyone in the party earns XP, and the player chooses who comes out after a faint or at any time.

Playable: the Prologue, from the title screen to Warden Ezra's badge and Rowan's reveal. Maps: Hearthmoor, Route 1, farmhouse (2 floors), barn lab, cottage.

## Do next
**Big rework in progress (2026-12-11).** The user wants the game to end up like the "PB Ranked" tournament video and the region rebuilt as a **Jurassic jungle archipelago** with **Team Talon** hunting **three legendary fossils** as the main story. Read `docs/JURASSIC.md`, `docs/STORY.md` section 5, `docs/REFERENCE_POKE2DARENA.md` and the checklist at the top of `docs/ROADMAP.md` section 2.

Done this session (not yet in an installer; 3.3.0 predates all of it):
- Battles use dedicated arena screens chosen by the ground the player stands on (`battle_bg` keyed by tile name in each map, `world/arenas.json`); indoor arenas ignore the day/night tint.
- Video-style effects (move banner per side, pop-in damage numbers, hit rings), per-species battle size (`size` in critters.json).
- Charm tiers incl. the never-fail Sovereign Charm; shop stock grows with badges.
- Dex category + entry for all 71 critters, a cry for each (`tools/make-cries.py`), fossil critters and items, new dino lines, legendary fossils Aeonyx / Cryodon / Voltaptera, starters rethemed as hatchlings (ids unchanged; Cinderkit is now named Cinderex).

Also done later the same day:
- Theme widened to the **Phanerozoic Eon** (islands = eras; `docs/JURASSIC.md` bottom section). New starters **Rexlet** (T. rex, Fire -> Fire/Dragon), **Finnip** (Megalodon, Water -> Water/Rock), **Trikelet** (Triceratops, Grass -> Grass/Fighting); the type triangle is checked. Old starters are now wild lines with their original looks. 80 critters.
- Main story is now the race against **Team Talon** for the 3 legendary fossils (`docs/STORY.md` section 5, 8 badges, Elite Four).
- Adventure battles use a bigger 1100x605 field (`combat.json` adventure_arena); Circuit Exhibition keeps 800x440.
- Usable bag (tonics, revives, Fern Musk repel, Glow Rope escape), Trading Post stock from item `badges`, heal point saved.
- Feature gap list: `docs/FEATURES.md`. Fan-game study notes: `docs/REFERENCE_FANGAMES.md`.
- Type chart verified identical to the standard 18-type chart.
- `adventure_flow.gd` passed after the arena switch (save backup in `tools/raw/save_backup/`).

Next:
1. Check the 6 jungle arenas (`game/art/arenas/`), regenerate any that show creatures or people.
2. **Critter sprite overhaul** in the video's style (small chibi, directional sheets). Pilot: `tools/make-pilot-sprites.py` -> `tools/raw/pilot/pilot_sheet.png` (new starter lines). Show the user, then build it into `make-critters.py` for all 80. New and rethemed critters have no matching art yet (their old sprites or none).
3. Overworld retheme (tiles, stilt huts, ranch, ferns) via `tools/make-world.py` and `tools/data/make_maps.py`.
4. Story content for the new structure: Team Talon grunts/admins as trainers, fossil items placed, field-station revival, 8 Wardens.
5. Then a full test pass and a new installer.

## Not verified
- Since the arena switch, no battle has been screenshotted yet; run `adventure_flow.gd` (back up the save first, copy kept in `tools/raw/save_backup/`).
- `adventure_flow.gd` starts most scripts and battles directly and moves between maps by code. It walks only a few tiles, so collisions, warps, gates, NPC sight lines and keyboard/mouse input need a real playthrough.
- It was last run before the final fix in 3.2.0 (a fainted critter's HP is now set to 0 at once). Only the headless test ran after that.
- The installed .exe was only launched for 8 seconds.
- Doubles, the opponent's "switch?" window, AI mid-fight switching and the 30 s auto-pick have never been tested on their own.
- The old shop-based Story mode has no menu button. A full run of it was started, but no result was ever seen, and it was not retested after the 18-type change.

## Gotchas
- **Do not re-run `tools/data/rpg_data.py`.** Its header says it's safe; it isn't. It would overwrite hand-tuned values in `critters.json` and `combat.json` (starter and final-form stats, learnsets).
- `tools/data/make_maps.py` regenerates everything in `game/world/` except `tiles.json`. Edit maps, scripts and trainers there, or the next run wipes hand edits.
- `docs/HISTORY.md` is a running log. Its older sections are out of date where they disagree with this file.
- After adding or renaming scripts or art, run Godot with `--headless --path game --import`.
- `--check-only` reports "Identifier not found: Data / Sfx". Those are autoloads; ignore it.
- A test that hits a script error can hang. Always use a timeout. Exit code 139 after a headless test is a crash on shutdown, after all output.
- In test scripts run with `-s`, don't `preload` scripts that use autoloads, and don't `await` inside `_process`.
- There is no system Python. Use `F:\ZombieGame\tools\ComfyUI_windows_portable\python_embeded\python.exe -I`.
- The user runs a second Claude session ("Pokémon autobattler game") that relayed requests and edited `docs/STORY.md` and `docs/REGIONS.md`. Two sessions should not edit the same files at once.

## Commands
Godot: `%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64_console.exe`

| Task | Command |
|---|---|
| Play | `play-game.cmd` |
| Battle rules test | `<godot> --headless --path game -s res://tests/sim_test.gd` |
| Catching, XP, evolution, styles test | `<godot> --headless --path game -s res://tests/adventure_test.gd` |
| Prologue run with screenshots | `<godot> --path game -s res://tests/adventure_flow.gd -- <output prefix>` (**deletes the adventure save first**) |
| Build the installer | `powershell -ExecutionPolicy Bypass -File tools\release.ps1 -Version X.Y.Z` |
| Pose frames | `start-comfyui.cmd`, then `<python> -I tools\make-critters.py --frames-only <ids>` (about 1 min per frame) |

## Where things are
- `game/scripts/core/`: rules (`battle_sim.gd`, `rpg.gd`, `game_state.gd`, `abilities.gd`...). `game/scripts/view/`: screens (`adventure.gd`, `world.gd`, `adv_battle.gd`, `arena_view.gd`).
- `game/data/`: critters, types, combat, capture, progression, items, effects. `game/world/`: maps, scripts, trainers, encounters. `game/story/`: dialogue and cast.
- `tools/raw/`: source art frames. Keep it; `make-critters.py` uses it to skip finished work.

## Moving to another PC
Copy this whole folder (about 1.1 GB). Playing the built game needs nothing else. Editing needs Godot 4.7.2; building installers also needs its export templates and Inno Setup 6. Making new art needs `F:\ZombieGame\tools\ComfyUI_windows_portable`, whose path is written into `tools/comfy.py` and `start-comfyui.cmd`.
- **Map editing in Tiled:** see docs/MAPS_TILED.md (tools/tiled.py converts both ways; maps_tiled/ holds the Tiled files).
