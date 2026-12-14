# Critter Clash — Regions

The Kindle Isles are the first region. After the finale, the Resonance Foundation learns that the Molt is not only a Kindle Isles event: every region in the world has its own Primals, and the eclipse that brought Nyxaurel down was seen everywhere at once. Each new region is a full adventure, with its own islands or areas, its own critters, its own Wardens and its own legendaries.

All names, creatures and lore here are original.

---

## How regions work in the game

- **One region = one adventure.** 6 areas, 6 Wardens and badges, a regional villain group or crisis, a trio of legendaries and a mythical.
- **Own critters.** Each region has its own roster of evolving critter families, plus **regional variants**: Kindle Isles critters that adapted to the new climate, with a new look, a new second type and changed moves.
- **Types.** The game uses the standard 18 types (Normal, Fire, Water, Grass, Electric, Ice, Fighting, Poison, Ground, Flying, Psychic, Bug, Rock, Ghost, Dragon, Dark, Steel, Fairy) with the usual 2×, ½× and 0× chart from the start. Each region features one type most heavily.
- **Travel.** After a region's finale you can sail or fly between unlocked regions. Your box is shared, and level caps reset to each region's badges.
- **Data.** Each region gets its own folder: `regions/<id>/critters.json`, `encounters.json`, `chapters.json`, `dialogue/`. The engine loads whichever regions are installed, so new regions can be added later as free updates.

### Evolution
Kindle Isles critters keep their current forms. New regions introduce **evolution families**: a critter evolves at a set level or with a regional item. Golden form (max Bond plus a Resonance Shard) still works on any final form.

### Featured type per region
| Featured type | Region | Weather it brings |
|---|---|---|
| Ice | Frostmere Reach | Snow |
| Steel | Gearhaven Expanse | Smog |
| Flying | Skyreach Spires | Gale |
| Fairy | Sunveil Delta | Glare |

---

## Region 2 — Frostmere Reach

**Theme:** frozen fjords, a glacier capital carved into ice, aurora-lit tundra, fishing villages on stilts, an ice-locked shipwreck graveyard.
**Crisis:** the aurora has stopped moving and the sea is freezing solid in summer. A group called the **Stillwater Order** believes stopping time (keeping everything frozen) will prevent the next Molt.
**Weather:** Snow (new: boosts Ice, slowly chips non-Ice critters, reduces projectile speed).

**Critter families**
| Family | Types | Concept |
|---|---|---|
| Frostpip → Glacieron → Bergmaul | Ice | Round snow chick that grows into a huge walrus-bear with iceberg shoulders. Starter option. |
| Rimecub → Rimefang | Ice / Dragon | Pale wolf pup with crystal fur that becomes a lean frost dragon-wolf. |
| Driftkit → Floelynx | Water / Ice | Seal-cat that slides on its belly, becomes a sleek lynx that surfs ice floes. |
| Auriss → Aurorine | Psychic / Ice | Small jellyfish of light that becomes a floating ribbon creature shimmering like the aurora. |
| Snowmuff → Sledrunner | Ice | Fluffy dog that pulls sleds, gains antler-like ice crests. |
| Lanterfish → Gloomgulper | Water / Ghost | Deep-sea lure fish that becomes a shipwreck-dwelling ghost angler. |

**Regional variants**
- **Frostmere Cinderkit** (Fire / Ice): blue cold-flame fox; its fire is freezing.
- **Frostmere Puddlefin** (Water / Ice): grows ice-crystal fins and a frosted shell.
- **Frostmere Pebblit** (Rock / Ice): a pebble wrapped in permafrost, slides instead of rolls.
- **Frostmere Wisplet** (Ghost / Ice): a small snow-spirit with a scarf of frost.

**Legendaries: the Still Trio**
- **Halvorne** (Ice / Psychic): a colossal owl of glacier ice whose eyes reflect frozen moments; can pause projectiles mid-air.
- **Skarnmaw** (Ice / Water): a leviathan sleeping under the frozen sea; cracks the ice in lines across the arena.
- **Velkyr** (Ice / Flying): a long-necked swan-dragon that pulls the aurora across the sky with its tail feathers.
**Mythical:** **Wintermote** (Ice / Fairy): a tiny snowflake-shaped spirit said to be the first snowflake ever to fall; appears only during a midnight aurora.

---

## Region 3 — Gearhaven Expanse

**Theme:** a vast canyon country of brass cities, rail bridges, clockwork mines, junkyards and a city built on the back of a sleeping giant.
**Crisis:** the cities' great engines run on Resonance taken from critters. The **Brassworks Guild** wants to build a mechanical Primal.
**Weather:** Smog (new: lowers dodge chance for everyone, boosts Steel and Poison-style status effects).

**Critter families**
| Family | Types | Concept |
|---|---|---|
| Boltnib → Cogrider → Gearhorn | Steel / Electric | Beetle with a bolt-shaped horn that becomes a rhino-beetle with a turning gear on its back. Starter option. |
| Rivetail → Rivetrake | Steel | A lizard whose scales are rivets; becomes a rail-climbing iron drake. |
| Smogmole → Furnacemole | Fire / Steel | A soot-covered mole that grows a chimney back that vents flame. |
| Scrapkit → Junkjaw | Steel / Ghost | A haunted tin-can creature that grows into a scrap-heap jaw beast. |
| Tickwing → Chronomoth | Steel / Psychic | A moth with clock-face wings; evolves and can briefly slow time around it. |
| Pistonpup → Steamhound | Steel / Water | A dog with pistons for legs that becomes a steam-venting hound. |

