"""Writes the Kindle Isles slice maps (world/maps/*.json), wild encounters, arenas and event scripts.
Maps are plain data: tile rows (legend in world/tiles.json), objects, warps, NPCs, trainers, triggers, signs."""
import json, random
from pathlib import Path
W = Path(__file__).resolve().parents[2] / "game" / "world"
(W / "maps").mkdir(parents=True, exist_ok=True)
random.seed(4)

class M:
    def __init__(s, mid, name, w, h, fill="."):
        s.d = {"id": mid, "name": name, "w": w, "h": h, "objects": [], "warps": [], "npcs": [], "trainers": [], "triggers": [], "signs": [], "auto": []}
        s.g = [[fill] * w for _ in range(h)]
    def rect(s, x, y, w, h, ch):
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                if 0 <= xx < s.d["w"] and 0 <= yy < s.d["h"]:
                    s.g[yy][xx] = ch
    def border(s, ch, gaps=()):
        w, h = s.d["w"], s.d["h"]
        for x in range(w):
            for y in (0, h - 1):
                if (x, y) not in gaps: s.g[y][x] = ch
        for y in range(h):
            for x in (0, w - 1):
                if (x, y) not in gaps: s.g[y][x] = ch
    def obj(s, sprite, x, y, w, h, door=None, interact=None):
        o = {"sprite": sprite, "at": [x, y], "w": w, "h": h}
        if door: o["door"] = door
        if interact: o["interact"] = interact
        s.d["objects"].append(o)
    def done(s, **kw):
        s.d.update(kw)
        s.d["tiles"] = ["".join(r) for r in s.g]
        (W / "maps" / f"{s.d['id']}.json").write_text(json.dumps(s.d, indent=1), encoding="utf-8")

# ---------------- Hearthmoor (town) 30 x 22
t = M("hearthmoor", "Hearthmoor", 30, 22)
for _ in range(60):
    t.g[random.randrange(1, 21)][random.randrange(1, 29)] = random.choice([",", ",", "*"])
t.border("h", gaps={(14, 0), (15, 0)})
t.rect(14, 0, 2, 18, "=")
t.rect(5, 10, 10, 1, "=")          # to farmhouse
t.rect(15, 9, 8, 1, "=")           # to lab
t.rect(22, 9, 1, 1, "=")
t.rect(6, 16, 9, 1, "=")           # to cottage
t.rect(16, 17, 6, 3, "~"); t.rect(15, 16, 8, 1, ":"); t.rect(15, 20, 8, 1, ":"); t.rect(15, 17, 1, 3, ":"); t.rect(22, 17, 1, 3, ":")
t.rect(9, 12, 4, 2, "c")
t.obj("farmhouse", 3, 7, 6, 3, door=[5, 9])
t.obj("barn_lab", 19, 6, 7, 3, door=[22, 8])
t.obj("house", 4, 14, 5, 2, door=[6, 15])
t.obj("windmill", 24, 13, 4, 3)
for (x, y) in [(1, 1), (27, 1), (10, 2), (1, 18), (26, 19), (11, 18), (2, 12), (27, 9)]:
    t.obj("tree", x, y, 2, 1)
t.obj("sign", 16, 2, 1, 1, interact={"text": "North: Route 1 and the Meadow Ring."})
t.obj("sign", 9, 10, 1, 1, interact={"text": "Aunt Wren's farm. Fresh eggs, warm beds, no critter left behind."})
t.obj("sign", 18, 9, 1, 1, interact={"text": "Hearthmoor Field Lab. Knock first. Mind the notebooks."})
t.d["warps"] += [{"at": [5, 9], "to": "farmhouse_ground", "pos": [5, 7], "facing": "up"},
                 {"at": [22, 8], "to": "lab", "pos": [6, 8], "facing": "up"},
                 {"at": [6, 15], "to": "cottage", "pos": [3, 5], "facing": "up"},
                 {"at": [14, 0], "to": "route1", "pos": [9, 34], "facing": "up"},
                 {"at": [15, 0], "to": "route1", "pos": [10, 34], "facing": "up"}]
t.d["npcs"] += [{"id": "villager", "sprite": "villager", "at": [12, 15], "facing": "down", "wander": 3, "script": "villager_talk"},
                {"id": "lass_town", "sprite": "lass", "at": [20, 12], "facing": "left", "wander": 2, "script": "town_lass_talk"},
                {"id": "professor_town", "sprite": "professor", "at": [14, 3], "facing": "up", "hidden": True}]
