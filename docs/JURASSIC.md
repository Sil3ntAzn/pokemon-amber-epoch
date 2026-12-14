# Kindle Isles rework: a Jurassic jungle archipelago (2026-12-11)

The user asked to rebuild the **whole region** around dinosaurs, the jungle and the Jurassic era, with a Team-Rocket-style villain team hunting **3 legendary fossils**. This file is the design; `STORY.md` keeps the plot and is being updated to match. Everything stays original (names, designs, text).

## The idea
The Kindle Isles are a ring of volcanic islands where the Jurassic never ended. Giant ferns, cycads and monkey-puzzle conifers; steaming rivers; amber seeping from the trees; fossil cliffs; and critters that are mostly prehistoric: hatchling theropods, armoured grazers, pterosaurs, sea reptiles, giant insects and small early mammals. People live in stilt villages, ranches and canopy towns alongside them.

Story spine stays: newcomer + Professor Von Valencius + rival Rowan + six Wardens + six Primals + the Gilded Accord + Aurelith at the summit. What changes is the setting of every place, the critter roster and the villain team.

## Places (same ids in code, new look)
| # | Place (id kept) | New setting | Arena look |
|---|---|---|---|
| 1 | Hearthmoor | Stilt village on a black-sand beach at the jungle's edge. Aunt Wren runs a **dino ranch** for gentle grazers. The barn lab is a **field station** in an old ranch barn under giant ferns. | Fern Ring: packed red earth ring framed by tree ferns and wooden totems |
| R1 | Route 1 | **Fern Trail**: jungle path through tall fern "grass", cycads, fallen logs, a river ford | fern clearing, jungle path |
| 2 | Ember Canyon | Volcanic canyon, lava rivers, fossil-rich cliffs (Spiral Fossil) | basalt floor, lava edges |
| 3 | Lanternmire | Primeval mangrove swamp of giant dragonflies and glowing fungi; lantern festival | mud and roots, fog |
| 4 | Voltspire | **Canopy city** in giant storm-struck conifers, turbines on the treetops | wooden platform in the canopy |
| 5 | Sandhollow | Fossil **badlands** and a buried palace; dig sites everywhere (Talon Fossil) | striped sandstone dig pit |
| 6 | Rimeholt | Cold highland rainforest under a glacier, ruins of the first Circuit | ice-cracked stone, frozen ferns |
| Finale | The Crown | Summit volcano above the ring | |

## Villain team: Team Talon
- **Who:** the Gilded Accord's secret field force. Black jumpsuits with amber-orange claw-mark sashes, goggles, and a talon emblem (three amber claw slashes). Their motto, shouted before every battle: "Dig deep, strike first, take it all!"
- **Goal:** find and revive the **three legendary fossils**. Director Hale believes that whoever revives all three can use their combined Resonance to force-bond Aurelith and command the Primals.
- **Ranks:** Grunts (route and dig-site trainers, forced-golden critters, Fuse Engine wristbands); two **Admins** who are a bumbling recurring duo, **Flint and Marla**, with a talking pet critter (Pteryl) that comments on their plans and always ends up blasting off on a pterosaur's back; **Director Solenne Hale** at the top.
- **Beats:** Ch1 grunts dig illegally in Ember Canyon and get the first legendary fossil site; Ch2 they steal lanterns to light the swamp ruins; Ch3 they take over the canopy city's turbines to power a Fuse Engine; Ch4 they break into the buried palace and take the **Amber Heart**; Ch5 they drill the glacier; Finale: Hale revives the fossils at the summit. You recover all three by the end.
- **Battles:** grunts use the classic "Team Talon wants your critters!" ambush on routes; Flint and Marla fight as a **double battle**; hideouts are dig sites with traps and conveyor belts.

## The three legendary fossils
| Fossil item | Legendary | Types | Where | Look |
|---|---|---|---|---|
| Amber Heart | **Aeonyx**, the Amber Ancient | Rock / Dragon | Sandhollow palace vault | fossil-bone dragon in glowing amber |
| Glacier Skull | **Cryodon**, the Frozen Tyrant | Ice / Rock | Rimeholt glacier | huge tyrant-lizard skull and frame of blue ice, frost breath, fossil ribs showing through glacial armour |
| Storm Wing | **Voltaptera**, the Thunder Sail | Electric / Rock | Voltspire canopy, in a lightning-struck tree | giant fossil pterosaur with stone wing bones and sails of crackling lightning |
- Each can be revived at the field station once recovered (after the finale for the last one). One legendary per team.
- Regular fossils: **Spiral Fossil** (Spirolith -> Abyssmaw, Ember Canyon cliffs) and **Talon Fossil** (Talonyx -> Raptoryx, Sandhollow).