**Regional variants**
- **Gearhaven Sparkit** (Electric / Steel): a copper-plated mouse with a coiled wire tail.
- **Gearhaven Rockram** (Rock / Steel): ram with riveted iron horns.
- **Gearhaven Mossback** (Grass / Steel): rust-covered lizard with moss growing through its plating.

**Legendaries: the Engine Trio**
- **Ferroclast** (Steel / Rock): the sleeping giant the capital is built on; its spine is a mountain range of gears.
- **Voltrevenant** (Steel / Electric): a phantom locomotive of lightning that rides on rails it creates as it moves.
- **Cindraeon** (Steel / Fire): a forge-dragon with a furnace heart, believed to have smelted the first metal.
**Mythical:** **Tinkerling** (Steel / Fairy): a tiny clockwork fairy that repairs anything it touches; when it appears, broken things nearby start working again.

---

## Region 4 — Skyreach Spires

**Theme:** floating islands above an endless sea of clouds, connected by wind bridges and airships. Monasteries on stone spires, cloud forests, a wind-tunnel canyon.
**Crisis:** the islands are slowly sinking into the clouds. The **Gale Tribunal** plans to cut the lower islands loose to save the high ones.
**Weather:** Gale (new: pushes everyone in one direction, boosts Flying, curves projectiles).

**Critter families**
| Family | Types | Concept |
|---|---|---|
| Puffwing → Cirrowl → Tempestrix | Flying | A cloud-puff chick that becomes a storm-eagle with feather blades. Starter option. |
| Gustling → Galeshrew | Flying / Grass | A dandelion-seed shrew that drifts on the wind and becomes a spinning seed-whirl. |
| Kitehop → Kitescale | Flying / Dragon | A frog with kite-like skin flaps that grows into a gliding dragon. |
| Mistmonk → Zephysage | Flying / Psychic | A small meditating monkey that becomes a floating monk surrounded by air currents. |
| Cumulamb → Thunderram | Flying / Electric | A cloud-wool lamb that becomes a ram of thunderheads. |
| Featherfright | Flying / Ghost | A haunted scarecrow made of lost feathers (single stage, rare). |

**Regional variants**
- **Skyreach Stormhawk** (Electric / Flying): faster, with longer cloud-tipped wings.
- **Skyreach Gloomoth** (Ghost / Flying): pale, with sail-like wings that ride updrafts.
- **Skyreach Drakeling** (Dragon / Flying): gains small wings and floats instead of walking.

**Legendaries: the Sky Trio**
- **Aerothane** (Flying / Dragon): a vast four-winged dragon whose wingbeats keep the islands aloft.
- **Nimbara** (Flying / Water): a whale made of rain clouds, swimming through the cloud sea.
- **Corvanyx** (Flying / Ghost): a raven-shaped storm of black feathers that carries lost souls to the sky.
**Mythical:** **Wisplume** (Flying / Fairy): a tiny glowing feather that drifts across regions; legends say whoever catches it can fly.

---

## Region 5 — Sunveil Delta

**Theme:** a river delta of jungle, golden temples, flooded ruins, floating markets and a desert at the river's source. Bright and lush.
**Crisis:** the sun temples are draining the river's light, and the delta is fading into permanent dusk. The **Solar Choir** is pulling all the light into one temple to wake a sun god.
**Weather:** Glare (new: boosts Fairy, lowers accuracy of non-Fairy critters' projectiles at long range).

**Critter families**
| Family | Types | Concept |
|---|---|---|
| Glimmerkit → Sunlynx → Solarion | Fairy / Fire | A cat with a glowing mane that becomes a radiant lion. Starter option. |
| Lotuspup → Lotuspaw | Grass / Fairy | A dog whose ears are lotus petals, becomes a guardian with a blooming mane. |
| Mirrorshell → Prismacrab | Water / Fairy | A crab with a mirror shell that reflects beams back. |
| Templeimp → Idolith | Rock / Fairy | A carved temple statue come to life; evolves into a giant idol. |
| Vinesnake → Canopyre | Grass / Dragon | A vine snake that grows into a canopy-dwelling jungle dragon. |
| Duskbat → Eclipsewing | Ghost / Fairy | A bat that glows at dusk; its final form has wings like a solar eclipse. |

**Regional variants**
- **Sunveil Sproutling** (Grass / Fairy): a glowing sprout with petals that soak up sunlight.
- **Sunveil Psypup** (Psychic / Fairy): a temple dog with gold markings and a third-eye gem.
- **Sunveil Thornbeast** (Grass / Fairy): its spines glow, and its toxins make enemies glare-blind.

**Legendaries: the Sun Trio**
- **Solkarra** (Fairy / Fire): a sun-phoenix whose feathers are temple gold.
- **Umbratheon** (Fairy / Ghost): the sun's shadow-twin, a jackal with a corona of black light.
- **Riverlith** (Fairy / Water): a giant crocodile whose back is the delta's oldest temple.
**Mythical:** **Daybreak** (Fairy / Psychic): a small sun-cub said to rise with the first dawn of every year.

---

## Cross-region mythicals

- **Nyxaurel, the Eclipse Wyrm** (Dragon / Electric): appears in every region during its eclipse event, with a slightly different aura each time.
- **Prismora** (all types): a final mythical that only appears once every region's legendaries have been calmed. A prism-bodied serpent that changes type every 10 s in battle.

---

## Shinies, goldens and variants

- Every new critter, regional variant, legendary and mythical gets a hand-picked shiny palette (see the shiny rules sent for the Kindle Isles).
- Regional variants can also be shiny and golden.

## Build order
1. Finish the Kindle Isles adventure first (it's the base everything else uses).
2. Add Frostmere Reach as the first new region, which brings in evolution, Ice type and Snow weather.
3. Then Gearhaven, Skyreach and Sunveil, one at a time, as free updates.