t.d["triggers"] += [{"rect": [14, 1, 2, 1], "script": "professor_stop", "unless": "has_starter"}]
t.done(music="music_town", weather="clear", outdoor=True, battle_bg={"tallgrass": "route_grass", "default": "town_square"}, region="kindle")

# ---------------- Route 1: 20 x 36
r = M("route1", "Route 1", 20, 36)
for _ in range(50):
    r.g[random.randrange(1, 35)][random.randrange(1, 19)] = random.choice([",", ",", "*"])
r.border("h", gaps={(9, 35), (10, 35)})
r.rect(9, 6, 2, 30, "=")
r.rect(4, 5, 12, 1, "=")
for (x, y, w, h) in [(2, 12, 6, 5), (12, 18, 6, 5), (3, 26, 6, 5), (13, 25, 5, 3), (12, 11, 5, 3)]:
    r.rect(x, y, w, h, '"')
r.rect(1, 1, 18, 4, ".")
r.obj("meadow_ring", 6, 1, 8, 3, door=[9, 3])
r.obj("market_stall", 13, 30, 4, 2)
for (x, y) in [(1, 7), (17, 7), (1, 21), (17, 31), (6, 33), (12, 8), (1, 32)]:
    r.obj("tree", x, y, 2, 1)
r.obj("pine", 17, 13, 2, 1); r.obj("pine", 1, 24, 2, 1)
r.obj("sign", 11, 33, 1, 1, interact={"text": "Route 1. Tall grass ahead: wild critters live here!"})
r.obj("sign", 11, 6, 1, 1, interact={"text": "Meadow Ring. Warden: Camper Ezra."})
r.d["warps"] += [{"at": [9, 35], "to": "hearthmoor", "pos": [14, 1], "facing": "down"}, {"at": [10, 35], "to": "hearthmoor", "pos": [15, 1], "facing": "down"},
                 {"at": [9, 3], "script": "meadow_ring_door"}]
r.d["npcs"] += [{"id": "merchant", "sprite": "merchant", "at": [15, 32], "facing": "left", "script": "merchant_talk"},
                {"id": "ezra", "sprite": "ezra", "at": [10, 4], "facing": "down", "script": "ezra_talk", "battle_name": "Camper Ezra"},
                {"id": "scout", "sprite": "youngster", "at": [8, 10], "facing": "down", "script": "scout_talk", "unless": "route_open"},
                {"id": "rowan_r1", "sprite": "rowan", "at": [9, 7], "facing": "up", "hidden": True}]
r.d["trainers"] += [
    {"id": "tam", "name": "Youngster Tam", "sprite": "youngster", "at": [3, 22], "facing": "right", "sight": 5,
     "team": [["sparkit", 4], ["pebblit", 5]], "intro": "tam_intro", "defeat": "tam_defeat", "money": 120},
    {"id": "bea", "name": "Lass Bea", "sprite": "lass", "at": [16, 15], "facing": "left", "sight": 5,
     "team": [["wisplet", 5], ["mossback", 6]], "intro": "bea_intro", "defeat": "bea_defeat", "money": 150}]
r.d["triggers"] += [{"rect": [7, 11, 6, 1], "script": "scout_block", "unless": "route_open"}]
r.done(music="music_route", weather="clear", outdoor=True, encounters="route1", battle_bg={"tallgrass": "route_grass", "grass": "route_grass", "flowers": "route_grass", "path": "route_path", "default": "route_path"}, region="kindle")

# ---------------- interiors
def room(mid, name, w, h):
    m = M(mid, name, w, h, "w")
    m.rect(0, 0, w, 1, "T"); m.rect(0, 1, w, 1, "#"); m.rect(0, 0, 1, h, "T"); m.rect(w - 1, 0, 1, h, "T"); m.rect(0, h - 1, w, 1, "T")
    return m
