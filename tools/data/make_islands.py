import os
"""Builds the Kindle Isles beyond Hearthmoor for Adventure mode (docs/EXPANSION_PLAN.md).

Writes only what it owns, so hand edits elsewhere survive:
  game/world/maps/<new maps>.json             (never hearthmoor / route1 / the prologue interiors)
  game/world/scripts.json, trainers.json, encounters.json   (merged: only this file's keys are replaced)
  game/story/dialogue/islands.json            (dialogue written for the overworld; Story mode scenes are reused as they are)
Then checks every map: equal row widths, warps lead to real walkable tiles, and every warp, person and trainer
can be reached on foot from where the player arrives (so the story never strands the player).

    python -I tools/data/make_islands.py
"""
import json
import sys
from collections import deque
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
G = ROOT / "game"
WORLD = G / "world"
LEGEND = json.loads((WORLD / "tiles.json").read_text(encoding="utf-8"))["legend"]

MAPS: dict = {}
SCRIPTS: dict = {}
TRAINERS: dict = {}
ENC: dict = {}
DLG: dict = {}
PATCH_SCRIPTS: dict = {}     # replacements for existing prologue scripts (ferry, end of prologue)
SPEAKERS: dict = {           # merged into story/characters.json
 "miner": {"name": "Miner", "portrait": "", "sprite": "npc_blaze", "color": "#d88a4a"},
 "local": {"name": "Local", "portrait": "", "sprite": "villager", "color": "#d8c8a8"},
 "sailor": {"name": "Sailor", "portrait": "", "sprite": "npc_tide", "color": "#7ab8e8"},
}


# ---------------------------------------------------------------- helpers
class Map:
    def __init__(self, mid, name, w, h, fill, music="music_route", outdoor=True, weather="clear", bg=None, enc=None):
        self.d = {"id": mid, "name": name, "w": w, "h": h, "objects": [], "warps": [], "npcs": [], "trainers": [],
                  "triggers": [], "signs": [], "auto": [], "music": music, "weather": weather, "outdoor": outdoor,
                  "battle_bg": bg or {"default": "route_path"}, "region": "kindle"}
        if enc:
            self.d["encounters"] = enc
        self.g = [[fill] * w for _ in range(h)]
        MAPS[mid] = self

    def rect(self, x, y, w, h, ch):
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                if 0 <= xx < self.d["w"] and 0 <= yy < self.d["h"]:
                    self.g[yy][xx] = ch
        return self

    def border(self, ch, gaps=()):
        W, H = self.d["w"], self.d["h"]
        for x in range(W):
            for y in (0, H - 1):
                if (x, y) not in gaps:
                    self.g[y][x] = ch
        for y in range(H):
            for x in (0, W - 1):
                if (x, y) not in gaps:
                    self.g[y][x] = ch
        return self

    def put(self, x, y, ch):
        self.g[y][x] = ch
        return self

    def scatter(self, ch, pts):
        for (x, y) in pts:
            self.g[y][x] = ch
        return self

    def obj(self, sprite, x, y, w=1, h=1, door=None, interact=None, hide_flag=None):
        o = {"sprite": sprite, "at": [x, y], "w": w, "h": h}
        if door:
            o["door"] = door
        if interact:
            o["interact"] = interact
        if hide_flag:
            o["hide_flag"] = hide_flag
        self.d["objects"].append(o)
        return self

    def sign(self, x, y, text):
        return self.obj("sign", x, y, interact={"text": text})

    def trees(self, sprite, pts):
        for (x, y) in pts:
            self.obj(sprite, x, y, 2, 1)
        return self

    def warp(self, x, y, to=None, pos=None, facing="down", script=None):
        w = {"at": [x, y]}
        if script:
            w["script"] = script
        else:
            w.update({"to": to, "pos": list(pos), "facing": facing})
        self.d["warps"].append(w)
        return self

    def link(self, pts, to, pos_list, facing):
        """Several edge tiles that lead to matching tiles on the next map."""
        for (x, y), p in zip(pts, pos_list):
            self.warp(x, y, to, p, facing)
        return self

    def npc(self, nid, sprite, x, y, facing="down", script=None, wander=0, **kw):
        n = {"id": nid, "sprite": sprite, "at": [x, y], "facing": facing}
        if script:
            n["script"] = script
        if wander:
            n["wander"] = wander
        n.update(kw)
        self.d["npcs"].append(n)
        return self

    def trainer(self, tid, name, sprite, x, y, facing, team, money, intro, defeat, sight=4, **kw):
        t = {"id": tid, "name": name, "sprite": sprite, "at": [x, y], "facing": facing, "sight": sight,
             "team": team, "intro": f"{tid}_intro", "defeat": f"{tid}_defeat", "money": money}
        t.update(kw)
        SPEAKERS[tid] = {"name": name, "portrait": "", "sprite": sprite, "color": "#e8d8a8"}
        DLG[f"{tid}_intro"] = [{"s": tid, "t": intro}] if isinstance(intro, str) else intro
        DLG[f"{tid}_defeat"] = [{"s": tid, "t": defeat}] if isinstance(defeat, str) else defeat
        self.d["trainers"].append(t)
        return self

    def trigger(self, x, y, w, h, script, unless=None, cond=None):
        t = {"rect": [x, y, w, h], "script": script}
        if unless:
            t["unless"] = unless
        if cond:
            t["if"] = cond
        self.d["triggers"].append(t)
        return self

    def auto(self, script, unless=None, cond=None):
        a = {"script": script}
        if unless:
            a["unless"] = unless
        if cond:
            a["if"] = cond
        self.d["auto"].append(a)
        return self


def say(who, text):
    return {"cmd": "say", "who": who, "text": text}


def scene(sid):
    return {"cmd": "scene", "id": sid}


def flag(f):
    return {"cmd": "flag", "set": f}


def if_flag(f, then, els=None):
    return {"cmd": "if", "flag": f, "then": then, "else": els or []}


def battle(trainer, kind="trainer", lose_ok=False):
    c = {"cmd": "battle", "trainer": trainer, "kind": kind}
    if lose_ok:
        c["lose_ok"] = True
    return c


def won(then, els=None):
    return {"cmd": "if", "flag": "last_battle_won", "then": then, "else": els or []}


def lines(*pairs):
    return [{"s": s, "t": t} for s, t in pairs]


def wild(id_, lo, hi, w, time="any"):
    return {"id": id_, "lv": [lo, hi], "w": w, "time": time}


# ================================================================ CHAPTER 1: CINDERREACH
# Story: docs/STORY.md 5 step 2; Story mode chapter 1 (story/dialogue/ch1.json) scene for scene.
# Hearthmoor ferry -> Cinder Pier -> Route 2 (ash fields) -> Cinderreach (c1_arrive) -> Bram's note sends you east
# -> Route 3 Cliff Path: the Talon rig (c1_talon, tag battle with Rowan) and the Spiral Fossil in the sea cave
# -> Ember Ring (c1_bram_pre / post, Ember Badge) -> Tunnel Six (c1_tunnel, Pyrrhosk, c1_end) -> ferry onward.

# The end of the prologue no longer stops the game: the ferry opens.
DLG["ferry_ready"] = lines(
    ("ferry", "Sprout Badge, and the professor's say-so. The Cinderreach boat's fired up and waiting."),
    ("ferry", "Hang on to your hat over there. It's hot, and it's getting hotter."),
)
DLG["ferry_sail_cinder"] = lines(("narrator", "The ferry pushes off. Hearthmoor's windmills shrink behind you, and a red island rises out of the haze ahead."))
DLG["ferry_back_home"] = lines(("narrator", "The ferry chugs back across the strait to Hearthmoor."))
DLG["prologue_next"] = lines(
    ("narrator", "That night, at Aunt Wren's farm, nobody says much about the gold airship."),
    ("wren", "The professor came by. She said to tell you the ferry runs at first light, and that you should take it."),
    ("wren", "She looked worried. She never looks worried. Go on, then. Bring me back a fire rock for the stove."),
)
_old = json.loads((WORLD / "scripts.json").read_text(encoding="utf-8"))["ezra_talk"]
PATCH_SCRIPTS["ezra_talk"] = json.loads(json.dumps(_old).replace('{"cmd": "end_slice"}', '{"cmd": "scene", "id": "prologue_next"}, {"cmd": "flag", "set": "prologue_done"}'))
PATCH_SCRIPTS["ferry_talk"] = [
    if_flag("badge1",
            [scene("ferry_ready"), scene("ferry_sail_cinder"),
             {"cmd": "warp", "map": "cinder_pier", "pos": [9, 10], "facing": "up"}],
            [scene("ferry_talk")]),
]

# ---- Cinder Pier
m = Map("cinder_pier", "Cinder Pier", 20, 14, "a", music="music_town", bg={"default": "route_path"})
m.border("R", gaps={(9, 0), (10, 0)})
m.rect(1, 6, 18, 2, ":").rect(0, 8, 20, 6, "~").rect(9, 7, 2, 5, "B").rect(8, 10, 4, 3, "B")
m.scatter("A", [(3, 2), (14, 3), (6, 4), (16, 1), (2, 5)])
m.rect(9, 1, 2, 6, "=")
m.sign(12, 3, "Cinder Pier. North: Route 2 and Cinderreach. Mind the hot rocks.")
m.link([(9, 0), (10, 0)], "route2", [(10, 38), (11, 38)], "up")
m.npc("pier_ferry", "npc_sunny", 11, 11, "left", "pier_ferry_talk")
m.npc("pier_fisher", "npc_tide", 4, 7, "down", "pier_fisher_talk")
SCRIPTS["pier_ferry_talk"] = [
    if_flag("ch1_done",
            [scene("pier_ferry_onward"), scene("ferry_sail_mire"),
             {"cmd": "warp", "map": "mire_landing", "pos": [10, 9], "facing": "up"}],
            [scene("pier_ferry_wait")]),
]
DLG["pier_ferry_wait"] = lines(("ferry", "Back to Hearthmoor? Not today, kid. The professor paid for a one-way trip till you've seen Bram."))
DLG["pier_ferry_onward"] = lines(("ferry", "Lanternmire's next. The fog over there's so thick the boat goes by bell. Hold on tight."))
DLG["ferry_sail_mire"] = lines(("narrator", "The ferry slides into a wall of white. Somewhere ahead, a bell rings, and rings again, guiding it in."))
SCRIPTS["pier_fisher_talk"] = [scene("pier_fisher")]
DLG["pier_fisher"] = lines(
    ("fisher", "Fish won't bite. Water's warm as a bath since the mountain started breathing."),
    ("fisher", "The old miners say there's a sea cave under the Cliff Path where the stones curl up like shells. Fossils, they reckon."),
)

# ---- Route 2: ash fields
m = Map("route2", "Route 2", 22, 40, "a", enc="route2",
        bg={"ashgrass": "route_path", "ash": "route_path", "default": "route_path"})
m.border("R", gaps={(10, 0), (11, 0), (10, 39), (11, 39)})
m.rect(10, 1, 2, 38, "=")
for (x, y, w, h) in [(2, 30, 6, 5), (14, 26, 6, 6), (2, 16, 7, 5), (13, 10, 7, 4), (3, 4, 5, 4), (15, 34, 5, 3)]:
    m.rect(x, y, w, h, "g")
m.rect(1, 23, 6, 2, "R").rect(15, 19, 6, 2, "R").rect(6, 8, 3, 1, "R")
m.scatter("A", [(4, 12), (18, 6), (8, 27), (17, 23), (3, 37), (12, 21), (9, 33)])
m.rect(0, 22, 1, 1, "R")
m.sign(12, 37, "Route 2. North: Cinderreach. The ash grass hides critters that like the heat.")
m.link([(10, 39), (11, 39)], "cinder_pier", [(9, 1), (10, 1)], "down")
m.link([(10, 0), (11, 0)], "cinderreach", [(15, 24), (16, 24)], "up")
m.trainer("r2_miner_hal", "Miner Hal", "npc_blaze", 8, 25, "right",
          [["pebblit", 10], ["rockram", 11]], 330,
          "Mines are shut, so I'm digging up battles instead! Rock and roll!",
          "Out-mined. Bram's lot would laugh at me.")
m.trainer("r2_camper_ivy", "Camper Ivy", "lass", 13, 17, "left",
          [["cinderpup", 11], ["sproutling", 10]], 300,
          "I came to see the breathing mountain! You came to battle? Fine by me!",
          "Wow. You're in sync with your team, aren't you?")
m.trainer("r2_hiker_brann", "Hiker Brann", "npc_camper", 6, 9, "right",
          [["rockram", 12], ["drakeling", 12]], 380,
          "Hoo! This ash gets in your boots and your teeth. Battle me while I shake it out!",
          "Hoo! Tough little crew. Bram will want to meet you.")
m.trainer("r2_grunt", "Team Talon Grunt", "talon_grunt", 17, 4, "left",
          [["raptling", 12], ["pteryl", 12]], 360,
          lines(("talon_grunt", "Team Talon wants your critters! ...Wait, wrong speech. Team Talon wants you to turn around!")),
          lines(("talon_grunt", "Ugh. The admins are up on the Cliff Path. They'll deal with you.")), sight=5)
m.npc("r2_kid", "npc_kid", 12, 30, "down", "r2_kid_talk", wander=2)
SCRIPTS["r2_kid_talk"] = [scene("r2_kid")]
DLG["r2_kid"] = lines(("kid", "Put your hand on the ground. Feel that? Thump... thump... The whole island has a heartbeat now."))
ENC["route2"] = {
    "max_wild": 4, "grass_chance": 0.12, "roam_tiles": ["ash", "ash2"],
    "grass": [wild("pebblit", 9, 12, 30), wild("cinderpup", 9, 12, 25), wild("rockram", 10, 12, 20),
              wild("rexlet", 9, 11, 4), wild("drakeling", 11, 13, 8), wild("kindlehog", 9, 11, 18), wild("raptling", 10, 12, 12, "night"),
              wild("gloomoth", 10, 12, 10, "night")],
    "roam": [wild("pebblit", 9, 12, 30), wild("cinderpup", 9, 12, 20), wild("rockram", 10, 12, 20), wild("pteryl", 9, 12, 15, "day"), wild("kindlehog", 9, 11, 15)],
}

