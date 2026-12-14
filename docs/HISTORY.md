# Critter Clash Godot port: status (2026-12-06)

Project: F:\CritterClash (Godot 4.7.2). Source HTML copied to reference/.

Done and verified:
- Engine: Godot. Battle core is pure logic in game/scripts/core (battle_sim.gd emits events; the view only reads them).
- Battle: real-time move, strafe, dodge (sidestep with i-frames), guard (shield, meter, guard break), clash (melee and projectile), hit-stop, signature moves with energy, 7 statuses, stat stages, weather per arena, traits, plus the original card abilities.
- All tuning lives in data/critters.json, combat.json and effects.json. The animation manifest is at art/critters/manifest.json. PORTING.md and docs/ART_AND_MECHANICS.md are written.
- Art (MiniMax H3 in ComfyUI): 41 base sprites, 6 arenas (some still rendering), 8 trainers (queued). Pose frames: idle2, attack x3, hit, dodge, guard, faint. The 8 demo critters are partly done; the other 33 are queued (~4-5 h).
- Sounds: 51 synthesized WAVs plus 2 chiptune loops (tools/make-sounds.py).
- Full game UI: title with disclaimer, shop with drag-and-drop, leaderboard, rounds vs 7 bots. Tested with tests/flow.gd (8 rounds) and tests/sim_test.gd.
- tools/release.ps1 -> build/CritterClash.exe + dist/CritterClash-Setup-2.0.0.exe. Silent install, launch and uninstall all tested. It reuses the HTML installer's AppId, so it upgrades that version in place.

Notes:
- The source has 39 catchable critters plus 2 tokens (not 40).
- Card keyword "Guard" (enemies target it first) was renamed "Taunt" so it doesn't clash with the new Guard stance.
- Balance: stats, abilities and shop numbers are unchanged, but signature moves, guard and statuses change battle outcomes.
- Not done: true parallax layers (arenas are a single painted backdrop plus ambient particles and a vignette). No GitHub actions yet; those need the user's OK on the repo name and visibility.
- To do once the frame jobs finish: re-run tools/release.ps1 -Version 2.0.0 so the exe includes all the art.

## Story mode (added later the same day)
- Title: Story / Circuit Exhibition / Battle demo. Data in game/story/ (chapters, encounters, dialogue, characters). Logic in scripts/core/story.gd. Saves to user://story_save.json after every step.
- All 7 chapters (Prologue to Finale) are playable. Each Primal rule is implemented in BattleSim.apply_encounter: survive, protect, hazard, duo, all_alive, aurelith phases.
- Primals are tier 7, story-only, one per team and never tripled. Their traits set the weather. Elder Bough and Echo are in the data and art, but their postgame unlocks are not implemented.
- Balance: tests/story_test.gd gives win rates per encounter. With a Primal in the slot of a tier-6 golden, a Circuit team wins 16-60%, so Primals don't overpower Circuit.
- Godot exits with code 139 (a crash at shutdown) after headless tests that use static vars. All output is written first; it is harmless.

## Adventure pivot (built later the same day): dist/CritterClash-Setup-3.0.0.exe
- The main game is now the critter-catching Adventure (scenes/adventure.tscn). Extras: Circuit Exhibition, Battle demo, Shiny dex. The shop-based Story mode is retired; its chapter, encounter and dialogue data is kept for the island chapters.
- First playable slice: the full 14-step opening through the Ezra badge and Rowan's reveal. Hearthmoor, Route 1, the farmhouse (2 floors), barn lab and cottage. It runs end to end in tests/adventure_flow.gd.
- 18 types (data/types.json). Starter lines with the flipped final triangle (each counter wins 75-90% in headless 1v1). Evolution families are in STORY.md 4c. Shinies via a per-critter palette in JSON (1/128, Primals 1/20).
- Real-time catching, Trainer Calls, Hold Back, fleeing, bench reinforcement, XP/levels/Bond/feats, an evolution scene. Numbers live in data/capture.json and items.json.
- docs/ROADMAP.md lists every requested feature (fusion, minigames, rematches, quests, dynamic weather...) in the agreed build order.
- Art still generating: NPC sprites, route and Warden backdrops, pose frames for the starter lines. Rebuild the installer when it finishes.

## 3.1.0 (dist/CritterClash-Setup-3.1.0.exe): singles, styles, on-location battles
- Singles 1v1 by default (doubles via "doubles": true on a trainer), party of 6, send-in and recall animations. XP shares in data/progression.json (KO 1.0, fought 0.75, party 0.5).
- 5 battle styles (keys 1-5, combat.json styles), with a preferred style per critter and Warden style points. Headless balance: 33-52% vs Balanced.
- Battles render on the actual overworld map (small rooms clamp the arena to the floor) with the HUD layout from the video spec, banners, beams, persistent scars and status overlays. Spec and animation standard are in docs/ART_AND_MECHANICS.md.
- The full slice plays end to end in tests/adventure_flow.gd, earning the Sprout Badge.
- Not done: destructible props, boulder obstacles, 4-direction walk frames, trainer pose frames (in ROADMAP). The starter-line pose frames are still generating; rebuild after.

## 3.2.0: party picker
- Faint replacement and voluntary switching use one HUD-style picker with STRONG/EVEN/WEAK matchup tags. The battle slows to near-freeze after a faint and to 20% during a voluntary switch.
- Opponent reveal plus a free switch window, a landing guard, a 6 s cooldown, Rooted blocks switching, and stats reset while HP and status are kept. AI picks replacements type-aware and switches mid-fight (switch_iq). Documented in ART_AND_MECHANICS.md.
- Starter-line pose frames are done (100 frames). art/critters/manifest.json is fixed (it was never written before). Frames for the other critters resumed in the background (tools/raw/frames-rest2-log.txt).