## Roster changes
- **Starters become hatchlings:** Cinderkit (fire tyrant hatchling) -> Pyrevix (lean fire raptor) -> Vulpheron (sun-storm tyrant, Fire/Electric); Puddlefin (baby plesiosaur) -> Tidalisk -> Maristelle (ice plesiosaur); Sproutling (leaf-backed sauropod hatchling) -> Thornpup (thorn-plated stegosaur) -> Verdalune (moon-bloom long-neck, Grass/Rock). Ids stay; names that no longer fit were changed in data.
- Re-themed to dinosaurs: Rockram (dome-headed bonker), Thunderox (three-horned electric grazer), Stormhawk (storm pterosaur), Leviawave (giant ichthyosaur), Titanshell (already a long-neck), Drakeling (croc-dragon, kept), Mossback (moss-armoured ankylosaur).
- New dino lines: **Fernling -> Fernodon** (Grass), **Pteryl -> Pterion** (Flying), **Raptling -> Velocirend** (Dark/Fighting), **Ambersting** (Bug/Rock giant dragonfly).
- Small mammals (Sparkit, Voltmouse, Cinderpup...) stay as the islands' early mammals; ghosts and psychics stay as the islands' spirits.

## Art order
1. New jungle arenas (prompts in `tools/make-world.py`).
2. Critter sprite overhaul in the video's style, starting with the 3 starter hatchlings as a pilot.
3. Overworld tiles and buildings rethemed (jungle, stilts, ranch, ferns).

---

# Update: the whole Phanerozoic Eon (2026-12-11)
The user widened the theme from the Jurassic to the **Phanerozoic Eon** (Cambrian to the ice ages). Each island is one slice of deep time, and the starters are the most iconic prehistoric animals.

## Islands by era
| Island | Era / period | Look | Typical critters |
|---|---|---|---|
| Hearthmoor + Fern Trail | Jurassic | fern jungle, ranches | sauropods, small theropods, early mammals, pterosaurs |
| Ember Canyon | Late Cretaceous | volcanoes, ash plains | tyrannosaurs, horned and duck-billed dinosaurs, ankylosaurs |
| Lanternmire | Carboniferous | coal swamp, giant horsetails | giant dragonflies, millipedes, early amphibians, scorpions |
| Voltspire | Cenozoic (Paleogene) | canopy forest city | terror birds, early horses, giant snakes, primates |
| Sandhollow | Permian | red desert, fossil badlands | sail-backed synapsids, gorgonopsids, early reptiles |
| Rimeholt | Pleistocene ice age | glacier, tundra | mammoths, sabre-tooth cats, woolly rhinos, cave bears, giant sloths |
| Seas between islands | Cambrian to Cretaceous | reefs, trenches | trilobites, anomalocarids, ammonites, sea scorpions, armoured fish, plesiosaurs, mosasaurs, megalodon |
| The Crown | Cretaceous end (the asteroid) | summit volcano under a glowing sky | the legendary fossils |

## Starters (final)
| Line | Icon | Types | Counter |
|---|---|---|---|
| Rexlet -> Blazejaw -> Tyrannoblaze | Tyrannosaurus | Fire -> Fire/Dragon | beats Grass |
| Finnip -> Razorjaw -> Megalomaw | Megalodon | Water -> Water/Rock | beats Fire |
| Trikelet -> Thornhorn -> Triceragrove | Triceratops | Grass -> Grass/Fighting | beats Water |
Type check (best same-type hit each way, from types.json): Fire line > Grass line x2, Grass line > Water line x8, Water line > Fire line x2.
The old starters (Cinderkit, Puddlefin, Sproutling lines) are now regular wild critters with their original fox, newt and seed-bud looks.

## Species survey: what to make next (original designs inspired by real animals)
Most significant animals of each era, each with a suggested critter (types fit the look):
- **Cambrian/Ordovician seas:** trilobite (Bug/Water, curls into a ball), anomalocaris (Water/Bug apex hunter with grabbing arms), orthocone nautiloid (Water/Rock, a living cone shell), sea scorpion (Water/Poison).
- **Devonian:** armoured fish Dunkleosteus (Water/Steel, bone-plate jaws), lobe-finned fish walking ashore (Water/Ground, evolves at a shore).
- **Carboniferous:** giant dragonfly (done: Ambersting), giant millipede (Bug/Poison), early amphibian (Water/Grass, mossy).
- **Permian:** sail-back Dimetrodon (Fire/Normal, sail glows to heat up), gorgonopsid sabre-reptile (Dark/Rock), Lystrosaurus survivor (Ground/Normal, very common, hard to knock out).
- **Triassic/Jurassic:** Coelophysis pack hunter, Stegosaurus (done in spirit), Brachiosaurus (Grass/Dragon giant), Archaeopteryx (Flying/Normal, the first bird; legendary-adjacent rarity).
- **Cretaceous:** raptors (done: Raptling), Spinosaurus (Water/Dragon river king), Ankylosaurus (Rock/Steel), Parasaurolophus (Normal/Grass, a trumpet crest whose cry is a move), Pachycephalosaurus (done: Rockram), Quetzalcoatlus (Flying/Dragon giant), Mosasaurus (Water/Dark), ammonite (done: Spirolith).
- **Cenozoic:** terror bird (Flying/Fighting that can't fly), Titanoboa (Poison/Ground), early horse, giant sloth (Normal/Grass), sabre-tooth cat (Ice/Dark), woolly mammoth (Ice/Ground, Rimeholt's icon), woolly rhino (Ice/Rock), cave bear (Ice/Fighting), dodo (Normal/Flying, comic and lucky).
- **Legendary layer:** the three legendary fossils (Aeonyx, Cryodon, Voltaptera); the Primals stay as island guardians; a mythical "Chicxu", the falling star of the Cretaceous end (Fire/Psychic), as a postgame event.