# ---- Cinderreach (town)
m = Map("cinderreach", "Cinderreach", 32, 26, "a", music="music_town",
        bg={"default": "town_edge"})
m.border("R", gaps={(15, 25), (16, 25), (31, 12), (31, 13)})
m.rect(15, 7, 2, 18, "=").rect(5, 12, 26, 2, "=").rect(5, 7, 2, 6, "=").rect(24, 8, 2, 4, "=")
m.rect(1, 1, 8, 5, "R").put(4, 5, "O").put(4, 6, "=")     # Tunnel Six mine mouth (top left)
m.rect(4, 6, 1, 6, "=")
m.rect(20, 18, 9, 4, "R").rect(22, 19, 3, 2, "L")          # a cooling lava pit fenced by rock
m.scatter("A", [(10, 3), (27, 3), (3, 20), (9, 22), (27, 23), (12, 17), (20, 15)])
m.obj("ember_ring", 12, 4, 8, 3, door=[15, 6])             # the Ember Ring (Warden hall)
m.obj("heal_lodge", 3, 13, 6, 3, door=[5, 15], interact={"script": "lodge_heal"})
m.obj("outfitter", 22, 5, 5, 3, door=[24, 7])
m.obj("house", 8, 19, 5, 2, door=[10, 20])
m.obj("crate", 18, 9).obj("crate", 19, 9).obj("rock", 28, 16).obj("rock", 2, 23)
m.sign(17, 22, "Cinderreach. Mining town of the red cliffs. Mines closed until the mountain calms down.")
m.sign(13, 7, "The Ember Ring. Warden: Hiker Bram.")
m.sign(6, 6, "Tunnel Six. DANGER. Authorised miners only.")
m.sign(29, 11, "East: the Cliff Path.")
m.link([(15, 25), (16, 25)], "route2", [(10, 1), (11, 1)], "down")
m.link([(31, 12), (31, 13)], "route3", [(1, 7), (1, 8)], "right")
m.warp(15, 6, script="ember_ring_door")
m.warp(5, 15, script="lodge_heal_door")
m.warp(24, 7, script="cinder_mart_door")
m.warp(10, 20, script="cinder_house_door")
m.warp(4, 5, script="tunnel6_door")
m.npc("bram_town", "bram", 16, 21, "down", "bram_town_talk", unless="c1_arrived")
m.npc("c_miner", "npc_blaze", 8, 10, "down", "c_miner_talk", wander=2)
m.npc("c_lass", "lass", 21, 14, "left", "c_lass_talk", wander=2)
m.npc("c_elder", "villager", 27, 9, "down", "c_elder_talk")
m.npc("c_guard", "npc_camper", 4, 7, "down", "tunnel6_guard_talk", unless="badge2")
m.trigger(14, 22, 4, 1, "c1_arrive_go", unless="c1_arrived")
SCRIPTS["c1_arrive_go"] = [scene("c1_arrive"), flag("c1_arrived"), {"cmd": "hide", "npc": "bram_town"}, {"cmd": "save"}]
SCRIPTS["bram_town_talk"] = SCRIPTS["c1_arrive_go"]
SCRIPTS["lodge_heal"] = [scene("lodge_heal"), {"cmd": "heal"}]
SCRIPTS["lodge_heal_door"] = SCRIPTS["lodge_heal"]
DLG["lodge_heal"] = lines(("narrator", "The lodge keeper takes your team for a moment. A warm hum, a soft light... all of them come back rested."))
SCRIPTS["cinder_mart_door"] = [say("merchant", "Welcome to the Cinderreach outfitters! Charms, tonics, musk. Everything but cold water."), {"cmd": "shop"}]
SCRIPTS["cinder_house_door"] = [scene("cinder_house")]
DLG["cinder_house"] = lines(
    ("villager", "My husband works Tunnel Six. Since the heat came, he sits on the porch and listens to the mountain all night."),
    ("villager", "He says it isn't angry. He says it sounds like it's having a bad dream."),
)
SCRIPTS["c_miner_talk"] = [if_flag("ch1_done", [scene("c_miner_after")], [scene("c_miner")])]
DLG["c_miner"] = lines(("miner", "No work, no pay, and my pickaxe has gone soft from the heat. If you're battling, win one for the miners."))
DLG["c_miner_after"] = lines(("miner", "The mines open next week! Whatever you did down there, the whole town owes you a cold drink."))
SCRIPTS["c_lass_talk"] = [scene("c_lass")]
DLG["c_lass"] = lines(("lass", "That rig on the ridge showed up the same week the mountain started breathing. Bram says it's no coincidence."))
SCRIPTS["c_elder_talk"] = [if_flag("ch1_done", [scene("c_elder_after")], [scene("c_elder")])]
DLG["c_elder"] = lines(
    ("villager", "When I was a boy, my grandmother told me the island sleeps on a great beast of stone and fire."),
    ("villager", "She said it wakes when people forget how to sing to their critters. I thought it was a bedtime story."),
)
DLG["c_elder_after"] = lines(("villager", "It's sleeping again. I can hear it. Grandmother was right, you know. About all of it."))
SCRIPTS["tunnel6_guard_talk"] = [scene("tunnel6_guard")]
SCRIPTS["tunnel6_door"] = [if_flag("badge2", [{"cmd": "warp", "map": "tunnel6_1", "pos": [14, 20], "facing": "up"}],
                                   [scene("tunnel6_guard"), {"cmd": "push", "dir": "down"}])]
DLG["tunnel6_guard"] = lines(("miner", "Tunnel Six is closed. The walls are moving. Nobody goes down there without Bram's say-so."))
SCRIPTS["ember_ring_door"] = [if_flag("talon1_done",
                                      [{"cmd": "warp", "map": "ember_ring", "pos": [7, 16], "facing": "up"}],
                                      [scene("bram_note")])]
DLG["bram_note"] = lines(("narrator", "A note is nailed to the door: 'Gone up the Cliff Path to look at that rig. Want a match? Beat the trainers on the road first. — Bram'"))

# ---- Ember Ring (Warden hall)
m = Map("ember_ring", "Ember Ring", 16, 18, "b", music="music_town", outdoor=False, bg={"default": "warden_meadow"})
m.border("X").rect(1, 1, 14, 1, "X")
m.rect(1, 2, 2, 13, "L").rect(13, 2, 2, 13, "L")
m.rect(3, 5, 3, 1, "L").rect(10, 9, 3, 1, "L")
m.rect(7, 17, 2, 1, "m")
m.link([(7, 17), (8, 17)], "cinderreach", [(15, 7), (16, 7)], "down")
m.npc("bram_gym", "bram", 7, 2, "down", "bram_talk")
m.trainer("eg_ash", "Miner Asha", "npc_blaze", 4, 11, "right", [["cinderpup", 13], ["pebblit", 13]], 390,
          "Bram's trainers fight in the heat every day. Can your team stand it?",
          "Sweat and soot. You've earned your shot at Bram.", sight=3)
m.trainer("eg_cole", "Firebreather Cole", "npc_camper", 11, 6, "left", [["magmaroo", 14], ["rockram", 13]], 420,
          "Feel that? It's a hundred degrees in here, and I'm just getting warmed up!",
          "Burned out. Go on, the boss is waiting.", sight=3)
SCRIPTS["bram_talk"] = [if_flag("badge2", [scene("bram_after")], [
    scene("c1_bram_pre"), battle("bram", "warden"),
    won([scene("c1_bram_post"), {"cmd": "badge", "name": "Ember Badge"}, flag("badge2"), {"cmd": "give", "item": "ember_core"},
         scene("bram_tm_gift"), {"cmd": "save"}],
        [scene("bram_lost")])])]
DLG["bram_tm_gift"] = lines(("bram", "And take this Ember Core. Fire critters change when they hold one. Now get down to Tunnel Six. I'll meet you at the bottom."))
DLG["bram_lost"] = lines(("bram", "Hah. The heat gets everyone the first time. Rest up and come back."))
DLG["bram_after"] = lines(("bram", "Tunnel Six. The bottom. Go on, I'll be right behind you."))
TRAINERS["bram"] = {"name": "Warden Bram", "sprite": "bram", "portrait": "bram",
                    "team": [["rockram", 14], ["cinderpup", 15], ["magmaroo", 16]],
                    "arena": "sanctum_ember", "arena_kind": "warden", "money": 1600,
                    "styles": [[0.6, "fight"], [0.3, "guard"]]}

# ---- Route 3: the Cliff Path
m = Map("route3", "Route 3 · Cliff Path", 40, 16, "a", enc="route3",
        bg={"default": "route_path"})
m.border("R", gaps={(0, 7), (0, 8)})
m.rect(1, 1, 38, 3, "R").rect(1, 12, 38, 3, "~").rect(1, 11, 38, 1, ":")
m.rect(1, 7, 34, 2, "=")
m.rect(5, 4, 5, 2, "g").rect(14, 9, 6, 2, "g").rect(24, 4, 5, 2, "g").rect(30, 9, 4, 2, "g")
m.rect(11, 4, 2, 3, "R").rect(21, 9, 2, 2, "R")
m.put(18, 11, "O")                                          # the sea cave under the cliff
m.rect(33, 4, 6, 7, "a").rect(36, 4, 3, 2, "R")
m.obj("drill_rig", 35, 5, 3, 1, hide_flag="talon1_done")    # Team Talon's drilling rig
m.sign(3, 6, "Route 3 · Cliff Path. The ridge rig is private property of the Gilded Accord. KEEP OUT.")
m.link([(0, 7), (0, 8)], "cinderreach", [(30, 12), (30, 13)], "left")
m.warp(18, 11, script="spiral_cave_door")
m.npc("flint_r3", "flint", 34, 7, "left", unless="talon1_done")
m.npc("marla_r3", "marla", 35, 8, "left", unless="talon1_done")
m.npc("rowan_r3", "rowan", 30, 7, "right", hidden=True)
m.trigger(31, 6, 1, 4, "c1_talon_go", unless="talon1_done")
SCRIPTS["c1_talon_go"] = [
    {"cmd": "show", "npc": "rowan_r3"}, scene("c1_talon"),
    battle("flint_marla_c1", "talon", lose_ok=True),
    won([scene("c1_talon_post"), flag("talon1_done"), {"cmd": "hide", "npc": "rowan_r3"},
         {"cmd": "hide", "npc": "flint_r3"}, {"cmd": "hide", "npc": "marla_r3"}, scene("c1_talon_after"), {"cmd": "save"}],
        [scene("c1_talon_retry")]),
]
DLG["c1_talon_after"] = lines(
    ("narrator", "Down on the Cliff Path, a familiar voice shouts up from the ridge."),
    ("bram", "Oi! You two! Was that YOU who knocked that rig into the sea? ...Good. Come find me at the Ember Ring. I want to see that team up close."),
)
DLG["c1_talon_retry"] = lines(("rowan", "Tch. They got lucky. Patch up your team and come back. I'm not leaving this rig to those two clowns."))
TRAINERS["flint_marla_c1"] = {"name": "Admins Flint & Marla", "sprite": "flint", "portrait": "flint",
                              "team": [["pteryl", 13], ["raptling", 13], ["talonyx", 14], ["cinderpup", 13]],
                              "arena_kind": "talon", "money": 900, "doubles": True,
                              "partner": {"name": "{rival}", "team": [["rival_starter", 15], ["stormhawk", 14]]}}
m.trainer("r3_grunt_a", "Team Talon Grunt", "talon_grunt", 12, 8, "right", [["raptling", 13], ["pebblit", 13]], 390,
          lines(("talon_grunt", "This is a totally legal dig site! ...Says so on the sign we made!")),
          lines(("talon_grunt", "The admins aren't going to like this.")), sight=3)
m.trainer("r3_grunt_b", "Team Talon Grunt", "talon_grunt", 26, 7, "left", [["pteryl", 13], ["talonyx", 14]], 420,
          lines(("talon_grunt", "Nobody gets near the rig! Flint said so! Well, Marla said Flint said so!")),
          lines(("talon_grunt", "Fine! Go up there! See if I care!")), sight=4)
m.trainer("r3_sailor", "Sailor Wynn", "npc_tide", 8, 10, "up", [["shellguard", 12], ["tidecaller", 13]], 400,
          "The sea's too warm to fish, so I battle! Water beats fire, kid. Remember that here.",
          "Ha! You'll do fine on this island.", sight=2)
ENC["route3"] = {
    "max_wild": 3, "grass_chance": 0.12, "roam_tiles": ["ash", "ash2", "sand"],
    "grass": [wild("rockram", 11, 13, 25), wild("pteryl", 10, 13, 25), wild("talonyx", 11, 13, 6), wild("cinderpup", 11, 13, 20),
              wild("drakeling", 12, 14, 10), wild("shadewraith", 12, 14, 3, "night"), wild("pummeroo", 12, 14, 10)],
    "roam": [wild("pteryl", 10, 13, 30, "day"), wild("rockram", 11, 13, 25), wild("pebblit", 10, 12, 25)],
    "water": [wild("finnip", 10, 13, 40, ), wild("shellguard", 11, 14, 30), wild("spirolith", 12, 15, 15), wild("tidecaller", 14, 18, 8, "night")],
    "fish_miss": 0.2,
}
for e in ENC["route3"]["water"]:
    e["rod"] = 1 if e["id"] in ("finnip", "shellguard") else 2

# ---- Spiral Cliffs (sea cave)
m = Map("spiral_cave", "Spiral Cliffs", 18, 12, "x", music="music_route", outdoor=False, enc="spiral_cave",
        bg={"default": "route_path"})
