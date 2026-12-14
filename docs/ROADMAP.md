# Critter Clash: roadmap

Critter Clash is a free, non-commercial fan project inspired by monster-battling games. It is not affiliated with or endorsed by Nintendo, Game Freak, Creatures Inc. or The Pokémon Company.

Build order, as requested: (1) the first playable slice, (2) finish and polish the Kindle Isles story, (3) the feature ideas below, (4) new regions (docs/REGIONS.md). Ideas taken from other fan games are inspiration only: no code, data, sprites, names or text are copied.

## 1. First playable slice (built)
- Title (New Game / Continue / Options / Extras) and the 14-step classic opening: the professor in the void, character creation, rival naming, shrink-and-fade, waking in the loft, the "don't go in the grass!" stop, the starter choice with a nickname, the rival taking the counter starter, the guided rival battle, the parcel errand, the Critterdex and charms, the catching tutorial, Aunt Wren's bag and boots, Route 1, the Warden Ezra badge, and Rowan's forced-golden reveal.
- Overworld: Hearthmoor, Route 1, the farmhouse (2 floors), the barn lab and a cottage. Grid movement, running with the boots, NPCs, route trainers with line of sight, roaming wild critters in tall grass, signs, warps, a day/night clock and tint.
- Real-time singles battles (doubles supported) on dedicated arena screens matching the location (was: on the actual map): send-in and recall animations, party of 6 with switching, 5 battle styles (keys 1–5), Trainer Calls, Hold Back, real-time catching, fleeing, and XP shares (knockout 100%, fought 75%, party 50%).
- Levels, XP, learnsets, Bond, battle-feat counters, evolution by level, item, Bond, feat, time or weather, an evolution scene that can be cancelled, and the Still Stone.
- 18 types, starter lines with the flipped final triangle (headless-tested), shiny palettes (1/128; Primals 1/20) and the Shiny dex, autosave at key points, a market stall that sells charms and tonics, and whiteout back to Aunt Wren's.

## 2. Kindle Isles story and polish (next)

### Overhaul requested 2026-12-11 (target: the "PB Ranked" tournament video; notes in `docs/REFERENCE_POKE2DARENA.md`)
- [x] Battles on dedicated arena screens that match where the fight starts (tall grass, route path, town square, barn lab, farmhouse room, Warden ring). `world/arenas.json` + each map's `battle_bg` keyed by tile name.
- [x] Video-style effects: move-name banner under each side's HUD, big pop-in damage numbers, ring bursts on hit. Existing: SUPER EFFECTIVE, FAINTED banner, CLASH, trainer speech bubbles, charm throw on send-in.
- [x] Sprites drawn at each species' size (`critters.json` "size": 0.5 tiny to 1.5 giants).
- [x] Charm tiers: Tether, Keen (x1.5), Gilded (x2), specialist charms, Crown (x3, found), and the one Sovereign Charm (never fails). Shop stock grows with badges.
- [x] Dex category + entry for every critter (`tools/data/dex.json` -> critters.json), shown in the Critterdex and on catch.
- [x] A cry per critter (`tools/make-cries.py`, by type, size and a per-species seed), on send-in, catch and (low) faint.
- [x] Fossils: Spirolith -> Abyssmaw, Talonyx -> Raptoryx, and the legendary fossil Aeonyx (from the Amber Heart). Data + dex + cries done; **art, finding the fossils and the barn lab revival are still to do.**
- [ ] Arena art regenerated in the video's look (in progress), then the other islands' arenas.
- [ ] **Critter sprite overhaul** to the video's style: small chibi top-down 3/4 sprites with directional sheets (down, down-side, side, up-side, up; mirrored for the left), per-frame durations, walk/idle/attack/hurt/faint. Pilot on the 3 starters first, get the user's OK, then all 62 (about 1 min of GPU per frame).
- [ ] Overworld restyle to a typical monster-catching game look (same palette and pixel scale as the new critters).
- Battle presentation, still to do: destructible props (desks tip over, papers and debris fly, screens crack), rock-move boulders that stay as obstacles, Warden halls and Primal lairs as their own top-down maps, trainer command, throw and victory poses.
- Full animation sets from the art pipeline: 4-direction walk cycles for critters (the lead critter follows you on the overworld), clash, victory and happy poses, a 6–8 frame signature per critter, and walk cycles for trainers and NPCs.
- Doubles content (trainer pairs, tag battles with Rowan), a PC box at healers, and a pre-battle "who leads" picker.
- Chapters 1–5 and the Finale as overworld islands. The story, dialogue, encounters and Primal boss rules already exist in `game/story/` and the sim.
- Catching Primals after their calm phase (3 tether hits). The Nyxaurel postgame (Primal Trials, then an eclipse at the Crown).
- Pre-battle formation screen (choose 3 starters and their positions). Switch by choice instead of automatically.
- Full animation sets for every critter (pose frames are generating), a 4-frame idle, and evolved-form art for every family (`critters.json` → `evolutions`).
- Dynamic overworld weather: an hourly update that can spread, move, strengthen or end. It changes the wild encounter tables and carries into battle.
- Trainer rematches with a life of their own: they level up, drift toward a favorite type, call with small events (a new catch, a trade, a double-battle partner), and have a friendship level.
- Quest log: side quests with icons and rewards, multi-step legendary quests (Elder Bough, Echo), night-sky quests, and step-counter evolutions.
- An optional rare second shiny palette per species. A better region map. Footprints in sand and snow.
- Optional new-game modes: difficulty (trainer AI and levels), randomizer, one-life challenge.
- Location-themed UI (dialogue and message box styles per area: cave, city, field, Warden hall).
- Battle backdrops per terrain × time of day (field, forest, beach, cave, dark cave, ice cave, desert, city, bridge) in day, evening and night versions, plus one per Warden and per Primal lair.

## 3. After the story
- **Fusion (Resonant Splice):** a story unlock around Chapter 3. Fuse two critters: the head gives the face, first type and move preference; the body gives the silhouette, second type and stats. Unfuse with an item. Shiny if either parent was shiny. Sprites: an auto-generated head-on-body composite (each sprite stored as head and body layers with an anchor), hand-picked ComfyUI fusions for popular pairs, and a `custom_sprites/` folder (`head.body.png`) that overrides them.
- Minigames: a critter card duel, a mining dig in Ember Canyon (items and Resonance Shards), sliding tile puzzles in the Desert Palace, a prize-corner lottery. No real-money anything; no slot machines.
- Special formats: a catch-only safari zone, a timed catch contest, and a postgame Battle Tower with rule sets and rental teams.
- Player outfits (layered hats, hair and clothes), trainer-card backgrounds, decoratable secret bases.
- Hidden-trait routes and a late-game item for two traits. Move tutors, including fusion moves. Offline wonder trade with an NPC pool. Silhouette quizzes.

## 4. New regions
See docs/REGIONS.md. Engine hooks are ready: `world/world.json` lists regions and their data folders, types and weather come from data, critters carry `evolutions` and can carry regional variants (planned field: `variant_of`), and the box is shared across regions.