lo = room("farmhouse_loft", "Loft bedroom", 10, 8)
lo.rect(3, 4, 3, 2, "r"); lo.rect(8, 5, 1, 1, "S")
lo.obj("bed", 1, 2, 2, 2); lo.obj("tv", 6, 2, 2, 1, interact={"scene": "tv"}); lo.obj("bookshelf", 4, 1, 2, 1, interact={"text": "Books about critters, weather and farming. One is called 'Resonance for Beginners'."}); lo.obj("plant", 8, 2, 1, 1)
lo.d["warps"] += [{"at": [8, 5], "to": "farmhouse_ground", "pos": [9, 2], "facing": "down"}]
lo.d["auto"] += [{"script": "wake_up", "unless": "woke"}]
lo.done(music="music_town", outdoor=False, battle_bg={"default": "farmhouse_room"}, region="kindle")
gr = room("farmhouse_ground", "Aunt Wren's farmhouse", 12, 9)
gr.rect(10, 2, 1, 1, "S"); gr.rect(4, 4, 4, 2, "r"); gr.rect(5, 8, 1, 1, "m")
gr.obj("stove", 1, 2, 2, 1); gr.obj("table", 4, 3, 2, 1); gr.obj("bookshelf", 7, 1, 2, 1); gr.obj("plant", 1, 6, 1, 1); gr.obj("tv", 8, 6, 2, 1, interact={"scene": "tv"})
gr.d["warps"] += [{"at": [10, 2], "to": "farmhouse_loft", "pos": [8, 4], "facing": "down"}, {"at": [5, 8], "to": "hearthmoor", "pos": [5, 10], "facing": "down"}]
gr.d["npcs"] += [{"id": "wren", "sprite": "wren", "at": [3, 4], "facing": "right", "script": "wren_talk"}]
gr.done(music="music_town", outdoor=False, heal_spot=True, battle_bg={"default": "farmhouse_room"}, region="kindle")
lab = room("lab", "Barn Lab", 14, 10)
lab.rect(6, 9, 2, 1, "m")
lab.obj("bookshelf", 1, 1, 2, 1); lab.obj("bookshelf", 3, 1, 2, 1); lab.obj("machine", 10, 1, 3, 1); lab.obj("computer", 8, 1, 2, 1)
lab.obj("lab_table", 5, 4, 4, 1, interact={"script": "lab_table"}); lab.obj("plant", 12, 7, 1, 1); lab.obj("crate", 1, 7, 1, 1); lab.obj("crate", 2, 7, 1, 1)
lab.d["warps"] += [{"at": [6, 9], "to": "hearthmoor", "pos": [22, 9], "facing": "down"}, {"at": [7, 9], "to": "hearthmoor", "pos": [22, 9], "facing": "down"}]
lab.d["npcs"] += [{"id": "professor", "sprite": "professor", "at": [7, 3], "facing": "down", "script": "professor_talk"},
                  {"id": "rowan_lab", "sprite": "rowan", "at": [6, 8], "facing": "up", "hidden": True}]
lab.d["auto"] += [{"script": "lab_welcome", "if": "led_to_lab", "unless": "has_starter"}]
lab.done(music="music_town", outdoor=False, battle_bg={"default": "barn_lab"}, region="kindle")
co = room("cottage", "Cottage", 8, 7)
co.rect(3, 6, 1, 1, "m"); co.obj("table", 3, 3, 2, 1); co.obj("plant", 1, 2, 1, 1)
co.d["warps"] += [{"at": [3, 6], "to": "hearthmoor", "pos": [6, 16], "facing": "down"}]
co.d["npcs"] += [{"id": "granny", "sprite": "villager", "at": [5, 3], "facing": "down", "script": "granny_talk"}]
co.done(music="music_town", outdoor=False, battle_bg={"default": "farmhouse_room"}, region="kindle")

# ---------------- encounters, arenas
(W / "encounters.json").write_text(json.dumps({
 "_comment": "Wild critters per area: terrain -> list of {id, lv:[min,max], w (weight), time: any|day|night}. max_wild = how many roam the map at once.",
 "route1": {"max_wild": 4, "grass": [
   {"id": "sparkit", "lv": [3, 5], "w": 30, "time": "any"}, {"id": "pebblit", "lv": [3, 5], "w": 25, "time": "any"},
   {"id": "mossback", "lv": [4, 6], "w": 20, "time": "day"}, {"id": "gloomoth", "lv": [4, 6], "w": 15, "time": "any"},
   {"id": "wisplet", "lv": [4, 6], "w": 30, "time": "night"}, {"id": "mindmote", "lv": [5, 6], "w": 5, "time": "any"}]}
}, indent=1), encoding="utf-8")
(W / "arenas.json").write_text(json.dumps({
 "_comment": "Battle backdrops by place x battle kind. img = art/arenas/<img>.png. intro: wild | trainer | warden | primal. ring: draw a worn ring and area markers (trainer battles). tint per time of day is applied by the view.",
 "route_grass": {"img": "route_grass", "ambient": "petals", "weather": "clear", "music": "music_battle"},
 "route_forest": {"img": "route_forest", "ambient": "petals", "weather": "clear", "music": "music_battle"},
 "town_edge": {"img": "town_edge", "ambient": "petals", "weather": "clear", "music": "music_battle"},
 "warden_meadow": {"img": "warden_meadow", "ambient": "petals", "weather": "clear", "music": "music_warden", "banner": "#5fb83c", "crowd": True},
 "lair_pyrrhosk": {"img": "lair_pyrrhosk", "ambient": "ash", "weather": "sun", "music": "music_boss"},
 "kinds": {"wild": {"intro": "wild"}, "trainer": {"intro": "trainer", "ring": True}, "rival": {"intro": "trainer", "ring": True}, "warden": {"intro": "warden"}, "primal": {"intro": "primal"}},
 "time_tint": {"day": "#ffffff", "evening": "#ffd8bf", "night": "#8c96d9"}
}, indent=1), encoding="utf-8")