m.border("X").rect(1, 1, 16, 2, "X").rect(1, 9, 5, 2, "~").rect(12, 8, 5, 3, "~")
m.rect(8, 11, 2, 1, "S")
m.link([(8, 11), (9, 11)], "route3", [(18, 10), (18, 10)], "up")
m.obj("rock", 13, 3, 1, 1, interact={"script": "spiral_fossil_pickup"}, hide_flag="got_spiral_fossil")
m.obj("rock", 3, 4).obj("rock", 10, 5)
SCRIPTS["spiral_cave_door"] = [{"cmd": "warp", "map": "spiral_cave", "pos": [8, 10], "facing": "up"}]
SCRIPTS["spiral_fossil_pickup"] = [scene("spiral_fossil_found"), {"cmd": "give", "item": "spiral_fossil"},
                                   flag("got_spiral_fossil"), {"cmd": "hide_self"}]
DLG["spiral_fossil_found"] = lines(("narrator", "A stone curled like a seashell sticks out of the cave wall. You work it loose. It's a fossil! Someone in Voltspire's museum could bring it back to life."))
ENC["spiral_cave"] = {"max_wild": 0, "cave_chance": 0.08,
                      "cave": [wild("spirolith", 11, 14, 20), wild("pebblit", 11, 13, 40), wild("shellguard", 11, 13, 30)],
                      "water": [dict(wild("spirolith", 12, 15, 40), rod=1), dict(wild("coralord", 15, 18, 10), rod=2)], "fish_miss": 0.2}

# ---- Tunnel Six
m = Map("tunnel6_1", "Tunnel Six", 30, 22, "v", music="music_route", outdoor=False, enc="tunnel6",
        bg={"default": "lair_pyrrhosk"})
m.border("X").rect(1, 1, 28, 1, "X")
m.rect(14, 21, 2, 1, "S")
m.rect(4, 4, 6, 3, "X").rect(18, 3, 8, 3, "X").rect(9, 10, 10, 2, "X").rect(22, 12, 3, 6, "X").rect(3, 14, 6, 4, "X")
m.rect(11, 15, 4, 2, "L").rect(24, 7, 4, 2, "L")
m.put(26, 2, "S")
m.link([(14, 21), (15, 21)], "cinderreach", [(4, 6), (4, 6)], "down")
m.warp(26, 2, "tunnel6_2", [12, 16], "up")
m.obj("crate", 2, 9, interact={"script": "t6_crate_a"}, hide_flag="t6_crate_a")
m.obj("crate", 27, 19, interact={"script": "t6_crate_b"}, hide_flag="t6_crate_b")
SCRIPTS["t6_crate_a"] = [say("narrator", "A miner's supply crate. Inside: two Super Tonics."), {"cmd": "give", "item": "super_tonic", "n": 2}, flag("t6_crate_a"), {"cmd": "hide_self"}]
SCRIPTS["t6_crate_b"] = [say("narrator", "A dusty crate. Inside: a Revive Seed."), {"cmd": "give", "item": "revive_seed"}, flag("t6_crate_b"), {"cmd": "hide_self"}]
m.trainer("t6_miner_a", "Miner Rusk", "npc_blaze", 7, 8, "right", [["pebblit", 14], ["rockram", 15]], 450,
          "You came down HERE? On purpose? Then you can battle on purpose too!",
          "Ha! Brave AND strong. Mind the hot spots.", sight=4)
m.trainer("t6_miner_b", "Miner Della", "lass", 20, 9, "down", [["magmaroo", 15], ["drakeling", 15]], 470,
          "Bram's critters are stuck down there. I'm not letting just anyone through!",
          "All right, all right. Go help them.", sight=3)
m.trainer("t6_hiker", "Hiker Tor", "npc_camper", 12, 18, "up", [["gravelgolem", 16]], 500,
          "The walls breathe down here. In... out... It's spooky. Battle me so I stop thinking about it.",
          "Thanks. I feel better now. Kind of.", sight=3)
ENC["tunnel6"] = {"max_wild": 0, "cave_chance": 0.07,
                  "cave": [wild("pebblit", 13, 16, 30), wild("rockram", 13, 16, 25), wild("drakeling", 14, 16, 15),
                           wild("magmaroo", 15, 17, 10), wild("cinderpup", 13, 15, 15), wild("gravelgolem", 16, 18, 3)]}

m = Map("tunnel6_2", "Tunnel Six · Depths", 24, 18, "v", music="music_route", outdoor=False, enc="tunnel6",
        bg={"default": "lair_pyrrhosk"})
m.border("X").rect(1, 1, 22, 3, "X")
m.rect(3, 4, 18, 1, "R")                                    # the breathing wall
m.rect(1, 8, 3, 6, "L").rect(20, 8, 3, 6, "L").rect(7, 11, 2, 2, "X").rect(15, 11, 2, 2, "X")
m.put(12, 17, "S")
m.warp(12, 17, "tunnel6_1", [26, 3], "down")
m.npc("bram_t6", "bram", 9, 6, "down", unless="ch1_done")
m.npc("professor_t6", "professor", 14, 6, "down", hidden=True)
m.trigger(6, 7, 12, 1, "c1_tunnel_go", unless="ch1_done")
SCRIPTS["c1_tunnel_go"] = [
    scene("c1_tunnel"),
    battle("pyrrhosk_t6", "primal", lose_ok=True),
    won([scene("c1_end"), {"cmd": "give_critter", "id": "pyrrhosk", "level": 18},
         flag("ch1_done"), {"cmd": "hide", "npc": "bram_t6"}, scene("c1_next"), {"cmd": "heal"}, {"cmd": "save"}],
        [scene("c1_tunnel_retry")]),
]
DLG["c1_tunnel_retry"] = lines(("bram", "Back! Get back! ...It's settling again. Patch up your team, kid. We'll try once more when you're ready."))
DLG["c1_next"] = lines(
    ("bram", "My critters are out. Every one of them. I owe you, kid. Cinderreach owes you."),
    ("professor", "(over the radio) Pyrrhosk... I never thought I'd hear one breathe. Are you all right? Good. Then listen."),
    ("professor", "Lys, the Warden on Lanternmire, wrote to me this morning. The fog there won't lift, and she hears something calling in it every night."),
    ("professor", "Two Primals stirring in one week. That's not chance. Take the ferry from Cinder Pier. I'll meet you there when I can."),
)
TRAINERS["pyrrhosk_t6"] = {"name": "Pyrrhosk", "sprite": "", "team": [["pyrrhosk", 20]], "encounter": "pyrrhosk",
                           "boss_hp": 4.0, "boss_atk": 0.6, "arena": "lair_pyrrhosk", "arena_kind": "primal", "money": 0,
                           "intro": "The wall opens its eye! Hold on until Pyrrhosk settles!",
                           "tips": ["Don't try to win: survive until the timer runs out.", "Guard (G) and Fall back (B) keep your team standing."]}



# ================================================================ CHAPTER 2: LANTERNMIRE
# Story mode chapter 2 (story/dialogue/ch2_5.json c2_*), in order:
# Mire Landing -> Route 4 (boardwalks, fog) -> Lanternmire (c2_arrive) -> Lantern Hall: Lys (c2_lys_pre/post),
# then Rowan right there (c2_rowan_pre/post) -> on the boardwalk the lanterns are being stolen (c2_talon, grunts)
# -> Vesper in the ruin behind them (c2_vesper) -> the Accord warehouse (c2_morrowisp_pre, Morrowisp, c2_end)
# -> c2_next: north over the Canopy Bridge to Voltspire.

m = Map("mire_landing", "Mire Landing", 20, 14, "o", music="music_town", weather="fog", bg={"default": "route_forest"})
m.rect(8, 0, 4, 14, "B").rect(5, 3, 10, 3, "B").rect(3, 9, 6, 3, "B")
m.rect(0, 12, 20, 2, "~")
m.obj("crate", 5, 3).obj("crate", 14, 4)
m.sign(12, 2, "Mire Landing. North: Route 4 boardwalks to Lanternmire. Stay on the planks.")
m.link([(9, 0), (10, 0)], "route4", [(9, 46), (10, 46)], "up")
m.npc("mire_ferry", "npc_sunny", 11, 10, "left", "mire_ferry_talk")
m.npc("mire_bellkeeper", "villager", 4, 10, "right", "mire_bell_talk")
SCRIPTS["mire_ferry_talk"] = [scene("mire_ferry")]
DLG["mire_ferry"] = lines(("ferry", "I'll wait here for the bell. Lanternmire's up the boardwalks. Don't step off them. The bog keeps what it takes."))
SCRIPTS["mire_bell_talk"] = [scene("mire_bell")]
DLG["mire_bell"] = lines(
    ("villager", "I ring the bell so boats can find the landing. Lately something in the fog rings back."),
    ("villager", "Not a bell. A hum. Like a lullaby somebody forgot the words to."),
)

m = Map("route4", "Route 4 · Mirewood Boardwalks", 22, 48, "o", enc="route4", weather="fog",
        bg={"reeds": "route_forest", "default": "route_forest"})
m.rect(9, 40, 2, 8, "B").rect(4, 34, 7, 2, "B").rect(4, 24, 2, 11, "B").rect(4, 22, 12, 2, "B").rect(14, 10, 2, 13, "B")
m.rect(8, 8, 8, 2, "B").rect(8, 0, 2, 9, "B")
for (x, y, w, h) in [(11, 36, 6, 5), (6, 26, 6, 5), (16, 14, 5, 7), (1, 12, 7, 6), (11, 2, 6, 5), (1, 40, 6, 4)]:
    m.rect(x, y, w, h, "u").rect(x + 1, y + 1, w - 2, h - 2, "e")
m.rect(2, 13, 5, 1, "B").rect(6, 15, 8, 1, "B")   # side planks into the reed beds
m.rect(12, 7, 1, 1, "B").rect(7, 41, 2, 1, "B")
m.trees("tree", [(17, 30), (1, 30), (18, 5), (1, 3), (18, 44), (13, 26)])
m.sign(11, 45, "Route 4. Mirewood Boardwalks. North: Lanternmire. Critters hide in the reed beds.")
m.link([(9, 47), (10, 47)], "mire_landing", [(9, 1), (10, 1)], "down")
m.link([(8, 0), (9, 0)], "lanternmire", [(15, 26), (16, 26)], "up")
m.trainer("r4_mystic", "Mystic Faye", "npc_mystic", 5, 30, "down", [["wisplet", 16], ["gloomoth", 17]], 510,
          "The fog speaks to those who listen. Today it says: battle the stranger.",
          "The fog... is laughing at me now.", sight=4)
m.trainer("r4_bug", "Bug Catcher Lin", "npc_kid", 14, 18, "left", [["gloomoth", 16], ["ambersting", 17]], 480,
          "The moths here glow in the fog! Want to see one up close? REALLY close?",
          "Aww. My moths need a rest.", sight=4)
m.trainer("r4_fisher", "Fisher Nell's Cousin Bo", "npc_tide", 9, 8, "down", [["finnip", 17], ["shellguard", 17], ["tidecaller", 18]], 540,
          "Nothing bites in this fog. Except me. I bite back at battles!",
          "Hah. Bested. Tell Nell her cousin says hi.", sight=3)
m.trainer("r4_grunt", "Team Talon Grunt", "talon_grunt", 5, 22, "right", [["raptling", 17], ["gloomoth*", 17]], 520,
          lines(("talon_grunt", "Lanternmire's off-limits tonight! Talon business! ...I mean, swamp gas. Very dangerous swamp gas.")),
          lines(("talon_grunt", "Fine! But the Commander's in town. You'll see.")), sight=5, forced=True)
m.npc("r4_ranger", "npc_blaze", 8, 35, "up", "r4_ranger_talk")
SCRIPTS["r4_ranger_talk"] = [scene("r4_ranger")]
DLG["r4_ranger"] = lines(("ranger", "Ghost critters come out after dark here. If you want a Wisplet, the reed beds at night are your best bet."))
ENC["route4"] = {
    "max_wild": 3, "grass_chance": 0.13, "roam_tiles": ["boardwalk", "mud"],
    "grass": [wild("gloomoth", 15, 18, 25), wild("wisplet", 15, 18, 20, "night"), wild("thornbeast", 16, 18, 10), wild("mossback", 15, 17, 20, "day"),
              wild("ambersting", 16, 18, 10), wild("puddlefin", 15, 17, 8), wild("spectrail", 17, 19, 3, "night"),
              wild("thornlet", 15, 17, 15), wild("mosslet", 15, 16, 12, "day"), wild("glimmite", 16, 18, 8, "night"), wild("coralit", 16, 18, 5)],
    "roam": [wild("mossback", 15, 17, 30, "day"), wild("gloomoth", 15, 18, 25), wild("wisplet", 15, 17, 25, "night")],
    "water": [dict(wild("puddlefin", 15, 18, 40), rod=1), dict(wild("tidecaller", 17, 20, 15), rod=2), dict(wild("leviawave", 24, 28, 3, "night"), rod=3)],
    "fish_miss": 0.25,
}

m = Map("lanternmire", "Lanternmire", 34, 28, "o", music="music_town", weather="fog", bg={"default": "town_square"})
m.rect(15, 18, 2, 10, "B").rect(3, 16, 28, 2, "B").rect(15, 3, 2, 14, "B").rect(3, 9, 12, 2, "B").rect(17, 9, 14, 2, "B")
m.rect(2, 2, 7, 6, "u").rect(24, 2, 8, 6, "u").rect(2, 19, 8, 6, "u").rect(22, 19, 9, 6, "u")
m.rect(4, 7, 2, 2, "B").rect(27, 7, 2, 2, "B").rect(5, 18, 1, 1, "B").rect(26, 18, 1, 1, "B")
m.rect(31, 9, 3, 2, "B").rect(20, 0, 2, 9, "B")
m.rect(13, 7, 6, 2, "B")
m.obj("lantern_hall", 12, 4, 8, 3, door=[15, 6])         # Lantern Hall
m.obj("heal_lodge", 2, 3, 6, 3, door=[4, 5], interact={"script": "lodge_heal"})
m.obj("outfitter", 25, 3, 5, 3, door=[27, 5])
m.obj("stilt_house", 3, 20, 5, 2, door=[5, 21])
m.obj("stilt_house", 23, 20, 5, 2, door=[26, 21])
for (x, y) in [(10, 12), (21, 12), (10, 14), (21, 14)]:
    m.rect(x, y, 1, 1, "B")
