# Expansion plan: a full Kindle Isles adventure (2026-12-12)

The user asked for Adventure mode to reach the scope of a classic handheld monster game (Pokémon Diamond as the yardstick): a world as big, a story as long or longer, and a move list of comparable size. They also asked that it **follow the storyline with no gaps**.

## Rules for this work
- **The storyline is `docs/STORY.md` section 5**, with the dialogue already written for Story mode (`story/dialogue/ch1.json`, `ch2_5.json`) reused scene for scene. Every Story mode beat happens in Adventure, in the same order, at a real place on the map. New chapters (Wyrmrest, Crown Village, the League) are written to fit between them without contradicting anything.
- Every island is reached by a route, a ferry or a cave. There are no "you arrive at the next island" jumps.
- Each chapter ends where the next one begins: the last scene names the next place, and that place is where the player goes.
- Do not run `tools/data/make_maps.py` (its Hearthmoor and Route 1 are older than the hand-edited maps). New maps come from `tools/data/make_islands.py`, which only writes the new maps.

## Yardstick
| | Diamond | Target |
|---|---|---|
| Settlements | about 16 | 14 |
| Routes | about 30 | 22 |
| Dungeons | about 12 | 14 |
| Badges / League | 8 + Elite Four + Champion | 8 + Circuit Council (4) + Champion |
| Moves | about 467 | 400+, with 4 chosen moves per critter, TMs, tutors and a move relearner |
| Main story | 30–40 hours | 30+ hours with side quests and postgame |

## Status (2026-12-12, end of day)
**Built: chapters 1 to 8 and the postgame legends**, 48 new maps from `tools/data/make_islands.py` (with `islands_ch5_6.py` and `islands_ch7_8.py`). The builder checks every map: row sizes, tiles, warps landing on walkable tiles, every person, sign, door and trigger reachable from every arrival, scripts, trainers, speakers, encounter tables, items and critters all existing, and buildings that would be cut off by the map's top edge.

