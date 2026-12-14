import glob
import json
import os
import re

ROOT = r"F:\CritterClash\game"

# Recursively polish ONLY human-readable text values (never keys, IDs, or filenames!)
TEXT_KEYS = {"t", "text", "title", "desc", "summary", "hint", "prompt", "say", "line", "lines", "bio", "blurb", "note", "role"}

REPLACEMENTS = [
    (re.compile(r"\bFossilwright Barn\b"), "Prof. Valencius's Research Lab"),
    (re.compile(r"\bfossilwright barn\b"), "Prof. Valencius's Research Lab"),
    (re.compile(r"\bbarn lab\b", re.I), "Research Lab"),
    (re.compile(r"\btether charms\b", re.I), "Poké Balls"),
    (re.compile(r"\btether charm\b", re.I), "Poké Ball"),
    (re.compile(r"\bcapture charms\b", re.I), "Poké Balls"),
    (re.compile(r"\bcapture charm\b", re.I), "Poké Ball"),
    (re.compile(r"\bCharms\b"), "Poké Balls"),
    (re.compile(r"\bcharms\b"), "Poké Balls"),
    (re.compile(r"\bCharm\b"), "Poké Ball"),
    (re.compile(r"\bcharm\b"), "Poké Ball"),
    (re.compile(r"\bCritters\b"), "Pokémon"),
    (re.compile(r"\bcritters\b"), "Pokémon"),
    (re.compile(r"\bCritter\b"), "Pokémon"),
    (re.compile(r"\bcritter\b"), "Pokémon"),
    (re.compile(r"\bAmberquaza\b"), "Solaryx"),
    (re.compile(r"\bAmbervoir\b"), "Sylveris"),
]


def polish_str(s):
    orig = s
    for pat, rep in REPLACEMENTS:
        s = pat.sub(rep, s)
    return s, (s != orig)


def walk(obj, key=None):
    changed = 0
    if isinstance(obj, dict):
        for k, v in obj.items():
            if isinstance(v, str):
                # Only rewrite dialogue / display text keys, never IDs/flags/sprites/scripts
                if k in TEXT_KEYS or (k == "say" or k == "label"):
                    nv, ch = polish_str(v)
                    if ch:
                        obj[k] = nv
                        changed += 1
            elif isinstance(v, (dict, list)):
                changed += walk(v, k)
    elif isinstance(obj, list):
        for i, item in enumerate(obj):
            if isinstance(item, str) and key in TEXT_KEYS:
                nv, ch = polish_str(item)
                if ch:
                    obj[i] = nv
                    changed += 1
            elif isinstance(item, (dict, list)):
                changed += walk(item, key)
    return changed


targets = sorted(
    glob.glob(os.path.join(ROOT, "story", "**", "*.json"), recursive=True)
    + [
        os.path.join(ROOT, "world", "scripts.json"),
        os.path.join(ROOT, "world", "quests.json"),
    ]
)

total_changes = 0
for p in targets:
    data = json.load(open(p, encoding="utf-8"))
    c = walk(data)
    if c > 0:
        with open(p, "w", encoding="utf-8") as f:
            json.dump(data, f, indent=1, ensure_ascii=False)
        print(f"Polished {os.path.basename(p):28s}: {c} text lines updated")
        total_changes += c
    else:
        print(f"Clean    {os.path.basename(p):28s}: 0 changes needed")

print(f"Total dialogue/story text lines polished: {total_changes}")