m.obj("crate", 20, 17).obj("crate", 21, 17).obj("crate", 11, 17)   # festival lantern crates
m.sign(17, 25, "Lanternmire. Village of lanterns. The festival is postponed until the fog lifts.")
m.sign(13, 7, "Lantern Hall. Warden: Mystic Lys.")
m.sign(30, 11, "East: the Accord warehouse. Gilded Accord property.")
m.sign(2, 11, "West: the old Lantern Ruins. Mind the loose stones.")
m.link([(15, 27), (16, 27)], "route4", [(8, 1), (9, 1)], "down")
m.link([(33, 9), (33, 10)], "accord_warehouse", [(1, 7), (1, 8)], "right")
m.rect(0, 9, 3, 2, "B")
m.link([(0, 9), (0, 10)], "lantern_ruins", [(16, 7), (16, 8)], "left")
m.warp(15, 6, script="lantern_hall_door")
m.warp(20, 0, script="canopy_gate").warp(21, 0, script="canopy_gate")
m.sign(22, 2, "North: the Canopy Bridge to Voltspire.")
m.warp(4, 5, script="lodge_heal_door")
m.warp(27, 5, script="mire_mart_door")
m.warp(5, 21, script="mire_house_a")
m.warp(26, 21, script="mire_house_b")
m.npc("lys_town", "lys", 16, 22, "down", "c2_arrive_go", unless="c2_arrived")
m.npc("m_lantern_girl", "lass", 20, 15, "down", "m_lantern_girl_talk", wander=1)
m.npc("m_elder", "villager", 8, 10, "down", "m_elder_talk")
m.npc("m_kid", "npc_kid", 25, 16, "down", "m_kid_talk", wander=2)
m.npc("grunt_mire_a", "talon_grunt", 19, 17, "left", hidden=True)
m.npc("grunt_mire_b", "talon_grunt", 22, 16, "left", hidden=True)
m.npc("vesper_mire", "vesper", 4, 10, "right", hidden=True)
m.trigger(14, 23, 4, 1, "c2_arrive_go", unless="c2_arrived")
m.trigger(14, 16, 4, 1, "c2_talon_go", cond="badge3", unless="lanterns_saved")
SCRIPTS["canopy_gate"] = [if_flag("ch2_done", [{"cmd": "warp", "map": "route5", "pos": [10, 58], "facing": "up"}],
                                  [say("narrator", "The bridge gate is chained shut. A sign: 'Closed while the fog lasts. — Lanternmire Council'"), {"cmd": "push", "dir": "down"}])]
SCRIPTS["c2_arrive_go"] = [scene("c2_arrive"), flag("c2_arrived"), {"cmd": "hide", "npc": "lys_town"}, {"cmd": "save"}]
SCRIPTS["mire_mart_door"] = [say("merchant", "Lanternmire Supplies. Lantern oil's sold out, but the charms are fresh."), {"cmd": "shop"}]
SCRIPTS["mire_house_a"] = [scene("mire_house_a")]
DLG["mire_house_a"] = lines(
    ("villager", "Every lantern at the festival carries the name of someone the fog took. My father's is the blue one."),
    ("villager", "If the fog lifts this year, I'll light it myself."),
)
SCRIPTS["mire_house_b"] = [if_flag("ch2_done", [scene("mire_house_b_after")], [scene("mire_house_b")])]
DLG["mire_house_b"] = lines(("villager", "A Gilded Accord man came round collecting 'stray ghost critters' in crates. Said it was for their safety. Crates don't look safe to me."))
DLG["mire_house_b_after"] = lines(("villager", "The ghosts came home on their own last night. Every crate was empty by morning. Strange, and lovely."))
SCRIPTS["m_lantern_girl_talk"] = [if_flag("ch2_done", [scene("m_lantern_girl_after")], [scene("m_lantern_girl")])]
DLG["m_lantern_girl"] = lines(("lass", "I made a lantern this year! It's shaped like a Wisplet. If the festival ever happens, I'll show you."))
DLG["m_lantern_girl_after"] = lines(("lass", "The festival's tonight! Look, my Wisplet lantern is lit! Thank you, thank you!"))
SCRIPTS["m_elder_talk"] = [scene("m_elder")]
DLG["m_elder"] = lines(
    ("villager", "The Lantern Mother guards the lost, they say. She carries their lights on her wings."),
    ("villager", "If she's restless, something has taken what she loves. That's what the old songs say."),
)
SCRIPTS["m_kid_talk"] = [scene("m_kid")]
DLG["m_kid"] = lines(("kid", "Lys can see in the fog! Well, she says she can HEAR in the fog. Her critters are impossible to hit!"))
SCRIPTS["lantern_hall_door"] = [if_flag("c2_arrived", [{"cmd": "warp", "map": "lantern_hall", "pos": [7, 16], "facing": "up"}],
                                        [say("narrator", "The hall is dark. A note says the Warden is down by the boardwalk.")])]

m = Map("lantern_hall", "Lantern Hall", 16, 18, "B", music="music_town", outdoor=False, weather="fog", bg={"default": "sanctum_spirit"})
m.border("X").rect(1, 1, 14, 1, "X")
m.rect(1, 2, 2, 13, "o").rect(13, 2, 2, 13, "o").rect(4, 6, 3, 1, "o").rect(9, 10, 3, 1, "o")
m.rect(7, 17, 2, 1, "m")
m.link([(7, 17), (8, 17)], "lanternmire", [(15, 7), (16, 7)], "down")
m.npc("lys_gym", "lys", 7, 2, "down", "lys_talk")
m.npc("rowan_hall", "rowan", 8, 4, "down", hidden=True)
m.trainer("lg_medium", "Medium Rhea", "npc_mystic", 4, 12, "right", [["wisplet", 18], ["mindmote", 18]], 560,
          "Lys taught us to fight by listening. Can you hear my critters coming?",
          "I heard you coming. I just couldn't stop you.", sight=3)
m.trainer("lg_lamplighter", "Lamplighter Sev", "npc_camper", 11, 8, "left", [["gloomoth", 18], ["psypup", 19]], 580,
          "Every lamp in this hall is lit by hand. My critters are just as patient. Mostly.",
          "Out like a candle. Go on. She's expecting you.", sight=3)
SCRIPTS["lys_talk"] = [if_flag("badge3", [scene("lys_after")], [
    scene("c2_lys_pre"), battle("lys", "warden"),
    won([{"cmd": "show", "npc": "rowan_hall"}, scene("c2_lys_post"), {"cmd": "badge", "name": "Lantern Badge"}, flag("badge3"),
         {"cmd": "give", "item": "dusk_lantern"}, scene("lys_gift"),
         scene("c2_rowan_pre"), battle("rowan_c2_adv", "rival", lose_ok=True), scene("c2_rowan_post"),
         {"cmd": "hide", "npc": "rowan_hall"}, scene("lys_after_rowan"), {"cmd": "heal"}, {"cmd": "save"}],
        [scene("lys_lost")])])]
DLG["lys_gift"] = lines(("lys", "Take this Dusk Lantern too. Ghost critters change when they hold one up to the dark."))
DLG["lys_lost"] = lines(("lys", "The fog hid them from you. Listen for them next time, not just look."))
DLG["lys_after_rowan"] = lines(("lys", "That boy's critter was frightened of him. ...Something is very wrong out there. Listen. Do you hear shouting by the boardwalk?"))
DLG["lys_after"] = lines(("lys", "The Lantern Mother is calmer now. I still hear her at night, but now she's humming."))
TRAINERS["lys"] = {"name": "Warden Lys", "sprite": "lys", "portrait": "lys",
                   "team": [["wisplet", 19], ["gloomoth", 20], ["mindmote", 20], ["phantomask", 22]],
                   "arena": "sanctum_spirit", "arena_kind": "warden", "money": 2200,
                   "styles": [[0.5, "guard"], [0.3, "balanced"]]}
TRAINERS["rowan_c2_adv"] = {"name": "{rival}", "sprite": "rowan", "portrait": "rowan", "title": "Your rival",
                            "team": [["stormhawk*", 21], ["rival_starter", 22], ["zapcoil", 20], ["tidecaller", 20]],
                            "forced": True, "arena_kind": "rival", "money": 1800, "arena": "sanctum_spirit"}

SCRIPTS["c2_talon_go"] = [
    {"cmd": "show", "npc": "grunt_mire_a"}, {"cmd": "show", "npc": "grunt_mire_b"}, scene("c2_talon"),
    battle("talon_lanterns_adv", "talon", lose_ok=True),
    won([{"cmd": "hide", "npc": "grunt_mire_a"}, {"cmd": "hide", "npc": "grunt_mire_b"}, flag("lanterns_saved"),
         {"cmd": "warp", "map": "lantern_ruins", "pos": [14, 8], "facing": "left"}],
        [scene("c2_talon_retry")]),
]
DLG["c2_talon_retry"] = lines(("lys", "They're loading the crates! Patch up your team, quickly. I'll hold them here as long as I can."))
TRAINERS["talon_lanterns_adv"] = {"name": "Team Talon Grunts", "sprite": "talon_grunt", "doubles": True, "forced": True,
                                  "team": [["gloomoth*", 20], ["wisplet", 19], ["phantomask", 20], ["seermoth", 21]],
                                  "arena_kind": "talon", "money": 1200}

m = Map("lantern_ruins", "Lantern Ruins", 18, 14, "s", music="music_route", outdoor=True, weather="fog", bg={"default": "sanctum_spirit"})
m.border("Z", gaps={(17, 7), (17, 8)})
m.rect(1, 1, 16, 2, "Z").rect(3, 5, 2, 2, "Z").rect(13, 4, 2, 2, "Z").rect(6, 10, 6, 1, "Z").rect(2, 10, 1, 3, "e").rect(14, 10, 3, 3, "e")
m.obj("rock", 8, 4).obj("rock", 10, 7)
m.link([(17, 7), (17, 8)], "lanternmire", [(1, 9), (1, 10)], "right")
m.npc("vesper_ruins", "vesper", 7, 5, "right", unless="c2_vesper_seen")
m.trigger(12, 6, 1, 4, "c2_vesper_go", unless="c2_vesper_seen")
m.obj("sign", 9, 3, interact={"text": "Carvings cover the wall: three huge beasts with long tails stand around a crowned peak. The charcoal is still fresh where someone took a rubbing."})
SCRIPTS["c2_vesper_go"] = [scene("c2_vesper"), flag("c2_vesper_seen"), {"cmd": "hide", "npc": "vesper_ruins"}, scene("c2_after_vesper"), {"cmd": "save"}]
SCRIPTS["c2_vesper_return"] = SCRIPTS["c2_vesper_go"]
DLG["c2_after_vesper"] = lines(("lys", "(running up) She's gone? ...The crates. Some of them were stamped with the Accord crest. They came from the warehouse east of town."))
ENC["lantern_ruins"] = {"max_wild": 0, "grass_chance": 0.12,
                        "grass": [wild("wisplet", 18, 20, 40), wild("gloomoth", 18, 20, 30), wild("spectrail", 19, 21, 10, "night"), wild("glimmite", 18, 20, 15, "night"), wild("echo", 30, 30, 1, "night")]}
MAPS["lantern_ruins"].d["encounters"] = "lantern_ruins"

m = Map("accord_warehouse", "Accord Warehouse", 20, 16, "M", music="music_route", outdoor=False, weather="fog", bg={"default": "sanctum_spirit"})
m.border("N", gaps={(0, 7), (0, 8)})
m.rect(1, 1, 18, 1, "N")
for (x, y) in [(3, 3), (4, 3), (8, 3), (12, 4), (13, 4), (16, 3), (3, 12), (4, 12), (15, 11), (16, 12)]:
    m.obj("crate", x, y)
m.link([(0, 7), (0, 8)], "lanternmire", [(32, 9), (32, 10)], "left")
m.npc("lys_wh", "lys", 6, 8, "right", **{"if": "c2_vesper_seen", "unless": "ch2_done"})
m.trigger(9, 5, 1, 7, "c2_morrowisp_go", cond="c2_vesper_seen", unless="ch2_done")
m.trigger(3, 6, 1, 4, "warehouse_locked", unless="c2_vesper_seen")
SCRIPTS["warehouse_locked"] = [say("narrator", "Rows of crates stamped with a gold crest. Something inside them hums. You should see what's going on in town first."),
                               {"cmd": "warp", "map": "lanternmire", "pos": [31, 9], "facing": "left"}]
SCRIPTS["c2_morrowisp_go"] = [
    scene("c2_morrowisp_pre"),
    battle("morrowisp_adv", "primal", lose_ok=True),
    won([scene("c2_end"), {"cmd": "give_critter", "id": "morrowisp", "level": 24}, flag("ch2_done"),
         {"cmd": "hide", "npc": "lys_wh"}, scene("c2_next"), {"cmd": "heal"}, {"cmd": "save"}],
        [scene("c2_morrowisp_retry")]),
]
DLG["c2_morrowisp_retry"] = lines(("lys", "She took them back into the fog! Quickly, heal your team. She'll come again, and the little ones need you."))
DLG["c2_next"] = lines(
    ("lys", "The festival will happen after all. Thanks to you. And her."),
    ("professor", "(over the radio) I heard. Two Primals calmed in two weeks. You're making an old researcher very proud, and very nervous."),
    ("professor", "That 'Accord business' your rival mentioned... I need to see it with my own eyes. Meet me in Voltspire."),
    ("lys", "The Canopy Bridge starts at the north end of town. It's a long walk over the treetops. Ranger Tobi keeps the far end."),
)
TRAINERS["morrowisp_adv"] = {"name": "Morrowisp", "sprite": "", "team": [["morrowisp", 26]], "encounter": "morrowisp",
                             "boss_hp": 3.0, "boss_atk": 0.35, "protect": [["wisplet", 22], ["wisplet", 22], ["wisplet", 22]],
                             "arena": "sanctum_spirit", "arena_kind": "primal", "money": 0,
                             "intro": "Lanterns drift out of the fog... Keep the three Wisplets safe!",
                             "tips": ["Protect the three Wisplets until the timer runs out.", "The Lantern Mother hides in the fog at first: watch for her lanterns."]}



