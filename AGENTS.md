# Hand-over for Antigravity / Gemini (2026-12-12)

Read `CLAUDE.md` (the user's rules, which still apply), then `HANDOFF.md`. This note covers what Claude was in the middle of.

## The game
**Kindlewild** (renamed from Critter Clash). It's built in Godot 4.7.2 with GDScript: a free, non-commercial creature-catching adventure with real-time 1v1 auto-battles. The project is in `game/`, and its Godot is at
`%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64_console.exe`.
- Run tests from `game/`: `<godot> --headless --path . -s res://tests/<name>.gd`. The main ones are story_test, adventure_test, features_test, career_test, roam_test, sim_test, dojo_test, evolution_test, catch_evolve_test and manual_test (its beam-clash check is known to be flaky).
- Data check: `python tools/check-data.py`.
- Python for the art tools: `F:/ZombieGame/tools/ComfyUI_windows_portable/python_embeded/python.exe -I` (it has numpy and scipy).
- Image generation: the user's local ComfyUI on port 8188, used by `tools/make-scenery.py`. Do not use or stop the other ComfyUI on port 8199.

## Done on 2026-12-12
- **New title, Kindlewild:** used on the title screen, window, installer (`installer/CritterClash.iss`), `tools/release.ps1`, README and CREDITS.
  - The save folder deliberately stays `app_userdata/Critter Clash` (`config/custom_user_dir_name` in `project.godot`).
  - The installer AppId is unchanged, so upgrades still install over the old version.
  - The folder and file names keep the old name.
- **Mesozoic reskin of the Kindle Isles, chosen by the user as "Look + place names":**
  - `docs/MESOZOIC_RESKIN.json` holds the plan: a new name and look for all 54 maps, and a prompt for each of the 30 arena backdrops.
  - Place names are replaced across all game text, and map display names are set.
  - 54 lines describing modern technology were rewritten as prehistoric equivalents.
  - Backups of every changed file are in Claude's scratchpad: `...\scratchpad\prerename\`.
  - Deliberately unchanged, because saves or file links use them as keys: the "Turbine Badge" name, the trainer names "Accord Engineer", "Accord Engineers & Fulgaron" and "Accord Engineer Pike", and the prop sprite ids `tv` and `windmill`. Renaming them needs a save migration.
- **Arena backdrops:** `python tools/make-scenery.py mesozoic [keys]` repaints them from the plan. After repainting, run `python tools/split-arenas.py --sheet` (it writes 3 depth layers each, and the sheet goes to `tools/raw/arena_layers.png`), then `<godot> --headless --import`. Old backdrops are backed up in Claude's scratchpad: `...\scratchpad\arenas_pre_mesozoic\`.
- **Front layer:** `split-arenas.py` now uses Gemini's `front_mask`, which keeps only props.
- **Battle HUD** (`scripts/view/adv_battle.gd`): the HP bar pulses red below 22% HP, and move cards flash when their cooldown ends.
- **Design ideas:** `docs/GEMINI_IDEAS.md` has the ideas from Gemini that aren't built yet.

## Still to do (in order)
1. **Finish the arenas.**
   - A background job was repainting the 29 remaining arenas and then splitting them. If it didn't finish, rerun the two commands above for any arena whose picture still looks un-prehistoric.
   - Then run `--import` and check the layer sheet by eye.
2. **Redraw the overworld tiles and props as prehistoric.**
   - Tiles: `tools/make-tiles.py` is procedural, with hex colours. Turn grass into fern and cycad floor, paths into ochre earth, trees into conifers and cycads, and buildings into stilt huts and bone-and-timber halls.
   - Props: the PNGs in `game/art/world/`.
   - Use the `look` lines in `docs/MESOZOIC_RESKIN.json` as the guide.
   - Add the missing `campfire` sprite that `tools/check-data.py` reports.
3. **Proofread** the story text (`game/story/dialogue/*.json`, `game/world/scripts.json`) for leftover modern references.
4. **Run the whole test suite,** then update `HANDOFF.md`.

## Rules (from CLAUDE.md, short version)
- Everything must stay original. Never copy assets from, or name in image prompts, Pokémon, Coromon, Nexomon or the fan games the user mentioned.
- Keep rules and numbers in JSON. `game/scripts/core/` must stay free of nodes.
- Finish the Kindle Isles before starting any new region. Primal Eras ideas go in `docs/NEXT_REGION_PRIMAL_ERAS.json`.
- Ask the user before downloading models or doing anything on GitHub. Tests must never touch the real save slots.
- Don't run `tools/data/make_maps.py`, `tools/data/rpg_data.py` or `tools/make-sounds.py`.