What changed from the table above while building:
- Chapter 1 has no Ashport or Ember Canyon map: Cinder Pier, Route 2, Cinderreach, Route 3 Cliff Path, the Spiral Fossil sea cave, the Ember Ring and Tunnel Six (two floors).
- Chapter 2: Mire Landing, Route 4 boardwalks, Lanternmire, Lantern Hall, Lantern Ruins, the Accord warehouse. The Canopy Bridge (Route 5) opens when Morrowisp is calm.
- Chapter 3: Routes 5 and 6, Voltspire (museum with the fossil revival machine, Strata Tower door, Move Tutor), Turbine Hall, the Accord archive, Lightning Grove, the Turbine Hall roof. The harbour opens after Fulgaron.
- Chapter 4: Dune Landing, Route 7, Sandhollow, the Desert Palace (Talon Fossil in the annex), the Talon hideout (grunts, Flint and Marla, Vesper with Rowan, Hale and Sarcolith).
- Chapter 5 Wyrmrest (new story, `islands_ch5_6.py`): poachers banding wild dragons; Rowan drops his band and fights beside you; Odessa explains the three fossil beasts were keepers of the Crown's weather. Her ice-breaker is the only way into frozen Rimeholt, which is why the route goes through Wyrmrest.
- Chapter 6 Rimeholt: Route 9, every Warden gathered (Juno's arrival line names Odessa in Adventure only), Rowan's fair fight, Juno, the Night of Three Strikes on the glacier, Thalassyr in the bay, then the anonymous message and the Accord roof in Voltspire.
- Chapter 7 The Crown: the Voltspire ferry, Crown Landing, Route 10 Pilgrims' Road, Crown Village (Rook holds the gate), the Summit Path (Flint and Marla, Vesper), the summit (Hale, Aurelith, the Sovereign Charm).
- Chapter 8: Rook's Summit Hall, Route 11, the Basalt Caverns with Rowan's last battle, the Circuit Council (four rooms), Champion Aurora, the Hall of Fame and the epilogue.
- Postgame: Aeonyx in Tunnel Six's depths, Cryodon in Rimeholt Bay, Voltaptera in the Lightning Grove, each at the place the epilogue names.
- Level caps per badge (critters.json `rpg.level_cap_per_badge`) now follow the Warden aces: 12, 20, 26, 32, 38, 44, 48, 54, 62, 70.
- `tests/islands_flow.gd <prefix> <chapter>` plays each chapter's story scripts through the real Adventure screen and logs every battle.

### Overworld art v2, evolution check and new families (2026-12-12, later)
- **Tiles v2** (`tools/make-tiles.py`; v1 kept in `tools/raw/make-tiles_v1.py`): 4-frame water with soft ripples, foam shorelines that move, grass / snow / ash / sand / mud spilling softly over lower ground (`art/world/edges.png`), cliffs with a lit top and a shaded face, shadows under boardwalks and bridges, rounded tall-grass clumps, and look-alike grass / path / sand / snow tiles picked per cell. Rules live in `world/tiles.json` "edges", "anim" and "variants"; `world.gd` builds the overlay once per map. Tile names didn't change, so no map needed editing. After rebuilding tiles, run `godot --headless --path . --import` or Godot keeps the old texture.
- **Evolution test** `tests/evolution_test.gd`: every evolution, every method and its trigger, time and weather, the Still Stone, what evolving keeps, no loops, `evolved_for_level`. Fixed while writing it: evolving no longer revives a fainted critter; a held evolution item is used up; the Team menu's "Use item" follows the same rules as the bag (Still Stone, time of day); cancelling an item evolution gives the item back; the bag waits for the evolution scene before letting you walk again; critters at the level cap can still evolve after a battle.
- **New families** (`tools/data/add_families.py`): Zaplet → Stormhawk, Kindlehog → Blazeboar, Mosslet → Mossback, Thornlet → Thornbeast, Coralit → Coralord, Fawnbloom → Bloomstag (day), Hexlet → Hexowl (night), Glimmite → Spectrail (night), Pummeroo → Magmaroo, Psypup → Seerhound (bond), and Seedling → Sapling → Elderoak. Non-legendary families are now 5 single-stage, 24 two-stage and 9 three-stage. The new species are "adventure_only" (kept out of the Story shop) and show a placeholder until `tools/redraw-all.py` is run again after the current redraw; their cries are made.
- Story characters standing on maps (36 of them, Rowan, Vesper, Hale and others) now say an in-character line when you talk to them; before, nothing happened.

### Battle rules: no time limit, the League answers a legend (2026-12-12)
- **No time limit in Adventure** (wild and trainer battles): a battle goes on until one side is out. To stop walls and healers stalling forever, after 120 seconds every hit lands harder (+2% a second, up to 4x), announced once with a banner. Numbers: combat.json "stall_breaker"; code: battle_sim.gd `no_time_limit`, `stall_mult()`. Story mode keeps its time limits. Story-encounter goals that count time (survive, protect) still work.
- **Hale's summit battle** used to field all six of his critters at once; he now sends them one at a time and keeps the weather that changes every 15 seconds (trainer keys "weather_cycle", "cycle_every").
- **The League answers a legend** (`Rpg.league_answer`, trainer key "vs_legend"): if your team holds a legendary, primal or mythical critter, each Councillor fights 3 levels higher with two golden critters, and Aurora fights 4 levels higher with her own legend Zenithar, Titanshell and Zapcoil (Steel and Poison, against Aurelith's Fairy side), and two golden critters.
- **Sixfold Chorus** (Aurelith) hits six times; in Adventure's one-on-one battles each hit uses "adventure_power" 0.35 instead of 0.8 (Story mode unchanged). On its own, Aurelith used to beat Aurora's full team every time.
- **Aurora scales to your team**: without a legend she brings Raptoryx, Infernix, Leviawave, Elderoak, Zapcoil and a Voltwyrm ace (Lv56-60); with a legend she brings Zenithar, Titanshell, Megalomaw, Zapcoil, Voltaros and Tyrannoblaze (Lv65-67, two golden). Auto-battle win rates: about 20-32% without a legend, about 30% with Aurelith.
- `tests/balance_probe.gd -- <runs> [team,ids] [trainer] [foe:lv,...]` fights every Warden, Councillor and the Champion headless and prints win rates. With a typical evolved team plus Aurelith: Rook 100%, Ash 83%, Nerei 43%, Sylvan 100%, Vex 96%, Aurora 26% (auto-battle only, no Trainer Calls or items). 

## Chapters, places and beats
| Ch | Island | Places (new maps) | Badge | Story beats (Story mode scene ids) |
|---|---|---|---|---|
| 0 | Hearthmoor | (built) Hearthmoor, Route 1, Meadow Ring | Sprout (Ezra) | prologue, rowan_reveal. The professor sends you to Cinderreach; the ferry opens. |
| 1 | Cinderreach | Ferry Pier, Route 2 (coast), Ashport, Route 3 (ash fields), Cinderreach, Cliff Path, Spiral Cliffs, Ember Canyon arena, Tunnel Six | Ember (Bram) | c1_arrive, c1_talon (tag battle with Rowan vs Flint & Marla), c1_bram_pre/post, c1_tunnel, Pyrrhosk (survive), c1_end. Spiral Fossil found on the sea cliffs. |
| 2 | Lanternmire | Route 4 (boardwalks), Mirewood (fog forest), Lanternmire, Lantern Ruins, Accord Warehouse | Lantern (Lys) | c2_arrive, c2_lys_pre/post, c2_rowan_pre/post, c2_talon, c2_vesper, c2_morrowisp_pre, Morrowisp (protect), c2_end |
| 3 | Voltspire | Route 5 (canopy bridges), Route 6, Voltspire (city, museum, Strata Tower, harbour), Accord Tower (floors), Lightning Grove, Turbine Roof | Turbine (Tobi) | c3_arrive, c3_twins, c3_tobi_pre/post, c3_tower, c3_stormwing, Vesper, c3_vesper_post, c3_engine, Fulgaron, c3_end |
| 4 | Sandhollow | Route 7 (dunes), Dunewell oasis, Route 8, Sandhollow, Desert Palace, Talon Hideout (floors) | Dynasty (Mika) | c4_arrive, c4_mika_pre/post, c4_hideout, Flint & Marla, c4_vesper_pre (double battle with Rowan), c4_vesper_post, c4_hale, Sarcolith (duo), c4_end. Talon Fossil in the palace. |
| 5 | Wyrmrest (new) | Route 9 (sea crossing), Wyrmrest village, Wyrm Peaks, Wyrm Shrine | Wyrm (Odessa) | New: Talon grunts poach wild dragons with forced goldens; Odessa and the dragon shrine; Rowan learns to battle without the band. Ends pointing north to Rimeholt. |
| 6 | Rimeholt | Route 10 (snowfield), Frostfall, First Circuit Ruins, Glacier, Frozen Bay | Tide (Juno) | c5_arrive, c5_rowan_pre/post, c5_juno_pre/post, c5_strikes, Vesper, c5_dawn, c5_thalassyr_pre, Thalassyr (all alive), c5_end, c5_rooftop (back in Voltspire) |
| 7 | The Crown | Crown Trail, Crown Summit | — | f_arrive, Flint & Marla, f_fm_quit, f_vesper_pre/post, f_hale_pre, Hale, f_hale_post, Aurelith, f_ending, f_epilogue (moved after the League) |
| 8 | Crown Village | Crown Village, Route 11, Basalt Caverns (Victory Road), Circuit Council, Champion Hall | Summit (Rook) | New: Rook's badge, the last Rowan battle in the caverns, Councillors Ash, Nerei, Sylvan, Vex, Champion Aurora (the professor's mentor), Hall of Fame, then the epilogue. |
| Post | All islands | Reef Caves, eclipse peak, Strata Tower floors | — | Aeonyx, Cryodon and Voltaptera loose on three islands, Nacrelle, Nyxaurel, Vesper in the Strata Tower, Warden rematches. |

Levels (Warden aces): Ezra 8, Bram 16, Lys 22, Tobi 28, Mika 34, Odessa 40, Juno 45, Hale 50, Rook 54, Council 56–60, Aurora 63.

## Moves (later phase)
Today a battling critter uses its type's basic attack, one learned coverage move and its signature. The Diamond-style version:
- Each species learns 10–16 moves by level; the player picks 4 to bring (basic + 2 coverage + 1 energy move), from the team menu.
- TMs found on the map and sold in shops, move tutors in towns, a move relearner in Voltspire.
- New moves are built from the existing kinds (projectile, bolt, pulse, melee, dash, nova, spray, self...) across all 18 types, each with its own name, effect and pose, then balanced with `tests/sim_test.gd`.


## Bug, animation and story pass (2026-12-12)
- **Animation glitches fixed:** Rimerix, Chitrix, Leviawave, Origenix, Nacrelle, Megalomaw, Sproutling and Sparkit had frames where pale body areas were cut out as background (dark or see-through patches, flickering between frames). Cause: `pixelize.py` treats pale patches close to the grey background as holes. `make-critters.py` now uses `--tolerance 30` for base and pose frames, and the affected sheets were re-pixelized from their raw renders.
- `tools/fix-frame-scale.py` (report with `--dry`) finds frames drawn at a different scale; height alone is not a reliable signal (raised wings flag too), so check its findings by eye before running it without `--dry`.
- **Story continuity:** Rowan's band (wristband snaps in Voltspire; at Wyrmrest he removes Stormwing's last gold band), Juno's badge is the seventh not the last (`c5_juno_post_adv`), the museum explains its backup machine while the revival machine is stolen (`museum_stolen`), Cinderreach's gym trainer is now Miner Asha (the Councillor is Ash), and Aurora's legend line names the legend you actually brought (`{legend}` in `vs_legend.intro`).
- **Difficulty:** Juno Lv42-44; Vesper (summit) Lv48-50, one golden; Hale's team is Velocirend, Pyrophoenix, Shadewraith, Titanshell, Zapcoil, Infernix (Lv48-51), with the weather cycle. Vesper and Hale do not scale on legends, because the story hands everyone Thalassyr. Thalassyr: boss HP x2.6, attack x0.4, still "keep everyone standing" (Switch and Fall back are the answer).
- **Pose-lock test (IP-Adapter Plus SDXL + ControlNet Union, `comfy.locked_pose`, `tools/test_locked_pose.py`):** untuned it gives worse frames than MiniMax H3 (neon glow, halos, smeared faces; off-model scores 50-120 vs 15-40). Models stay installed; the pipeline still uses H3.
- **Blender:** `tools/blender_sprite_rig.py` bends one sprite with a lattice for perfectly consistent idle/lunge/recoil frames, but cannot move limbs.