# ================================================================ CHAPTER 3: VOLTSPIRE
# Story mode chapter 3 (ch2_5.json c3_*), in order:
# Route 5 Canopy Bridge -> Route 6 Storm Marsh -> Voltspire (c3_arrive, Tobi at the gate) -> Twins on the tower bridge (c3_twins)
# -> Turbine Hall: Tobi (c3_tobi_pre/post) -> that night, the Accord Tower with Rowan (c3_tower)
# -> Lightning Grove: the Storm Wing, the professor, Vesper (c3_stormwing, battle, c3_vesper_post)
# -> back in the city the turbines run wild: the roof (c3_engine, Fulgaron, c3_end) -> the harbour opens: ferry to Sandhollow.

m = Map("route5", "Route 5 · Canopy Bridge", 22, 60, "h", enc="route5", bg={"default": "route_forest"})
m.rect(10, 52, 2, 8, "k").rect(6, 44, 10, 8, ".").rect(9, 36, 2, 8, "k").rect(3, 28, 12, 8, ".").rect(13, 22, 2, 6, "k")
m.rect(10, 14, 10, 8, ".").rect(11, 6, 2, 8, "k").rect(6, 0, 10, 6, ".")
m.rect(7, 46, 4, 3, '"').rect(12, 48, 3, 3, '"').rect(4, 30, 4, 4, '"').rect(10, 31, 4, 3, '"').rect(15, 16, 4, 4, '"').rect(7, 1, 3, 3, '"')
m.trees("tree", [(6, 44), (14, 44), (3, 28), (13, 34), (10, 20), (18, 14), (6, 4), (14, 3)])
m.sign(12, 57, "Route 5 · Canopy Bridge. North: Route 6 and Voltspire. No running on the planks!")
m.link([(10, 59), (11, 59)], "lanternmire", [(20, 1), (21, 1)], "down")
m.rect(10, 0, 2, 1, ".")
m.link([(10, 0), (11, 0)], "route6", [(14, 38), (15, 38)], "up")
m.trainer("r5_birdkeeper", "Bird Keeper Sol", "npc_sunny", 8, 49, "right", [["pteryl", 21], ["hexowl", 22]], 600,
          "Up here, the birds see you long before you see them. So did I!",
          "My birds will have something to sing about now.", sight=4)
m.trainer("r5_ranger", "Ranger Quinn", "npc_blaze", 12, 30, "left", [["sparkit", 21], ["mossback", 21], ["stormhawk", 22]], 640,
          "Ranger Tobi has us patrolling the bridge. Patrolling means battling. That's the rule.",
          "Patrol's over. You can pass.", sight=5)
m.trainer("r5_kid", "Schoolkid Bex", "npc_kid", 16, 18, "left", [["voltmouse", 21], ["psypup", 21]], 560,
          "I'm walking home from school in a thunderstorm. Battling makes it less scary!",
          "Okay, still scary. But you're nice.", sight=3)
m.npc("r5_painter", "lass", 4, 33, "right", "r5_painter_talk")
SCRIPTS["r5_painter_talk"] = [scene("r5_painter")]
DLG["r5_painter"] = lines(("lass", "I paint the storm over Voltspire every day. It hasn't changed shape in a month. Storms are supposed to move."))
ENC["route5"] = {
    "max_wild": 3, "grass_chance": 0.12, "roam_tiles": ["grass", "grass2", "bridge"],
    "grass": [wild("pteryl", 20, 23, 25), wild("hexowl", 21, 24, 10, "night"), wild("sparkit", 20, 23, 20), wild("fernling", 20, 22, 15),
              wild("stormhawk", 22, 24, 8), wild("psypup", 21, 23, 8), wild("ambrix", 20, 22, 1),
              wild("zaplet", 20, 22, 15), wild("hexlet", 20, 22, 10, "night"), wild("fawnbloom", 20, 22, 10, "day")],
    "roam": [wild("pteryl", 20, 23, 30), wild("fernling", 20, 22, 30, "day"), wild("sparkit", 20, 23, 20)],
}

m = Map("route6", "Route 6 · Storm Marsh", 30, 40, ".", enc="route6", weather="storm", bg={"tallgrass": "route_grass", "default": "route_path"})
m.border("h", gaps={(14, 39), (15, 39), (14, 0), (15, 0)})
m.rect(14, 1, 2, 38, "=").rect(5, 20, 10, 2, "=")
m.rect(2, 4, 9, 6, '"').rect(18, 8, 9, 7, '"').rect(3, 24, 8, 7, '"').rect(19, 26, 8, 6, '"').rect(2, 33, 6, 4, "~").rect(22, 18, 5, 4, "~")
m.trees("pine", [(11, 3), (17, 3), (11, 14), (17, 22), (6, 16), (25, 35), (1, 13)])
m.sign(16, 37, "Route 6 · Storm Marsh. North: Voltspire. Lightning strikes often. Stay off the high ground.")
m.link([(14, 39), (15, 39)], "route5", [(10, 1), (11, 1)], "down")
m.link([(14, 0), (15, 0)], "voltspire", [(21, 36), (22, 36)], "up")
m.trainer("r6_engineer", "Accord Engineer Pike", "npc_camper", 16, 30, "left", [["voltmouse", 23], ["sparkit*", 23]], 700,
          "Lightning harvesting is perfectly safe! Our forced... I mean, FOCUSED critters say so!",
          "Ow. You won't tell my manager, right?", sight=4, forced=True)
m.trainer("r6_swimmer", "Swimmer Dara", "npc_tide", 8, 21, "right", [["tidecaller", 23], ["puddlefin", 22]], 650,
          "The marsh flooded so much I can swim to work now! Battle?",
          "Splash! Back to the water for me.", sight=4)
m.trainer("r6_grunt", "Team Talon Grunt", "talon_grunt", 13, 10, "right", [["raptling", 23], ["zapcoil", 24]], 700,
          lines(("talon_grunt", "Voltspire's busy tonight. Turn back! ...Please? The Commander scares me more than you.")),
          lines(("talon_grunt", "She's going to make me count crates for a week.")), sight=4)
ENC["route6"] = {
    "max_wild": 4, "grass_chance": 0.13, "roam_tiles": ["grass", "grass2"],
    "grass": [wild("voltmouse", 22, 25, 25), wild("sparkit", 22, 24, 15), wild("zapcoil", 23, 25, 10), wild("thunderox", 25, 26, 3),
              wild("mossback", 22, 24, 20), wild("raptling", 22, 25, 12, "night"), wild("shadewraith", 23, 25, 8, "night"),
              wild("zaplet", 22, 24, 12), wild("coralit", 22, 24, 8)],
    "roam": [wild("voltmouse", 22, 25, 30), wild("mossback", 22, 24, 25, "day"), wild("fernling", 22, 24, 20)],
    "water": [dict(wild("puddlefin", 22, 25, 40), rod=1), dict(wild("tidecaller", 23, 26, 20), rod=2), dict(wild("zapcoil", 24, 26, 10, "night"), rod=2)],
    "fish_miss": 0.2,
}

m = Map("voltspire", "Voltspire", 44, 38, "p", music="music_town", weather="storm", bg={"default": "town_square"})
m.border("N", gaps={(21, 37), (22, 37), (36, 0), (37, 0)})
m.rect(21, 20, 2, 17, "=").rect(3, 19, 38, 2, "=").rect(36, 1, 2, 18, "=").rect(8, 8, 2, 11, "=").rect(28, 8, 2, 11, "=")
m.rect(1, 29, 14, 8, "~").rect(4, 27, 2, 4, "k").rect(10, 27, 2, 5, "k").rect(4, 26, 8, 1, "k").rect(7, 21, 2, 5, "=")
m.rect(13, 8, 11, 2, "k").rect(19, 7, 1, 1, "=")      # the tower bridge
m.obj("turbine_hall", 4, 4, 8, 3, door=[8, 6])
m.obj("accord_tower", 18, 4, 3, 3, door=[19, 6])
m.obj("heal_lodge", 30, 22, 6, 3, door=[32, 24], interact={"script": "lodge_heal"})
m.obj("outfitter", 33, 9, 5, 3, door=[35, 11])
m.obj("fossil_museum", 25, 9, 6, 3, door=[28, 11])
m.obj("strata_tower", 38, 26, 5, 3, door=[40, 28])
m.obj("city_house", 15, 23, 3, 2, door=[16, 24])
m.obj("city_house", 25, 23, 3, 2, door=[26, 24])
m.obj("city_house", 15, 13, 3, 2, door=[16, 14])
m.obj("windmill", 1, 12, 4, 3)
m.rect(37, 26, 1, 3, "p")
m.sign(24, 35, "Voltspire. City of turbines. Harbour closed until the storm passes.")
m.sign(10, 7, "Turbine Hall. Warden: Ranger Tobi.")
m.sign(21, 7, "The Gilded Accord. Voltspire Headquarters. Visitors by appointment.")
m.sign(32, 12, "Voltspire Fossil Museum. Bring us your fossils!")
m.sign(39, 25, "The Strata Tower. Battle your way up the layers.")
m.sign(34, 1, "North: the Lightning Grove.")
m.link([(21, 37), (22, 37)], "route6", [(14, 1), (15, 1)], "down")
m.warp(36, 0, script="grove_gate").warp(37, 0, script="grove_gate")
m.warp(8, 6, script="turbine_hall_door")
m.warp(19, 6, script="accord_tower_door")
m.warp(32, 24, script="lodge_heal_door")
m.warp(35, 11, script="volt_mart_door")
m.warp(28, 11, script="museum_door")
m.warp(40, 28, script="strata_door")
m.warp(16, 24, script="volt_house_a")
m.warp(26, 24, script="volt_house_b")
m.warp(16, 14, script="volt_house_c")
m.npc("tobi_town", "tobi", 22, 33, "down", "c3_arrive_go", unless="c3_arrived")
m.npc("v_ferry", "npc_sunny", 6, 25, "down", "volt_ferry_talk")
m.npc("v_worker", "npc_camper", 26, 17, "down", "v_worker_talk", wander=2)
m.npc("v_lass", "lass", 12, 20, "down", "v_lass_talk", wander=3)
m.npc("v_old", "villager", 31, 15, "left", "v_old_talk")
m.trigger(20, 34, 4, 1, "c3_arrive_go", unless="c3_arrived")
m.d["trainers"].append({"id": "volt_twins", "name": "Twins Ada & Eli", "sprite": "npc_kid", "at": [14, 8], "facing": "right", "sight": 4,
                        "doubles": True, "team": [["voltmouse", 24], ["voltmouse*", 24], ["zapcoil", 25], ["sparkit", 23]],
                        "intro": "c3_twins", "defeat": "volt_twins_defeat", "money": 900, "forced": True})
DLG["volt_twins_defeat"] = lines(("twins_ae", "ADA: We lost! ELI: At the same time! BOTH: ...Go on, then. The tower's that way."))
SCRIPTS["c3_arrive_go"] = [scene("c3_arrive"), flag("c3_arrived"), {"cmd": "hide", "npc": "tobi_town"}, {"cmd": "save"}]
SCRIPTS["volt_mart_door"] = [say("merchant", "Voltspire Megamart! Storm Shards, tonics, charms. Everything powered by lightning, prices powered by the Accord."), {"cmd": "shop"}]
SCRIPTS["strata_door"] = [{"cmd": "strata_tower"}]
SCRIPTS["volt_house_a"] = [scene("volt_house_a")]
DLG["volt_house_a"] = lines(("villager", "Our lights flicker every time the turbines spin up. The Accord says it's normal. Nothing about this storm is normal."))
SCRIPTS["volt_house_b"] = [if_flag("ch3_done", [scene("volt_house_b_after")], [scene("volt_house_b")])]
DLG["volt_house_b"] = lines(("villager", "My son works at the tower. He came home last week and wouldn't talk about the top floor. Just kept washing his hands."))
DLG["volt_house_b_after"] = lines(("villager", "My son quit the Accord this morning. He's sleeping properly for the first time in months."))
SCRIPTS["volt_house_c"] = [scene("volt_house_c")]
DLG["volt_house_c"] = lines(("kid", "Have you been up the Strata Tower? Every floor is a different layer of rock, and every floor the trainers get tougher!"))
SCRIPTS["v_worker_talk"] = [scene("v_worker")]
DLG["v_worker"] = lines(("miner", "I fix turbines. Or I did. The new Accord ones won't let anyone near them. They hum at night like something's trapped inside."))
SCRIPTS["v_lass_talk"] = [scene("v_lass")]
DLG["v_lass"] = lines(("lass", "The Twins on the tower bridge won't let anyone past. They battle at the same time. It's so unfair. And so cool."))
SCRIPTS["v_old_talk"] = [scene("v_old")]
DLG["v_old"] = lines(("villager", "The museum lady can bring fossils back to life with a big humming machine. In my day we just put them on shelves."))
SCRIPTS["volt_ferry_talk"] = [if_flag("ch3_done",
                                      [scene("volt_ferry_go"), {"cmd": "warp", "map": "dune_landing", "pos": [10, 9], "facing": "up"}],
                                      [scene("volt_ferry_wait")])]
