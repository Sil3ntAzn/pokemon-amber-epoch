# Feature checklist: standard monster-catching game systems

The user asked for "all the mechanics and shops from Pokémon, plus the other features they have that we don't". This is the full list of the genre's standard systems, checked against Critter Clash on 2026-12-11. Everything is built in our own original form, names and art. No gambling (no game corner) because the game is free and family-friendly.

Legend: **[x]** have it, **[~]** partly, **[ ]** missing. Priority: **A** = needed for the Kindle Isles story, **B** = soon after, **C** = postgame / nice to have.

## Core loop
- [x] Starter choice, rival takes the counter type, professor, dex
- [x] Wild encounters (visible critters in tall grass), catching with charms, real-time catch timing
- [x] Trainer battles with line of sight, money rewards
- [x] Levels, XP shared by the party, learnsets, evolution (level, item, Bond, feat, time, weather), cancel evolution, Still Stone
- [x] 18 types, abilities, statuses, stat stages, weather, shinies (1/128)
- [x] Nicknames, party of 6, storage box when the team is full
- [~] Badges: 1 of 8 built. **A** 7 more Wardens with their own arenas and puzzles
- [ ] **A** Elite Four ("Circuit Council") + Champion, Hall of Fame record, credits
- [ ] **A** Victory Road

## Towns and shops
- [~] Healing: a heal spot at Aunt Wren's. **A** A **Critter Clinic** in every town (counter nurse, heal jingle, PC inside)
- [~] Shop: one market stall, stock by badges. **A** A **Trading Post** in every town (charms, medicine, status cures, repel, escape item), plus a **big department store** in Voltspire (TMs, vitamins, held items, decorations)
- [ ] **A** **PC storage**: boxes with names and wallpapers, deposit/withdraw/move, Professor's dex rating on the PC
- [ ] **B** Move Tutor / Move Relearner / Move Deleter NPCs
- [ ] **B** Name Rater (rename critters)
- [ ] **B** Fossil revival at the field station (data done: 5 fossils)
- [ ] **C** Day Care (gives XP while you walk), then Eggs and breeding (inherit moves, hatch by steps)
- [ ] **C** Museum (Sandhollow) with fossil exhibits

## Items (bag pockets: Medicine, Charms, Battle, Berries, TMs, Key)
- [~] Medicine: Berry Tonic, Revive Seed. **A** Potion tiers (3), full heal, status cures (burn, poison, sleep, paralysis, freeze), max revive, energy restore
- [x] Charm tiers incl. the never-fail Sovereign Charm
- [ ] **A** Repel-type item (keeps weaker wild critters away for N steps) and an escape item (warp out of caves)
- [ ] **A** **TMs** ("Technique Tablets"): teach a move; reusable; found and sold
- [ ] **A** Field abilities to get around ("Ride" critters instead of HMs): cut ferns, smash rocks, push boulders, surf, climb, fly between towns
- [ ] **B** Battle items (X Attack-style boosts), held items (type boosters, leftovers-style healing, focus band-style)
- [ ] **B** Vitamins / training items and Rare Candy-style level item
- [ ] **B** Berries that grow in soil patches; berry effects when held
- [ ] **B** Hidden items on the map + an item finder
- [ ] **C** Fishing rods (old, good, super) and water encounters
- [ ] **C** Bicycle-style fast travel item (we have Running Boots)

## World
- [~] Overworld: 6 maps. **A** All 6 islands, routes between them, caves, the Crown
- [ ] **A** Town map / region map, and fly-style travel to visited towns
- [ ] **A** Different encounter types: tall grass, caves, water, fishing, fern-shaking (headbutt-style), rare rustling patches
- [x] Day/night clock and tint; **B** weather on the overworld per island
- [ ] **B** Gym-style puzzles in Warden halls
- [ ] **B** Roaming legendary that flees and moves between routes
- [ ] **C** Safari-style park (throw bait/rocks, limited charms)