# ---------------- event scripts
S = {
 "_comment": "Event scripts. Commands: scene (dialogue scene id from story/dialogue), say, flag/unflag, if (flag, then, else), give/take, heal, warp, show/hide (npc), move (npc, to [x,y]), face, battle (trainer|wild), starter, rival_pick, nickname, wait, sound, music, save, end_slice.",
 "wake_up": [{"cmd": "flag", "set": "woke"}, {"cmd": "scene", "id": "wake"}],
 "wren_talk": [
   {"cmd": "if", "flag": "got_dex", "then": [
     {"cmd": "if", "flag": "got_bag", "then": [{"cmd": "scene", "id": "wren_heal"}, {"cmd": "heal"}, {"cmd": "save"}],
      "else": [{"cmd": "scene", "id": "wren_gift"}, {"cmd": "give", "item": "running_boots"}, {"cmd": "give", "item": "berry_tonic", "n": 3}, {"cmd": "give", "item": "tether_charm", "n": 5}, {"cmd": "flag", "set": "got_bag"}, {"cmd": "flag", "set": "route_open"}, {"cmd": "heal"}, {"cmd": "save"}]}],
    "else": [{"cmd": "if", "flag": "has_starter", "then": [{"cmd": "scene", "id": "wren_errand"}, {"cmd": "heal"}], "else": [{"cmd": "scene", "id": "wren_morning"}]}]}],
 "professor_stop": [{"cmd": "show", "npc": "professor_town"}, {"cmd": "scene", "id": "professor_stop"}, {"cmd": "sound", "id": "faint"},
   {"cmd": "scene", "id": "professor_scare"}, {"cmd": "hide", "npc": "professor_town"}, {"cmd": "flag", "set": "led_to_lab"}, {"cmd": "warp", "map": "lab", "pos": [7, 5], "facing": "up"}],
 "lab_welcome": [{"cmd": "scene", "id": "lab_welcome"}],
 "lab_table": [{"cmd": "if", "flag": "has_starter", "then": [{"cmd": "say", "who": "narrator", "text": "The table is empty except for a coffee ring and a lot of notebooks."}],
   "else": [{"cmd": "if", "flag": "led_to_lab", "then": [{"cmd": "starter"}, {"cmd": "flag", "set": "has_starter"}, {"cmd": "scene", "id": "starter_chosen"},
     {"cmd": "show", "npc": "rowan_lab"}, {"cmd": "scene", "id": "rival_enter"}, {"cmd": "rival_pick"}, {"cmd": "scene", "id": "rival_pick"},
     {"cmd": "battle", "trainer": "rival_lab", "lose_ok": True, "tutorial": True},
     {"cmd": "if", "flag": "last_battle_won", "then": [{"cmd": "scene", "id": "rival_lost"}], "else": [{"cmd": "scene", "id": "rival_won"}]},
     {"cmd": "hide", "npc": "rowan_lab"}, {"cmd": "heal"}, {"cmd": "scene", "id": "errand"}, {"cmd": "flag", "set": "parcel_errand"}, {"cmd": "save"}],
    "else": [{"cmd": "say", "who": "narrator", "text": "Three round charms rest on the table. Better ask the Professor first."}]}]}],
 "professor_talk": [{"cmd": "if", "flag": "got_parcel", "then": [{"cmd": "if", "flag": "got_dex", "then": [{"cmd": "scene", "id": "professor_hint"}, {"cmd": "heal"}],
     "else": [{"cmd": "take", "item": "parcel"}, {"cmd": "scene", "id": "parcel_return"}, {"cmd": "give", "item": "critterdex"}, {"cmd": "give", "item": "tether_charm", "n": 5},
       {"cmd": "flag", "set": "got_dex"}, {"cmd": "scene", "id": "catch_tutorial_pre"}, {"cmd": "battle", "wild": "sparkit", "level": 3, "lose_ok": True, "catch_tutorial": True},
       {"cmd": "scene", "id": "catch_tutorial_post"}, {"cmd": "heal"}, {"cmd": "save"}]}],
   "else": [{"cmd": "if", "flag": "has_starter", "then": [{"cmd": "scene", "id": "errand_reminder"}], "else": [{"cmd": "scene", "id": "lab_welcome"}]}]}],
 "merchant_talk": [{"cmd": "if", "flag": "got_dex", "then": [{"cmd": "shop"}], "else": [{"cmd": "if", "flag": "parcel_errand", "then": [{"cmd": "if", "flag": "got_parcel", "then": [{"cmd": "scene", "id": "merchant_after"}],
     "else": [{"cmd": "scene", "id": "merchant_parcel"}, {"cmd": "give", "item": "parcel"}, {"cmd": "flag", "set": "got_parcel"}]}],
   "else": [{"cmd": "scene", "id": "merchant_idle"}]}]}],
 "scout_talk": [{"cmd": "scene", "id": "scout_block"}],
 "scout_block": [{"cmd": "scene", "id": "scout_block"}, {"cmd": "push", "dir": "down"}],
 "villager_talk": [{"cmd": "scene", "id": "villager"}],
 "town_lass_talk": [{"cmd": "scene", "id": "town_lass"}],
 "granny_talk": [{"cmd": "scene", "id": "granny"}, {"cmd": "heal"}],
 "ezra_talk": [{"cmd": "if", "flag": "badge1", "then": [{"cmd": "scene", "id": "ezra_after"}], "else": [{"cmd": "scene", "id": "ezra_pre"},
   {"cmd": "battle", "trainer": "ezra", "kind": "warden"}, {"cmd": "if", "flag": "last_battle_won", "then": [
     {"cmd": "scene", "id": "ezra_post"}, {"cmd": "badge", "name": "Sprout Badge"}, {"cmd": "flag", "set": "badge1"}, {"cmd": "save"},
     {"cmd": "show", "npc": "rowan_r1"}, {"cmd": "scene", "id": "rowan_reveal"}, {"cmd": "battle", "trainer": "rival_reveal", "lose_ok": True, "kind": "rival"},
     {"cmd": "scene", "id": "rowan_reveal_after"}, {"cmd": "hide", "npc": "rowan_r1"}, {"cmd": "heal"}, {"cmd": "save"}, {"cmd": "end_slice"}],
     "else": [{"cmd": "scene", "id": "ezra_lost"}]}]}],
 "meadow_ring_door": [{"cmd": "say", "who": "narrator", "text": "The Meadow Ring. Camper Ezra is waiting at the gate."}],
}
TR = {
 "_comment": "Story trainers that are not standing on a map. team: [id, level]; 'rival_starter' is replaced by the rival's starter, 'rival_starter_evo' by its current stage.",
 "rival_lab": {"name": "{rival}", "sprite": "rowan", "portrait": "rowan", "team": [["rival_starter", 5]], "arena_kind": "rival", "money": 0},
 "ezra": {"name": "Warden Ezra", "sprite": "ezra", "portrait": "ezra", "team": [["sparkit", 6], ["mossback", 7], ["voltmouse", 8]], "arena": "warden_meadow", "arena_kind": "warden", "money": 600, "styles": [[0.6, "guard"], [0.3, "fight"]]},
 "rival_reveal": {"name": "{rival}", "sprite": "rowan", "portrait": "rowan", "team": [["rival_starter", 10], ["stormhawk*", 12]], "forced": True, "arena_kind": "rival", "money": 0},
}
(W / "scripts.json").write_text(json.dumps(S, indent=1), encoding="utf-8")
(W / "trainers.json").write_text(json.dumps(TR, indent=1), encoding="utf-8")
(W / "world.json").write_text(json.dumps({"_comment": "Regions and their data folders (future regions add an entry here).", "start": {"map": "farmhouse_loft", "pos": [3, 4], "facing": "down"},
  "regions": {"kindle": {"name": "Kindle Isles", "maps": "res://world/maps", "encounters": "res://world/encounters.json"}}}, indent=1), encoding="utf-8")
print("maps written")