DLG["volt_ferry_wait"] = lines(("ferry", "Harbour's shut. Nobody sails into that storm. When it moves, I move."))
DLG["volt_ferry_go"] = lines(("ferry", "Clear skies! First in a month! Sandhollow, is it? Hold on, the sandstorm over there is worse than this ever was."),
                             ("narrator", "The ferry heads south-west. By evening the sea turns the colour of sand."))
# Chapter 6: Flint and Marla steal the revival machine (c5_dawn); it is returned in the epilogue.
SCRIPTS["museum_door"] = [if_flag("ch6_vesper_done", [if_flag("ch7_done", [scene("museum_hello")], [scene("museum_stolen")])], [scene("museum_hello")]),
                          {"cmd": "revive_fossils"}]
DLG["museum_stolen"] = lines(("local", "They took our new revival machine! On a forklift! ...Luckily the old one is still in the basement. It's slow and it smells of toast, but it works."))
DLG["museum_hello"] = lines(("local", "Welcome to the Voltspire Fossil Museum! Bring me a fossil and our revival machine will wake what's inside. Gently, of course."))
SCRIPTS["turbine_hall_door"] = [if_flag("c3_arrived", [{"cmd": "warp", "map": "turbine_hall_in", "pos": [7, 16], "facing": "up"}],
                                        [say("narrator", "The doors are locked. 'Out on storm watch. — Tobi'")])]
SCRIPTS["accord_tower_door"] = [if_flag("badge4", [if_flag("c3_tower_done", [say("narrator", "The tower doors are sealed. Accord security everywhere.")],
                                                           [{"cmd": "warp", "map": "accord_archive", "pos": [7, 12], "facing": "up"}])],
                                        [say("narrator", "A guard in a gold-trimmed uniform blocks the door. 'Appointments only.'")])]
SCRIPTS["grove_gate"] = [if_flag("c3_tower_done", [{"cmd": "warp", "map": "lightning_grove", "pos": [12, 22], "facing": "up"}],
                                 [say("narrator", "The north gate is locked. A sign: 'Lightning Grove closed. Accord Research Zone.'"), {"cmd": "push", "dir": "down"}])]

m = Map("turbine_hall_in", "Turbine Hall", 16, 18, "M", music="music_town", outdoor=False, weather="storm", bg={"default": "sanctum_storm"})
m.border("N").rect(1, 1, 14, 1, "N")
m.rect(3, 5, 4, 1, "N").rect(9, 9, 4, 1, "N").rect(3, 13, 3, 1, "N")
m.rect(7, 17, 2, 1, "m")
m.link([(7, 17), (8, 17)], "voltspire", [(8, 7), (9, 7)], "down")
m.npc("tobi_gym", "tobi", 7, 2, "down", "tobi_talk")
m.trainer("tg_guitar", "Rocker Jett", "npc_blaze", 4, 11, "right", [["voltmouse", 24], ["zapcoil", 25]], 750,
          "The turbines are my amps and the storm is my drummer! Let's ROCK!",
          "Feedback! Too much feedback!", sight=3)
m.trainer("tg_ranger", "Storm Ranger Ivo", "npc_camper", 11, 7, "left", [["stormhawk", 25], ["shellguard", 24]], 780,
          "Tobi's team chases storms for fun. You'll need to be quick to keep up.",
          "Quick hands, quick critters. Go on.", sight=3)
SCRIPTS["tobi_talk"] = [if_flag("badge4", [scene("tobi_after")], [
    scene("c3_tobi_pre"), battle("tobi", "warden"),
    won([scene("c3_tobi_post"), {"cmd": "badge", "name": "Turbine Badge"}, flag("badge4"), {"cmd": "give", "item": "storm_shard"},
         scene("tobi_gift"), {"cmd": "save"}], [scene("tobi_lost")])])]
DLG["tobi_gift"] = lines(("tobi", "And a Storm Shard. Some Electric critters change when they touch one."),
                         ("tobi", "Meet me at the Accord Tower doors when it's dark. Your rival's already there. He says he has a key card."))
DLG["tobi_lost"] = lines(("tobi", "Too slow, too slow! Rest up. The storm isn't going anywhere, sadly."))
DLG["tobi_after"] = lines(("tobi", "The harbour, the lighthouse and my hall. Three jobs, and finally a clear sky over all of them."))
TRAINERS["tobi"] = {"name": "Warden Tobi", "sprite": "tobi", "portrait": "tobi",
                    "team": [["stormhawk", 26], ["zapcoil", 26], ["tidecaller", 26], ["thunderox", 28]],
                    "arena": "sanctum_storm", "arena_kind": "warden", "money": 2800, "styles": [[0.6, "fight"], [0.3, "balanced"]]}

m = Map("accord_archive", "Accord Tower · Archive", 16, 14, "M", music="music_route", outdoor=False, bg={"default": "talon_summit"})
m.border("N").rect(1, 1, 14, 1, "N")
for x in (2, 5, 10, 13):
    m.obj("bookshelf", x, 2, 2, 1)
m.obj("computer", 7, 2, 2, 1).obj("crate", 2, 8).obj("crate", 13, 8)
m.rect(7, 13, 2, 1, "m")
m.link([(7, 13), (8, 13)], "voltspire", [(19, 7), (19, 7)], "down")
m.npc("rowan_archive", "rowan", 8, 6, "up", unless="c3_tower_done")
m.trigger(5, 8, 6, 1, "c3_tower_go", unless="c3_tower_done")
SCRIPTS["c3_tower_go"] = [scene("c3_tower"), flag("c3_tower_done"), {"cmd": "hide", "npc": "rowan_archive"}, scene("c3_tower_after"), {"cmd": "save"}]
DLG["c3_tower_after"] = lines(("rowan", "Page four. 'Lightning Grove, tonight.' The north gate. I've got the code. Move."))

m = Map("lightning_grove", "Lightning Grove", 26, 24, ".", enc="lightning_grove", weather="storm", bg={"default": "route_forest"})
m.border("h", gaps={(12, 23), (13, 23)})
m.rect(12, 8, 2, 15, "=").rect(8, 4, 10, 5, ",")
m.rect(2, 12, 7, 6, '"').rect(17, 12, 7, 6, '"')
m.trees("pine", [(3, 3), (20, 3), (2, 19), (21, 20), (16, 9), (7, 9)])
m.obj("tree", 11, 4, 4, 1)          # the lightning-split tree
m.link([(12, 23), (13, 23)], "voltspire", [(36, 1), (37, 1)], "down")
m.npc("professor_grove", "professor", 10, 6, "right", unless="c3_grove_done")
m.npc("vesper_grove", "vesper", 15, 6, "left", unless="c3_grove_done")
m.npc("rowan_grove", "rowan", 13, 9, "up", unless="c3_grove_done")
m.trigger(11, 11, 4, 1, "c3_grove_go", unless="c3_grove_done")
SCRIPTS["c3_grove_go"] = [
    scene("c3_stormwing"), battle("vesper_c3_adv", "talon", lose_ok=True), scene("c3_vesper_post"),
    flag("c3_grove_done"), {"cmd": "hide", "npc": "vesper_grove"}, {"cmd": "hide", "npc": "professor_grove"}, {"cmd": "hide", "npc": "rowan_grove"},
    scene("c3_grove_after"), {"cmd": "heal"}, {"cmd": "save"},
]
DLG["c3_grove_after"] = lines(("narrator", "Thunder cracks over the city behind you. Every turbine in Voltspire is spinning at once, faster and faster."),
                              ("professor", "The roof of the Turbine Hall! That's where the engines all connect. Hurry!"))
TRAINERS["vesper_c3_adv"] = {"name": "Commander Vesper", "sprite": "vesper", "portrait": "vesper", "title": "Team Talon Commander", "boss": True,
                             "team": [["voltwyrm*", 28], ["phantomask", 27], ["stormhawk*", 27], ["zapcoil", 27], ["cosmind", 29]],
                             "forced": True, "arena_kind": "talon", "money": 3000}
ENC["lightning_grove"] = {"max_wild": 0, "grass_chance": 0.14,
                          "grass": [wild("stormhawk", 24, 27, 25), wild("voltmouse", 24, 26, 25), wild("hexowl", 25, 27, 15, "night"),
                                    wild("thunderox", 26, 28, 8), wild("zapcoil", 24, 27, 20), wild("voltaros", 30, 30, 1)]}
MAPS["lightning_grove"].d["encounters"] = "lightning_grove"
SCRIPTS["turbine_hall_door"] = [if_flag("c3_grove_done", [if_flag("ch3_done", [{"cmd": "warp", "map": "turbine_hall_in", "pos": [7, 16], "facing": "up"}],
                                                                  [{"cmd": "warp", "map": "turbine_roof", "pos": [9, 14], "facing": "up"}])],
                                        [if_flag("c3_arrived", [{"cmd": "warp", "map": "turbine_hall_in", "pos": [7, 16], "facing": "up"}],
                                                 [say("narrator", "The doors are locked. 'Out on storm watch. — Tobi'")])])]

m = Map("turbine_roof", "Turbine Hall · Roof", 20, 16, "M", music="music_route", outdoor=True, weather="storm", bg={"default": "sanctum_storm"})
m.border("N").rect(1, 1, 18, 2, "N")
m.obj("machine", 4, 3, 3, 1).obj("machine", 13, 3, 3, 1).obj("machine", 8, 5, 3, 1)
m.rect(9, 15, 2, 1, "S")
m.link([(9, 15), (10, 15)], "voltspire", [(8, 7), (9, 7)], "down")
m.npc("professor_roof", "professor", 6, 10, "right", unless="ch3_done")
m.npc("rowan_roof", "rowan", 13, 10, "left", unless="ch3_done")
m.trigger(7, 8, 6, 1, "c3_roof_go", unless="ch3_done")
SCRIPTS["c3_roof_go"] = [
    scene("c3_engine"), battle("fulgaron_adv", "primal", lose_ok=True),
    won([scene("c3_end"), {"cmd": "give_critter", "id": "fulgaron", "level": 30}, flag("ch3_done"),
         {"cmd": "hide", "npc": "professor_roof"}, {"cmd": "hide", "npc": "rowan_roof"}, scene("c3_next"), {"cmd": "heal"}, {"cmd": "save"}],
        [scene("c3_roof_retry")]),
]
DLG["c3_roof_retry"] = lines(("professor", "The engine's still running! Heal up and try again. Fulgaron can't hold on much longer."))
DLG["c3_next"] = lines(
    ("rowan", "The plan named three fossils. They've got the Storm Wing. The files said the next dig is in Sandhollow."),
    ("professor", "The Desert Palace. The sandstorm there started the same week as everything else."),
    ("professor", "The harbour will open now the storm's gone. Take the first ferry south-west. I'll go back to Hearthmoor and read every note I ever made about Solenne."),
)
TRAINERS["fulgaron_adv"] = {"name": "Accord Engineers & Fulgaron", "sprite": "", "team": [["sparkit*", 27], ["thunderox", 28], ["voltmouse*", 27], ["fulgaron", 32]],
                            "encounter": "fulgaron", "boss_hp": 3.0, "boss_atk": 0.8, "arena": "sanctum_storm", "arena_kind": "primal", "money": 0,
                            "intro": "The engineers' forced goldens guard the engine... and Fulgaron is coming!",
                            "tips": ["Beat the engineers' critters before Fulgaron arrives.", "Lightning strikes the field: keep moving."]}



# ================================================================ CHAPTER 4: SANDHOLLOW
# Story mode chapter 4 (c4_*), in order: Dune Landing -> Route 7 Sea of Dunes -> Sandhollow (c4_arrive at the palace steps)
# -> Desert Palace: Mika (c4_mika_pre/post, Dynasty Badge), Talon Fossil in the palace annex
# -> the hideout under the palace: conveyors, grunts, Flint & Marla (c4_hideout/c4_fm_post), Vesper + Rowan (c4_vesper_pre/post)
# -> the vault: Hale (c4_hale), Sarcolith duo, c4_end -> c4_next: east across the sea to Wyrmrest.

m = Map("dune_landing", "Dune Landing", 20, 14, "s", music="music_town", weather="sandstorm", bg={"default": "route_path"})
m.rect(0, 12, 20, 2, "~").rect(8, 0, 4, 12, "d").rect(4, 9, 12, 3, "k")
m.obj("crate", 4, 8).obj("crate", 15, 8)
m.sign(12, 3, "Dune Landing. North: Route 7, the Sea of Dunes, and Sandhollow.")
m.link([(9, 0), (10, 0)], "route7", [(9, 42), (10, 42)], "up")
m.npc("dune_ferry", "npc_sunny", 11, 10, "left", "dune_ferry_talk")
SCRIPTS["dune_ferry_talk"] = [if_flag("ch4_done",
                                      [scene("dune_ferry_go"), {"cmd": "warp", "map": "wyrm_landing", "pos": [10, 9], "facing": "up"}],
                                      [scene("dune_ferry_wait")])]
DLG["dune_ferry_wait"] = lines(("ferry", "I'll wait. Nobody's sailing anywhere till that sandstorm makes up its mind."))
DLG["dune_ferry_go"] = lines(("ferry", "Wyrmrest? The dragon island? ...Fine. Keep your critters inside the boat. Dragons like shiny things."),
                             ("narrator", "The ferry heads east. Peaks of black stone rise out of the sea, and something huge circles above them."))

m = Map("route7", "Route 7 · Sea of Dunes", 24, 44, "d", enc="route7", weather="sandstorm", bg={"dunegrass": "route_path", "default": "route_path"})
m.border("Z", gaps={(9, 43), (10, 43), (11, 0), (12, 0)})
m.rect(9, 30, 2, 13, "s").rect(4, 28, 16, 2, "s").rect(17, 14, 2, 14, "s").rect(6, 12, 13, 2, "s").rect(11, 1, 2, 11, "s")
for (x, y, w, h) in [(2, 32, 6, 7), (13, 33, 8, 6), (3, 17, 10, 8), (19, 4, 4, 8), (2, 2, 7, 7)]:
    m.rect(x, y, w, h, "D")