## Battle
- [x] Real-time singles and doubles, switching, party picker, trainer calls, styles
- [ ] **A** Trainer AI quality per class, and rematches ("Trainer Pager" calls you for rematches)
- [ ] **B** Natures (small stat +/-) and hidden potential per critter (IVs) and training (EVs) in a simple form
- [ ] **B** Golden forms in battle as a one-per-battle transform (like the video's mega moment)
- [ ] **C** Battle Tower / Endless Tower facility with Battle Points shop

## Social and meta
- [x] Critterdex with categories and entries, cries, seen/caught counts
- [ ] **A** Trainer Card (name, badges, money, dex, play time)
- [ ] **B** In-game NPC trades (trade for a critter with a nickname)
- [ ] **B** Dex completion rewards (e.g. a shiny-odds charm at full dex)
- [ ] **B** Phone/pager contacts (rival, professor, trainers) with calls
- [ ] **C** Contest-style show (pose and performance) in Voltspire
- [ ] **C** Local link trade/battle (two save files on the same PC)

## Suggested build order
1. Clinic + Trading Post + PC boxes + medicine and status items + repel/escape (makes every town work).
2. TMs and Ride critters (needed to gate routes between islands).
3. Region map + fly travel; islands 2-3 with Wardens; Team Talon grunts.
4. Elite Four, Champion, Hall of Fame, Victory Road.
5. The rest by priority.

## Done 2026-12-11 (later)
- Abilities + hidden abilities (combat.json traits, critters.json trait / hidden_trait); unique abilities for starters' hidden and every legend.
- 15 legendaries/mythicals; Zenithar's Ascension (hold Zenith Shard, press M) like a mega evolution, AI legends ascend on their own.
- Special evolutions: trade (Link Cord), held item + level (Obsidian Claw at night, Abyss Lure), weather.
- Battle Tower: **Strata Tower** (data/tower.json), solo draft-and-climb runs; Voltspire desk via script `strata_tower`, Extras until then.
- Battle presentation after PB Ranked: slanted HUD, move cards (keys 1-4 call moves, cooldown refill), party strip, Ascend button, VS card with 3-2-1, big impact glyphs, floor scars, storm clouds, status callouts.
- Fan-game QOL: Tab turbo 1x/2x/3x, F5 quick save, auto-run option, text speed option.
- Still to do from the QOL list: PC boxes anywhere, move relearner/tutor, Nuzlocke/challenge toggles, Hall of Fame, dex habitat tab.
- Leveling like the classic games: four growth rates (cubic formulas), the classic stat formula with perfect IVs (31, no EV grinding), scaled XP (stronger foes pay more, x1.5 from trainers). Each defeated enemy: the critter that knocked it out gets the full share, every other healthy party critter half (progression.json "leveling", "xp_share").
- Capture charms drawn as ammonite-shell pendants, each with its own colour, gem and motif (capture.json charms.*.look, scripts/view/charm_art.gd); they spin when thrown, wobble while tethering, and turn in the bag and shop.
- Catching like the classic games: the charm spins in with a sparkle trail, the critter turns to light and is pulled in, the charm drops and bounces, rocks on each shake with a blinking gem, then clicks shut with a star burst and a "Caught!" card (critter, name, charm). On a break-free the shell splits in two. View only (arena_view.gd catch_fx); the sim still decides.
- Grand arenas for legends and bosses (world/arenas.json epic_*): legends fight in a sanctum matching their type, and the Champion, Council, Team Talon bosses and Strata Tower bosses each get their own hall. Live effects: a turning seal of light under the foe, light shafts, rising motes, a breathing vignette, boss music.
- Catch jingle: a short original 8-bit fanfare; the battle music pauses for it, then the new critter's cry plays (Sfx.jingle).
- Theme songs (tools/make-sounds.py THEMES, all original melodies): every legend and mythical has its own theme matched to its nature (menacing / grand / heroic / graceful 3/4 / eerie / playful / frantic / primeval moods), plus the Champion, Circuit Council, Wardens, Team Talon bosses, Hale and the Strata Tower bosses. The big trainer battles open on a solo piano riff that keeps running under strings and brass. Each theme has an intro that plays once, then its loop (music_x.wav + music_x_loop.wav).
- Overworld critters and tall grass: wild critters roam open ground on routes (encounters.json "roam" / "roam_tiles", max_wild) and walk into you or you into them; tall grass rustles and hides surprise encounters ("grass_chance"). Shiny roamers glitter and play a sparkle sound when they appear nearby, and again when the battle starts.
- Fishing: face water and press interact with a rod (Old / Good / Super Rod, items.json "rod" tier and reaction "window"). Cast, wait, a "!" appears, press in time to hook it. Each map's encounters.json "water" list says what bites, by rod tier and time of day. The fisher at Hearthmoor's pond gives the Old Rod.
- Name yourself and your rival: the overworld asks at the start; Story mode asks right after you pick your partner. {player} and {rival} in dialogue and battle titles use the names.
- Rival battles through the story ({rival}: lost prologue fight, ch2 with the Accord's gold glow, ch5 a fair rematch), plus the existing Vesper fights.
- 2v2 and tag battles: trainers with "doubles" send two critters at once (Twins Pip & Pod on Route 1, Twins Ada & Eli in ch3); a "partner" fights beside you, each side's two against the other's two (Story ch1: you and {rival} against Admins Flint & Marla; ch4 and the finale use allies too).
- From Infinite Fusion (reviewed 2026-12-11): trainer rematches. Talk to a beaten trainer to rematch; their team gains levels (up to your level cap) and evolves each time, with no prize money. We already had its difficulty, randomizer, one-life (Nuzlocke-style) and level-cap options and the turbo key.
- Infinite Fusion ideas not built yet: outfits and hats from a salon/shop, a quest board, Teleport-style fast travel to visited heal points, overworld weather that changes and spreads between routes and affects spawns, Repel making overworld critters flee, beaten trainers who offer trades or gifts instead of a rematch.
- Outfits (from Infinite Fusion's character customisation): dyes that recolour your trainer's clothes on every sprite: overworld, battle intro and showdown art. Skin and hair stay. Bought from the tailor at Stitch & Fossil in Hearthmoor, worn from Wardrobe in the menu (data/outfits.json, Data.set_outfit).
- Fast travel (Infinite Fusion's Teleport idea): Granny gives the Skyreed Whistle at your first heal with her. Blow it outdoors from the menu and a glider flies you to any heal spot you've visited (gs.travel_points).
- Quests: a Quest log in the menu (world/quests.json). Scripts use "quest" to move a quest on, and "if" with "quest"+"step" or "forms"+"min" to check it. New script commands: money, give_critter (id, level, shiny), hide_self; objects can carry a "hide_flag".
- Ambrix, the critter of seventeen forms: a Normal-type feathered hatchling with an amber crest that evolves into any other type. Items: Ember Core (Fire), Tide Pearl (Water), Verdant Seed (Grass), Storm Shard (Electric), Frost Crystal (Ice), Wyrm Scale (Dragon), Moon Petal (Fairy), Dusk Lantern (Ghost). Actions in battle: 30 dodges (Flying), 30 clashes won (Fighting), 30 guards (Steel), 30 super-effective hits (Psychic). Night and deep trust (Dark). Levelling up while holding a Venom Sac (Poison), Silk Cocoon (Bug), Fossil Chip (Rock) or Clay Idol (Ground). Data from tools/add-ambrix.py.
- Side quest "The Amber Egg": Dr. Ines in Hearthmoor lost an amber egg on Route 1. Return it and it hatches into your Ambrix. Her missions reward registered forms: 3 (the four hold items and a second Ambrix), 6 (stones and $3000), 10 (a third Ambrix and more stones), and all 17: a shiny golden-violet Ambrix. Wild Ambrix are rare in Route 1's tall grass.
- Shiny colour schemes (data/shiny.json): shinies are repainted with a designed palette (dark-mid-light ramp for the main colour, plus an accent for crests, flames and markings), not hue-shifted. Each type picks from three flattering contrasts (a Fire critter goes Frostfire, Moonlit or Abyss); a critter can name its own with shiny_palette.scheme. Legends get a brighter highlight, and mostly-grey critters are tinted harder so their shiny still stands out.
- House art style (2026-12-12): every critter is being redrawn with one shared style prompt (tools/make-critters.py BASE: chunky rounded shapes, big bright eyes, thick black outline, flat two-tone cel shading), at about 1.5x the old pixel size. The old art is backed up in tools/raw/backup_art_2026-12-12. Run with tools/redraw-all.py (one copy only, resumable: finished critters get a marker in tools/raw/redraw_done/); progress in tools/raw/redraw.log; afterwards run tools/finish-redraw.bat.
- Readable critters: overworld critters are drawn near player height (22-48 px by species size), and Adventure battles draw critters 1.5x bigger (effects.json unit_anim adventure_size_mult / size_spread; Story mode keeps size_mult for its 6v6 boards). The caught card fits any sprite size.
- Checks: tests/features_test.gd (quests, Ambrix evolutions, rematch scaling, tag battles, outfits, save round trip, story names) and tools/check-data.py (every cross-reference in the JSON).
- Arena size like PB Ranked: the Story/Circuit field is 15% bigger (combat.json arena 920x506, same screen area). The camera stays on the whole arena; critters are about a ninth of the screen tall. Battles are 1v1/2v2, so there's open floor to dodge in. Hitboxes don't depend on sprite size, so big legends aren't easier to hit and don't reach further.
- Knockout impact frame (effects.json impact_frame): the battle freezes for 0.4 s on a white screen with black speed lines and black silhouettes of both critters, then the camera punches in on the fallen one (camera ko_zoom) and eases back. Camera settings in effects.json "camera" (set max_zoom above 1 for a follow camera).
- Balance: Juno eased (one less golden critter, bonus [1,1]) after the field change.
- Shrinking field for special battles (combat.json shrink_field; BattleSim.enable_shrink/field_rect): at 30% of the time limit the playable box starts closing to 45% of the field over the next 30%, pushing critters together. A "THE FIELD IS CLOSING IN!" banner shows, the outside goes dark and the edge pulses red. On for every Strata Tower floor, Champion and Circuit Council battles, any trainer with "shrink": true, and Story encounters with "shrink": true (vesper_final, hale).
- Dialogue pass (2026-12-12):
  - Rewrote lines that echoed the Pokémon games too closely (the Professor's welcome and send-off, the rival's "smell you later", "our eyes met").
  - Townsfolk change their lines as you progress (villager, lass, schoolkid, ferry hand: before your starter, after it, after the Sprout Badge).
  - New NPCs: Schoolkid (Trainer Call tips) and Ferry Hand (why the boat isn't running) in Hearthmoor; Hiker (type tips, then a shiny rumour) and Ranger (roaming vs hidden critters) on Route 1.
  - Named speakers instead of "Villager": Granny Tilde, Fisher Nell, Twins Pip & Pod, Twins Ada & Eli.
  - Fixed facts: the Adventure tutorial said "F = Focus" (no such call there); Ezra's line about a south dock that doesn't exist; Dr. Ines repeating her full intro.
  - tools/check-data.py now also flags silent NPCs, unknown placeholders and scenes named in code that don't exist.
- Overworld sprites with matching outfits: tools/make-cast.py turn draws front, side and back in ONE turnaround image and splits it, so clothes match in every view (old views backed up in tools/raw/old_art/world_views). tests/map_ascii.gd prints a map's free tiles for placing NPCs.
- Battle gaits (2026-12-12): each species moves in its own way (critters.json gait, effects.json gaits). Fliers hover high above their shadow with a wingbeat and lean into the move; floaters (ghosts, psychics, spirits) bob in the air; serpents and swimmers ripple instead of bouncing; giants stomp slowly with a squash on each footfall; the rest walk, and small critters hop. Preview: tests/gait_preview.gd, docs/art_tests/battle_gaits.gif.
