"""Redraws every critter in the house style, one at a time, resumable.
- Only one copy can run (tools/raw/redraw.lock holds the PID; a stale lock from a dead process is replaced).
- Each finished critter gets a marker in tools/raw/redraw_done/, so a re-run skips it. Delete the folder to start over.
- Log: tools/raw/redraw.log. Run: python -I tools/redraw-all.py"""
import json, os, subprocess, sys, time
from pathlib import Path
ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "tools" / "raw"
LOCK = RAW / "redraw.lock"
DONE = RAW / "redraw_done"
LOG = RAW / "redraw.log"


def alive(pid):
    r = subprocess.run(["tasklist", "/FI", f"PID eq {pid}", "/NH"], capture_output=True, text=True)
    return str(pid) in r.stdout


def log(msg):
    with open(LOG, "a", encoding="utf-8") as f:
        f.write(time.strftime("%H:%M ") + msg + "\n")


def main():
    if LOCK.exists():
        pid = int(LOCK.read_text() or 0)
        if pid and alive(pid):
            print(f"another redraw is running (PID {pid}); not starting a second one")
            return
    LOCK.write_text(str(os.getpid()))
    DONE.mkdir(parents=True, exist_ok=True)
    crit = json.loads((ROOT / "game" / "data" / "critters.json").read_text(encoding="utf-8"))["critters"]
    first = [c["id"] for c in crit if c["id"] == "ambrix" or c.get("from") == "ambrix"]
    order = first + [c["id"] for c in crit if c["id"] not in first and not c.get("token")]
    todo = [i for i in order if not (DONE / i).exists()]
    log(f"start: {len(todo)} of {len(order)} critters to draw")
    try:
        for n, cid in enumerate(todo, 1):
            t0 = time.time()
            r = subprocess.run([sys.executable, "-I", str(ROOT / "tools" / "make-critters.py"), "--redo-base", cid],
                               capture_output=True, text=True, cwd=ROOT)
            warn = [l.strip() for l in r.stdout.splitlines() if "WARNING" in l]
            if r.returncode:
                log(f"FAILED {cid}: {(r.stderr or r.stdout)[-300:].strip()}")
                continue
            (DONE / cid).write_text("ok")
            log(f"{n}/{len(todo)} {cid} done in {(time.time() - t0) / 60:.1f} min" + (f" ({len(warn)} pose warnings)" if warn else ""))
    finally:
        LOCK.unlink(missing_ok=True)
    log("REDRAW DONE")


if __name__ == "__main__":
    main()