m.obj("rock", 14, 20).obj("rock", 6, 26).obj("rock", 20, 30).obj("rock", 15, 6)
m.rect(13, 22, 2, 3, "x")
m.sign(11, 40, "Route 7 · Sea of Dunes. North: Sandhollow. Carry water. Carry two.")
m.link([(9, 43), (10, 43)], "dune_landing", [(9, 1), (10, 1)], "down")
m.link([(11, 0), (12, 0)], "sandhollow", [(15, 30), (16, 30)], "up")
m.trainer("r7_hiker", "Hiker Dov", "npc_camper", 12, 29, "left", [["pebblit", 29], ["gravelgolem", 30]], 900,
          "The sand's hot enough to cook on. My rocks love it. Let's go!",
          "Sunstroke. That's my excuse.", sight=4)
m.trainer("r7_ruin", "Ruin Maniac Pell", "npc_mystic", 18, 20, "left", [["talonyx", 30], ["spirolith", 29]], 960,
          "The palace rose out of the sand last month! I've been digging ever since! Fossil battle!",
          "My fossils need more dusting.", sight=4)
m.trainer("r7_grunt_a", "Team Talon Grunt", "talon_grunt", 8, 12, "down", [["raptling", 29], ["gravelgolem*", 30]], 900,
          lines(("talon_grunt", "This dune is CLOSED. By order of... the dune. Battle me!")),
          lines(("talon_grunt", "The palace is full of us anyway. Good luck!")), sight=4, forced=True)
m.trainer("r7_kid", "Sand Kid Ami", "npc_kid", 12, 4, "down", [["pebblit", 29], ["drakeling", 30]], 850,
          "I built a sand castle and a sandstorm ate it. I'm VERY angry. Battle!",
          "...I'll build another one.", sight=3)
m.npc("r7_trader", "merchant", 5, 29, "right", "r7_trader_talk")
SCRIPTS["r7_trader_talk"] = [say("merchant", "Water! Tonics! Charms that don't melt! Desert prices, sorry."), {"cmd": "shop"}]
ENC["route7"] = {
    "max_wild": 4, "grass_chance": 0.13, "roam_tiles": ["dune", "sand"], "cave_chance": 0.08,
    "grass": [wild("pebblit", 27, 30, 25), wild("drakeling", 28, 31, 12), wild("ambersting", 27, 29, 20), wild("rockram", 28, 30, 15),
              wild("cinderkit", 27, 30, 12, "day"), wild("shadewraith", 28, 31, 10, "night"), wild("terrix", 30, 32, 3)],
    "roam": [wild("pebblit", 27, 30, 40), wild("ambersting", 27, 29, 30)],
    "cave": [wild("talonyx", 28, 30, 20), wild("pebblit", 27, 29, 50), wild("gravelgolem", 29, 31, 20)],
}

m = Map("sandhollow", "Sandhollow", 34, 32, "s", music="music_town", weather="sandstorm", bg={"default": "town_square"})
m.border("Z", gaps={(15, 31), (16, 31)})
m.rect(15, 5, 2, 26, "=").rect(4, 18, 26, 2, "=").rect(10, 6, 14, 2, "=")
m.rect(2, 22, 10, 7, "~").rect(4, 21, 6, 1, "D")        # the oasis
m.trees("tree", [(2, 21), (11, 21), (2, 28)])
m.obj("desert_palace", 12, 3, 8, 4, door=[16, 6])    # the Desert Palace front (gets its own art later)
m.obj("heal_lodge", 22, 21, 6, 3, door=[24, 23], interact={"script": "lodge_heal"})
m.obj("outfitter", 26, 10, 5, 3, door=[28, 12])
m.obj("house", 4, 10, 5, 2, door=[6, 11])
m.obj("house", 21, 26, 5, 2, door=[23, 27])
m.obj("market_stall", 9, 14).obj("market_stall", 20, 14)
m.sign(17, 29, "Sandhollow. The palace came back. Mind the tourists.")
m.sign(21, 5, "The Desert Palace. Warden: Breeder Mika.")
m.link([(15, 31), (16, 31)], "route7", [(11, 1), (12, 1)], "down")
m.warp(16, 6, script="palace_door")
m.warp(24, 23, script="lodge_heal_door")
m.warp(28, 12, script="sand_mart_door")
m.warp(6, 11, script="sand_house_a")
m.warp(23, 27, script="sand_house_b")
m.npc("mika_town", "mika", 16, 9, "down", unless="c4_arrived")
m.npc("rowan_sand", "rowan", 18, 9, "down", unless="c4_arrived")
m.npc("s_tourist", "lass", 8, 19, "right", "s_tourist_talk", wander=3)
m.npc("s_digger", "npc_camper", 25, 17, "down", "s_digger_talk")
m.npc("s_elder", "villager", 13, 25, "left", "s_elder_talk")
m.trigger(14, 12, 4, 1, "c4_arrive_go", unless="c4_arrived")
SCRIPTS["c4_arrive_go"] = [scene("c4_arrive"), flag("c4_arrived"), {"cmd": "hide", "npc": "mika_town"}, {"cmd": "hide", "npc": "rowan_sand"},
                           scene("c4_arrive_after"), {"cmd": "save"}]
DLG["c4_arrive_after"] = lines(("rowan", "I'll scout the lower halls. Win your badge. If Mika lets you into the vault level, I'll be there."))
SCRIPTS["sand_mart_door"] = [say("merchant", "Sandhollow Bazaar! Charms, tonics, Dusk Lanterns, Fire Stones and more."), {"cmd": "shop"}]
SCRIPTS["sand_house_a"] = [scene("sand_house_a")]
DLG["sand_house_a"] = lines(("villager", "When the palace rose, the old stories came back with it. Three beasts, the first trainers, a golden crown. My grandmother used to sing them."))
SCRIPTS["sand_house_b"] = [if_flag("ch4_done", [scene("sand_house_b_after")], [scene("sand_house_b")])]
DLG["sand_house_b"] = lines(("villager", "Trucks with gold crests drive into the palace every night. The tour guides say it's 'restoration work'."))
DLG["sand_house_b_after"] = lines(("villager", "The trucks stopped coming. The sandstorm's thinning. You can see the stars again."))
SCRIPTS["s_tourist_talk"] = [scene("s_tourist")]
DLG["s_tourist"] = lines(("lass", "I came for the palace and got a sandstorm. Still worth it. The carvings move when the light changes!"))
SCRIPTS["s_digger_talk"] = [scene("s_digger")]
DLG["s_digger"] = lines(("miner", "The rocky ground on Route 7 hides fossils. Search the dark patches. The Voltspire museum will wake anything you dig up."))
SCRIPTS["s_elder_talk"] = [scene("s_elder")]
DLG["s_elder"] = lines(("villager", "Mika raised half the critters in this town. If a hatchling's sick, she carries it all night. She fights the same way: gently, and forever."))
SCRIPTS["palace_door"] = [if_flag("c4_arrived", [{"cmd": "warp", "map": "desert_palace", "pos": [11, 20], "facing": "up"}],
                                  [say("narrator", "The palace doors are guarded by two statues and a very serious tour guide.")])]

m = Map("desert_palace", "Desert Palace", 24, 22, "Z", music="music_town", outdoor=False, weather="none", bg={"default": "sanctum_stone"})
m.border("R", gaps={(11, 21), (12, 21)})
m.rect(1, 1, 22, 1, "R")
m.rect(1, 2, 22, 19, "s").rect(11, 2, 2, 20, "p")
m.rect(4, 6, 1, 10, "R").rect(19, 6, 1, 10, "R").rect(7, 12, 3, 1, "R").rect(14, 8, 3, 1, "R")
m.rect(1, 16, 3, 4, "x")    # the annex, sandy cave floor
m.link([(11, 21), (12, 21)], "sandhollow", [(16, 7), (16, 7)], "down")
m.npc("mika_gym", "mika", 11, 3, "down", "mika_talk")
m.npc("rowan_palace", "rowan", 13, 3, "down", hidden=True)
m.trainer("dp_breeder", "Breeder Tamsin", "lass", 7, 10, "right", [["drakeling", 31], ["rockram", 31]], 980,
          "Mika taught me: raise them right and they'll fight right!",
          "I'll raise them righter.", sight=3)
m.trainer("dp_guide", "Tour Guide Oren", "npc_camper", 16, 14, "left", [["gravelgolem", 32], ["ambersting", 32], ["terrix", 32]], 1000,
          "On your left, a very old wall. On your right, a battle!",
          "And that concludes the tour.", sight=3)
m.obj("crate", 2, 17, interact={"script": "talon_fossil_pickup"}, hide_flag="got_talon_fossil")
m.obj("sign", 21, 3, interact={"text": "A carving: the first trainers stand in a ring around a golden giant. Three beasts lie at their feet, asleep."})
SCRIPTS["talon_fossil_pickup"] = [scene("talon_fossil_found"), {"cmd": "give", "item": "talon_fossil"}, flag("got_talon_fossil"), {"cmd": "hide_self"}]
DLG["talon_fossil_found"] = lines(("narrator", "Under a cracked jar, half buried in sand: a stone claw, curled like it's still holding on to something."),
                                  ("narrator", "You got the Talon Fossil! The Voltspire museum can wake it."))
SCRIPTS["mika_talk"] = [if_flag("badge5", [scene("mika_after")], [
    scene("c4_mika_pre"), battle("mika", "warden"),
    won([scene("c4_mika_post"), {"cmd": "badge", "name": "Dynasty Badge"}, flag("badge5"), {"cmd": "give", "item": "verdant_seed"},
         scene("mika_gift"), {"cmd": "heal"}, {"cmd": "save"}], [scene("mika_lost")])])]
DLG["mika_gift"] = lines(("mika", "Take a Verdant Seed too. Some critters bloom when they hold one."),
                         ("mika", "The stair behind my seat goes down to the old vault level. Your friend went down an hour ago. He hasn't come back."))
DLG["mika_lost"] = lines(("mika", "Rest them. Feed them. Then come back. I'll be here, I always am."))
DLG["mika_after"] = lines(("mika", "The hatchlings in the palace are sleeping through the night again. Thank you."))
TRAINERS["mika"] = {"name": "Warden Mika", "sprite": "mika", "portrait": "mika",
                    "team": [["gravelgolem", 32], ["drakeling", 31], ["rockram", 32], ["voltwyrm", 33], ["elderoak", 34]],
                    "arena": "sanctum_stone", "arena_kind": "warden", "money": 3400, "styles": [[0.5, "guard"], [0.4, "balanced"]]}
m.warp(11, 2, script="palace_stair").warp(12, 2, script="palace_stair")
SCRIPTS["palace_stair"] = [if_flag("badge5", [{"cmd": "warp", "map": "talon_hideout", "pos": [3, 18], "facing": "right"}],
                                   [say("narrator", "Mika sits in front of a sealed stair. She'll only move for someone who's earned it.")])]

m = Map("talon_hideout", "Talon Hideout", 34, 22, "M", music="music_route", outdoor=False, bg={"default": "talon_summit"})
m.border("N").rect(1, 1, 32, 1, "N")
m.rect(1, 17, 4, 3, "M")
# conveyor halls (metal with neon walls), three rooms left to right
m.rect(8, 2, 1, 16, "N").rect(18, 5, 1, 16, "N").rect(26, 2, 1, 14, "N")
m.rect(8, 10, 1, 2, "M").rect(18, 5, 1, 2, "M").rect(26, 14, 1, 2, "M")
for (x, y) in [(3, 4), (4, 4), (12, 3), (13, 3), (14, 3), (22, 18), (23, 18), (11, 16), (21, 10)]:
    m.obj("crate", x, y)
m.obj("machine", 28, 2, 3, 1)
m.obj("computer", 15, 7, 2, 1, interact={"text": "SHIPPING: Amber Heart (vault) -> Summit. Revival machine (museum) -> pending. Glacier Skull -> Rimeholt drill, Phase 3."})
m.warp(2, 19, script="hideout_exit")
SCRIPTS["hideout_exit"] = [{"cmd": "warp", "map": "desert_palace", "pos": [11, 3], "facing": "down"}]
m.trainer("th_grunt_a", "Team Talon Grunt", "talon_grunt", 6, 8, "down", [["raptling", 31], ["terrix*", 32]], 950,
          lines(("talon_grunt", "How did you get past the conveyor? It's supposed to be a TRAP!")),
          lines(("talon_grunt", "The trap was rented. Like everything else.")), sight=4, forced=True)
m.trainer("th_grunt_b", "Team Talon Grunt", "talon_grunt", 12, 12, "left", [["drakeling*", 32], ["gloomoth", 31], ["zapcoil", 31]], 960,
          lines(("talon_grunt", "This hall is mine! The boss said so! ...The boss's boss's assistant said so!")),
          lines(("talon_grunt", "I'll tell the assistant you were very rude.")), sight=4, forced=True)
m.trainer("th_scientist", "Accord Scientist Lowe", "npc_camper", 22, 8, "left", [["cosmind", 32], ["zapcoil*", 33]], 1100,
          "Forced Resonance is the future! A little pain now, perfect obedience forever!",
          "...My critter flinched when I raised my hand. It never used to do that.", sight=4, forced=True)