## Battle overhaul (2026-12-12, from the user's real-time arena spec)
Kept: Kindle Isles story, critters and maps; no battle timer (the stall breaker plays the Sudden Death role); one side view mirrored left/right plus new poses.
- **Auto / Manual (Tab, saved in options.manual).** Auto: critters steer, dodge and guard themselves; you call moves (1-4) and Trainer Calls. Manual: you steer the lead critter (WASD/arrows), dash (Space/Shift: 0.2 s, i-frames 0.25 s, 1.5 s cooldown), brace (G), switch (Q); it only attacks when you press 1-4, and only once in range.
- **Brace (spec guard):** 0.5 s, blocks 65 %, no knockback, no guard meter. Manual: a caught hit refunds the cooldown (PERFECT BRACE!), a miss costs 3 s.
- **Move cards** pulse when the move is ready AND in range (BattleSim.in_range).
- **Crits:** 5 %, x1.5 (CRITICAL!). **Stages:** +1 = 1.5x, +2 = 2.0x (cap +-2), at most 2 self-boosts per stay. **Heals:** Tonics and heal moves restore at most 30 % max HP, twice per critter per battle (Tonic refunded when refused).
- **Beam clash:** two beam signatures fired at each other lock; the clash point slides toward the weaker beam for 1.5 s, then only the winner's beam lands (x1.2).
- **Walk cycle:** make-critters.py has a 2-frame "walk" pose; the arena plays <id>_walk.png while a critter travels (idle if it has none). Windup = attack_1.
- Numbers: combat.json "manual", "crit", "stages", "caps", "beam_clash". Tests: tests/manual_test.gd (headless), tests/manual_preview.gd (screenshots).
- Not done from the spec: 8-direction sprites (declined), timer/Sudden Death (declined), Protect scaling (no Protect-style move exists), Mesozoic setting (declined: Kindle Isles stays).
- **VFX pass (from the user's JS VFX-engine example, ported to Godot):** arena_view has an additive-blend child layer (`glow`, CanvasItemMaterial ADD) for beam halos, the beam-clash orb and the brace shield glow; the hex shield flashes and swells when it blocks a hit; Options "Calm camera" (gs.options.calm_camera) cuts shake to 25 % and screen flashes to a third. Already present before: impact frames (`impact`), decals (`scars`), clash-resolved event (`beam_clash_end`). Beam clash push lowered to 0.3 so clashes play their full 1.5 s.
- **User's Godot VFX manager + HUD/fighter scripts (2026-12-12).** `scripts/view/arena_vfx.gd` (ArenaVFX) is the user's VFX manager, renamed and adapted: ArenaView owns it, copies its camera transform onto it, draws its persistent decal SubViewport (craters, scorch, claw gouges) under the critters, and routes shake / impact frames / callouts back to its own systems. Auto beam-clash detection is off (BattleSim decides clashes). Used for: beams (3-pass additive + flare orbs + scorch), brace hex shield (follows the critter, flashes on a blocked hit), crescent slashes, craters on pulses / marks / slams / clash wins, Primal Awakening ribbons on Ascend, weather particles (sun, rain/storm, sandstorm = ash, snow = hail).
  The BattleFighter / MoveData / BattleHUD / TrailingHPBar / MoveCard scripts assume CharacterBody2D fighters; the game keeps its node-free BattleSim (CLAUDE.md, PORTING.md), so their rules were ported instead: trailing white HP drain (0.35 s hold, 0.45 s ease) with HP numbers and green/amber/red at 50/22 %; move cards with cooldown seconds, CLOSE/MID/FAR/SELF, "N LEFT" for capped heals/boosts and LOCKED when a pure boost is used up; Dodge button with cooldown in Manual; E = Guard/Brace; bench HP % / K.O.; ability weather lasts 18 s (combat.json weather_time) then the arena weather returns, with a countdown; stunned or guard-broken critters can't dodge a charm and are x1.5 easier to catch (capture.json stagger_bonus); amber trail on thrown charms; sleep 2.5-5 s; shock stall 20 %. Options: Calm camera, Bloom (WorldEnvironment glow).
  Not taken: the match timer and Sudden Death (user: keep for a future Battle Tower), the Mesozoic type chart (the game has all 18 types), Protect (no Protect-style move exists yet), Speed/260 auto-dodge (the game uses per-type dodge).
- **Overworld from the user's scripts (2026-12-12).** The overworld stays tile-based (Diamond-style grid; NPC scripts, warps and sight lines depend on it), so the CharacterBody2D player / trainer / follower scripts were ported as behaviour: partner critter follows one tile behind (takes the tile the player left, hidden after warps; Options "Partner follows you"), talk to it for a mood line + bubble + hop (low HP, one level from evolving, its species lives on this map, scrapes, type flavour, high bond); E also interacts and advances dialogue; walk cycle 1.45x while running; autosave after trainer wins once control returns (Options "Autosave after trainer battles"). Sandstorm/snow chip checks every type for immunity and does 1/16 max HP per 3 s while an ability's 18 s weather is up (arena weather keeps the flat chip). The 8-direction PMD SpriteCollab sheet builder was not used: those are Pokémon fan sprites (CLAUDE.md) and the user chose mirrored side views.
- **Menus, saves and campfires from the user's scripts (2026-12-12).** Team screen rebuilt as two panes (cards | details with HP/XP bars, type pills, move pills, Set as lead, ▲ ▼, Berry Tonic, evolution items); P opens/closes it on the map, Esc closes. New Box screen (there was none: critters caught with a full team were stuck in the box): team | box grid with search and type filter | details with Add / Swap (team full: click a team slot), Move to Box, Set as lead, Release (asks twice; `keep` critters can't be released; can't leave the team without a critter that can fight). Pause menu "Box (n)", and campfires. Three save slots (slot 1 = the old user://adventure.json), each save keeps a .bak and loading falls back to it; title has Continue (latest slot) + Save Slots (Load / New game here / Delete with a second confirm). Campfires on Routes 2, 5, 6, 7, 8, 10: rest = full heal + respawn point + save, or open the Box. Not used: the procedural 32 px dino sprite generator (every Kindle Isles critter has drawn art) and the scene-tree/autoload wiring (CharacterBody2D overworld, SceneTransition) since the overworld is tile-based.

**Added 2026-12-12 (Battle Tower, Dojo, relics, records).**
- **Strata Tower** (`adventure.gd strata_tower()`, `data/tower.json`, `combat.json match_timer`):
  - every floor is a timed match: 4:00 for up to 3 foes, 6:00 for more;
  - Sudden Death over the last 25%: damage ramps to 4x, the clock turns red, and the music speeds up (`Sfx.music_rush`);
  - at time up, the side with more team HP (field + bench) wins;
  - HP carries over between floors; a briefing before each floor shows the foes;
  - after each win, three reward cards: Revival or Rest, Move Tutor or Training (+2 levels), Amber Keystone (golden for the run);
  - the run count is kept. Story battles stay untimed.
- **Training Dojo** (Extras and the pause menu; `training_dojo()`, `scripts/view/dojo_panel.gd`, `combat.json dojo`):
  - fights with copies of your team, so nothing counts;
  - the dummy can stand still, repeat one move on a 1.4 / 2.2 / 3.5 s interval, or fight back;
  - F5 resets, F6 turns off cooldowns; nobody faints for good;
  - readouts: rolling DPS, combo, and a brace-timing meter (perfect / good / late, too early / too late).
- **Relics** (`items.json`, the `relic` block; `BattleUnit.rel()`):
  - six held items that work in battle: Amber Core, Ember Fang, Storm Prism, Heavy Carapace, Quick Feather, Parry Fossil;
  - Wardens from Bram on give one with the badge; the Trading Post sells them from 3 badges;
  - Team screen "Relic ▸" cycles them; later Wardens' aces hold one.
- **Warden ace phases** (`trainers.json ace_phase`, `BattleSim.ace_phases`): each Warden's last critter shouts a line at about 50-55% HP and gets a stat boost. Later Wardens also change the weather, or start a telegraphed rockfall on your side (`combat.json rockfall`).
- **Career and records:**
  - critters count battles, wins, K.O.s, beam clashes won and perfect braces in `feats`, shown on the Team screen;
  - each species keeps a battle log (`GameState.dex_log`, in the Critterdex tooltip);
  - 11 trophies (`data/trophies.json`) on a new Records screen with a sortable fighters list.
- **Also:**
  - the evolution scene shows HP/Atk gains;
  - music and sound-effect volume sliders and "Start battles in Manual" in Options;
  - wild battles never start without a conscious critter;
  - the eight new sounds are hooked to battle events.
- **Not used:**
  - the chiptune music synth (we have a full soundtrack);
  - the subclassed trainer NPC hooks (our trainers are data-driven);
  - key remapping and gamepad (a separate task).
- **Saved for the next region:** the Primal Eras starters, cutscene, species, moves, zones and Rival Vex are in `NEXT_REGION_PRIMAL_ERAS.json`.