m.npc("flint_ho", "flint", 24, 12, "left", unless="c4_fm_done")
m.npc("marla_ho", "marla", 24, 13, "left", unless="c4_fm_done")
m.trigger(21, 11, 1, 4, "c4_hideout_go", unless="c4_fm_done")
m.npc("vesper_ho", "vesper", 30, 9, "left", unless="c4_vesper_done")
m.npc("rowan_ho", "rowan", 28, 10, "up", **{"if": "c4_fm_done", "unless": "c4_vesper_done"})
m.trigger(27, 7, 1, 6, "c4_vesper_go", cond="c4_fm_done", unless="c4_vesper_done")
m.npc("hale_ho", "hale", 30, 16, "up", **{"if": "c4_vesper_done", "unless": "ch4_done"})
m.trigger(28, 14, 4, 1, "c4_hale_go", cond="c4_vesper_done", unless="ch4_done")
SCRIPTS["c4_hideout_go"] = [
    scene("c4_hideout"), battle("flint_marla_c4", "talon", lose_ok=True),
    won([scene("c4_fm_post"), flag("c4_fm_done"), {"cmd": "hide", "npc": "flint_ho"}, {"cmd": "hide", "npc": "marla_ho"},
         {"cmd": "show", "npc": "rowan_ho"}, {"cmd": "save"}], [scene("c4_fm_retry")]),
]
DLG["c4_fm_retry"] = lines(("flint", "HA! Victory! In our own hideout! Marla, write that down!"), ("marla", "Writing. In pencil. They'll be back."))
SCRIPTS["c4_vesper_go"] = [
    scene("c4_vesper_pre"), battle("vesper_c4_adv", "talon", lose_ok=True),
    won([scene("c4_vesper_post"), flag("c4_vesper_done"), {"cmd": "hide", "npc": "vesper_ho"}, {"cmd": "show", "npc": "hale_ho"},
         {"cmd": "heal"}, {"cmd": "save"}], [scene("c4_vesper_retry")]),
]
DLG["c4_vesper_retry"] = lines(("rowan", "Get up. We're not done. Heal, and we go again. Together."))
SCRIPTS["c4_hale_go"] = [
    scene("c4_hale"), battle("sarcolith_adv", "primal", lose_ok=True),
    won([scene("c4_end"), {"cmd": "give_critter", "id": "sarcolith", "level": 36}, flag("ch4_done"),
         {"cmd": "hide", "npc": "hale_ho"}, {"cmd": "hide", "npc": "rowan_ho"}, scene("c4_next"), {"cmd": "heal"}, {"cmd": "save"},
         {"cmd": "warp", "map": "desert_palace", "pos": [11, 4], "facing": "down"}],
        [scene("c4_sarco_retry")]),
]
DLG["c4_sarco_retry"] = lines(("rowan", "The chains are still holding it! Heal, quick. I'm not leaving it down here like that."))
DLG["c4_next"] = lines(
    ("professor", "(over the radio) Rimeholt's bay froze solid overnight. No ferry can get in. Not from Sandhollow, not from anywhere."),
    ("professor", "Except one way: the old dragon routes. Wyrmrest's ice-breakers sail north every spring. If Odessa lends you a boat, you can reach the glacier."),
    ("rowan", "Wyrmrest. Mum used to say the dragons there won't let anyone with a forced critter land."),
    ("rowan", "...My wristband's gone, but Stormwing still wears the Accord's gold band. It comes off before we land. If I can't win without it, I'll learn."),
    ("narrator", "The ferry at Dune Landing can take you east to Wyrmrest."),
)
TRAINERS["flint_marla_c4"] = {"name": "Admins Flint & Marla", "sprite": "flint", "portrait": "flint", "doubles": True, "forced": True,
                              "team": [["blazeboar*", 33], ["seermoth", 32], ["rockram*", 33], ["gloomoth", 32]],
                              "arena_kind": "talon", "money": 2400}
TRAINERS["vesper_c4_adv"] = {"name": "Commander Vesper", "sprite": "vesper", "portrait": "vesper", "title": "Team Talon Commander", "boss": True,
                             "doubles": True, "forced": True, "partner": {"name": "{rival}", "team": [["stormhawk", 33], ["rival_starter", 34]]},
                             "team": [["voltwyrm*", 34], ["phantomask*", 33], ["titanshell", 34], ["gravelgolem*", 35]],
                             "arena_kind": "talon", "money": 3600}
TRAINERS["sarcolith_adv"] = {"name": "Accord-bound Sarcolith", "sprite": "", "team": [["sarcolith", 38]], "encounter": "sarcolith",
                             "boss_hp": 1.8, "boss_atk": 0.7, "allies": [["blazeboar", 34], ["stormhawk", 34]],
                             "arena": "sanctum_stone", "arena_kind": "primal", "money": 0,
                             "intro": "Sarcolith rises, chained to the Fuse Engine! Rowan fights at your side.",
                             "tips": ["Sarcolith guards most hits. Stun it, then strike.", "Rowan's critters fight with you: keep them standing."]}


# chapters 5 and 6 live in their own file to keep this one readable
exec(compile(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "islands_ch5_6.py"), encoding="utf-8").read(), "islands_ch5_6.py", "exec"))
exec(compile(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "islands_ch7_8.py"), encoding="utf-8").read(), "islands_ch7_8.py", "exec"))


# ================================================================ write + check
def _solid_grid(d):
    W, H = d["w"], d["h"]
    sol = [[bool(LEGEND.get(ch, ["", True])[1]) for ch in row] for row in d["tiles"]]
    for o in d["objects"]:
        x, y = o["at"]
        for yy in range(y, y + o["h"]):
            for xx in range(x, x + o["w"]):
                if 0 <= xx < W and 0 <= yy < H:
                    sol[yy][xx] = True
        if "door" in o:
            sol[o["door"][1]][o["door"][0]] = False
    return sol


def check(all_maps):
    problems = []
    try:
        from PIL import Image
        for mid, mm in MAPS.items():
            for o in mm.d["objects"]:
                f = os.path.join(ROOT, "game", "art", "world", o["sprite"] + ".png")
                if os.path.exists(f):
                    h = Image.open(f).size[1]
                    room = (o["at"][1] + o.get("h", 1)) * 16
                    if h - room > 24:
                        problems.append(f"{mid}: {o['sprite']} at {o['at']} sticks {h - room}px above the map; move it down")
    except ImportError:
        pass
    for c in _script_warps():
        if c["map"] not in all_maps:
            problems.append(f"a script warps to missing map {c['map']}")
        else:
            t = all_maps[c["map"]]
            if c["map"] in MAPS:
                ts = _solid_grid(t)
                x, y = c["pos"]
                if ts[y][x]:
                    problems.append(f"a script warps onto a blocked tile {c['map']} {c['pos']}")
    for mid, d in all_maps.items():
        if mid not in MAPS:
            continue
        rows = d["tiles"]
        if len(rows) != d["h"] or any(len(r) != d["w"] for r in rows):
            problems.append(f"{mid}: rows are not {d['w']}x{d['h']}")
            continue
        for r in rows:
            for ch in r:
                if ch not in LEGEND:
                    problems.append(f"{mid}: unknown tile '{ch}'")
        sol = _solid_grid(d)
        people = {tuple(n["at"]) for n in d["npcs"] + d["trainers"] if not n.get("hidden")}
        # warps land on walkable tiles of real maps
        for w in d["warps"]:
            if "to" in w:
                if w["to"] not in all_maps:
                    problems.append(f"{mid}: warp to missing map {w['to']}")
                    continue
                t = all_maps[w["to"]]
                ts = _solid_grid(t)
                x, y = w["pos"]
                if not (0 <= x < t["w"] and 0 <= y < t["h"]) or ts[y][x]:
                    problems.append(f"{mid}: warp {w['at']} lands on a blocked tile {w['to']} {w['pos']}")
        # reachability: from every arrival point, every warp and person must be reachable
        starts = [tuple(w["pos"]) for od in all_maps.values() for w in od["warps"] if w.get("to") == mid]
        starts += [tuple(c["pos"]) for c in _script_warps() if c["map"] == mid]
        if not starts:
            problems.append(f"{mid}: nothing leads here")
            continue
        seen = set()
        q = deque(starts)
        while q:
            p = q.popleft()
            if p in seen:
                continue
            seen.add(p)
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                n = (p[0] + dx, p[1] + dy)
                if 0 <= n[0] < d["w"] and 0 <= n[1] < d["h"] and n not in seen and not sol[n[1]][n[0]] and n not in people:
                    q.append(n)

        def near(pt):
            x, y = pt
            return any((x + dx, y + dy) in seen for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)))
        for w in d["warps"]:
            if not near(tuple(w["at"])):
                problems.append(f"{mid}: warp {w['at']} can't be reached")
        for n in d["npcs"] + d["trainers"]:
            if not n.get("hidden") and not near(tuple(n["at"])):
                problems.append(f"{mid}: {n['id']} at {n['at']} can't be reached")
        for o in d["objects"]:
            if "interact" in o:
                x, y = o["at"]
                if not any(near((xx, yy)) for xx in range(x - 1, x + o["w"] + 1) for yy in range(y - 1, y + o["h"] + 1)):
                    problems.append(f"{mid}: {o['sprite']} at {o['at']} can't be reached")
        for t in d["triggers"]:
            x, y, w, h = t["rect"]
            if not any((xx, yy) in seen for xx in range(x, x + w) for yy in range(y, y + h)):
                problems.append(f"{mid}: trigger {t['script']} can't be stepped on")
    return problems


def _script_warps():
    out = []

    def walk(cmds):
        for c in cmds:
            if c.get("cmd") == "warp":
                out.append(c)
            walk(c.get("then", []))
            walk(c.get("else", []))
    for s in list(SCRIPTS.values()) + list(PATCH_SCRIPTS.values()):
        walk(s)
    return out


def main():
    maps_dir = WORLD / "maps"
    all_maps = {p.stem: json.loads(p.read_text(encoding="utf-8")) for p in maps_dir.glob("*.json")}
    for mid, m in MAPS.items():
        m.d["tiles"] = ["".join(r) for r in m.g]
        all_maps[mid] = m.d
    # every script, scene and trainer referenced must exist
    scripts = json.loads((WORLD / "scripts.json").read_text(encoding="utf-8"))
    scripts.update(SCRIPTS)
    scripts.update(PATCH_SCRIPTS)
    trainers = json.loads((WORLD / "trainers.json").read_text(encoding="utf-8"))
    trainers.update(TRAINERS)
    scenes = {}
    for f in (G / "story" / "dialogue").glob("*.json"):
        if f.name != "islands.json":
            scenes.update(json.loads(f.read_text(encoding="utf-8")))
    scenes.update(DLG)
    story_enc = json.loads((G / "story" / "encounters.json").read_text(encoding="utf-8"))
    problems = check(all_maps)
    speakers = set(json.loads((G / "story" / "characters.json").read_text(encoding="utf-8"))) | set(SPEAKERS)
    for sid, ls in DLG.items():
        for l in ls:
            if l["s"] not in speakers:
                problems.append(f"scene {sid}: unknown speaker {l['s']}")

    def walk(cmds, where):
        for c in cmds:
            k = c.get("cmd")
            if k == "scene" and c["id"] not in scenes:
                problems.append(f"{where}: missing scene {c['id']}")
            if k == "battle" and "trainer" in c and c["trainer"] not in trainers:
                problems.append(f"{where}: missing trainer {c['trainer']}")
            walk(c.get("then", []), where)
            walk(c.get("else", []), where)
    for sid, cmds in list(SCRIPTS.items()) + list(PATCH_SCRIPTS.items()):
        walk(cmds, sid)
    for mid, d in all_maps.items():
        if mid not in MAPS:
            continue
        for item in d["warps"] + d["triggers"] + d["npcs"] + d["auto"] + [o["interact"] for o in d["objects"] if "interact" in o]:
            s = item.get("script")
            if s and s not in scripts:
                problems.append(f"{mid}: missing script {s}")
        if d.get("encounters") and d["encounters"] not in ENC:
            problems.append(f"{mid}: missing encounter table {d['encounters']}")
    for tid, t in TRAINERS.items():
        if "encounter" in t and t["encounter"] not in story_enc:
            problems.append(f"trainer {tid}: unknown story encounter {t['encounter']}")
    critters = {c["id"] for c in json.loads((G / "data" / "critters.json").read_text(encoding="utf-8"))["critters"]}
    for tid, t in list(TRAINERS.items()) + [(t["id"], t) for m in MAPS.values() for t in m.d["trainers"]]:
        for cid, _lv in t["team"] + t.get("partner", {}).get("team", []):
            cid = cid.rstrip("*")
            if cid not in critters and cid != "rival_starter":
                problems.append(f"trainer {tid}: unknown critter {cid}")
    for k, e in ENC.items():
        for lst in ("grass", "roam", "water", "cave"):
            for en in e.get(lst, []):
                if en["id"] not in critters:
                    problems.append(f"encounters {k}: unknown critter {en['id']}")
    if problems:
        print("PROBLEMS:")
        for p in problems:
            print("  " + p)
        sys.exit(1)
    for mid, m in MAPS.items():
        (maps_dir / f"{mid}.json").write_text(json.dumps(m.d, indent=1), encoding="utf-8")
    (WORLD / "scripts.json").write_text(json.dumps(scripts, indent=1, ensure_ascii=False), encoding="utf-8")
    (WORLD / "trainers.json").write_text(json.dumps(trainers, indent=1, ensure_ascii=False), encoding="utf-8")
    enc_all = json.loads((WORLD / "encounters.json").read_text(encoding="utf-8"))
    enc_all.update(ENC)
    (WORLD / "encounters.json").write_text(json.dumps(enc_all, indent=1, ensure_ascii=False), encoding="utf-8")
    DLG["_comment"] = "Written by tools/data/make_islands.py (overworld dialogue for the islands). Edit there, not here."
    (G / "story" / "dialogue" / "islands.json").write_text(json.dumps(DLG, indent=1, ensure_ascii=False), encoding="utf-8")
    chars = json.loads((G / "story" / "characters.json").read_text(encoding="utf-8"))
    chars.update(SPEAKERS)
    (G / "story" / "characters.json").write_text(json.dumps(chars, indent=1, ensure_ascii=False), encoding="utf-8")
    print(f"OK: {len(MAPS)} maps, {len(SCRIPTS) + len(PATCH_SCRIPTS)} scripts, {len(TRAINERS)} story trainers, "
          f"{sum(len(m.d['trainers']) for m in MAPS.values())} map trainers, {len(DLG) - 1} dialogue scenes")


if __name__ == "__main__":
    main()
