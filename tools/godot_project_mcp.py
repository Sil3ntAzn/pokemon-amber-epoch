# tools/godot_project_mcp.py
"""Small MCP server for the Critter Clash Godot project (needs: pip install fastmcp).

Tools: list_project_files, inspect_autoloads, validate_gdscript, run_godot_scene.
Defaults: GODOT_PROJECT_DIR = this repo's game/ folder, GODOT_PATH = the winget Godot 4.7.2 console build.
Run: python tools/godot_project_mcp.py   (stdio transport)
"""
import os
import subprocess
from pathlib import Path

from fastmcp import FastMCP

mcp = FastMCP("Godot 4 Project MCP")

_DEFAULT_PROJECT = Path(__file__).resolve().parent.parent / "game"
_DEFAULT_GODOT = Path(os.environ.get("LOCALAPPDATA", "")) / "Microsoft" / "WinGet" / "Packages" / \
    "GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe" / "Godot_v4.7.2-stable_win64_console.exe"

PROJECT_DIR = Path(os.environ.get("GODOT_PROJECT_DIR", str(_DEFAULT_PROJECT))).resolve()
GODOT_BIN = os.environ.get("GODOT_PATH", str(_DEFAULT_GODOT) if _DEFAULT_GODOT.exists() else "godot")


def _safe_project_path(rel_path: str) -> Path:
    target = (PROJECT_DIR / rel_path).resolve()
    if not target.is_relative_to(PROJECT_DIR):   # (a plain startswith would let "game2/" through)
        raise ValueError("Path escapes GODOT_PROJECT_DIR.")
    return target


@mcp.tool
def list_project_files(subdir: str = "", extensions: list[str] | None = None) -> list[str]:
    """List Godot project files (defaults to .gd, .tscn, .tres) inside an optional subdirectory."""
    exts = set(extensions or [".gd", ".tscn", ".tres"])
    base = _safe_project_path(subdir)
    if not base.exists():
        return [f"Directory not found: {base}"]
    results: list[str] = []
    for path in sorted(base.rglob("*")):
        if path.is_file() and path.suffix in exts and ".godot" not in path.parts:
            results.append(str(path.relative_to(PROJECT_DIR)))
    return results


@mcp.tool
def inspect_autoloads() -> dict[str, str]:
    """Read project.godot and return all configured [autoload] singletons in load order."""
    proj_file = PROJECT_DIR / "project.godot"
    if not proj_file.exists():
        return {"error": f"project.godot not found in {PROJECT_DIR}"}

    autoloads: dict[str, str] = {}
    in_section = False
    for raw_line in proj_file.read_text(encoding="utf-8").splitlines():
        line = raw_line.strip()
        if line.startswith("["):
            in_section = (line == "[autoload]")
            continue
        if in_section and "=" in line and not line.startswith(";"):
            name, value = line.split("=", 1)
            autoloads[name.strip()] = value.strip().strip('"').lstrip("*")
    return autoloads


@mcp.tool
def validate_gdscript(script_rel_path: str) -> dict[str, object]:
    """Run Godot headless syntax checking on a GDScript file (e.g. 'scripts/view/arena_env.gd').
    Note: scripts that use autoloads (Data, Sfx, DB...) report "Identifier not found" here; that is expected."""
    script_path = _safe_project_path(script_rel_path)
    if not script_path.exists():
        return {"valid": False, "error": f"Script not found: {script_rel_path}"}

    res_path = "res://" + script_path.relative_to(PROJECT_DIR).as_posix()
    cmd = [GODOT_BIN, "--headless", "--path", str(PROJECT_DIR), "--check-only", "--script", res_path]
    proc = subprocess.run(cmd, capture_output=True, text=True, timeout=60)
    return {
        "valid": proc.returncode == 0,
        "exit_code": proc.returncode,
        "stdout": proc.stdout.strip(),
        "stderr": proc.stderr.strip(),
    }


@mcp.tool
def run_godot_scene(scene_res_path: str = "", timeout_sec: int = 10) -> dict[str, object]:
    """Launch the Godot project (or a specific res:// scene) briefly and return console/error logs."""
    cmd = [GODOT_BIN, "--path", str(PROJECT_DIR)]
    if scene_res_path:
        cmd.append(scene_res_path)
    try:
        proc = subprocess.run(cmd, capture_output=True, text=True, timeout=max(2, min(timeout_sec, 60)))
        return {
            "completed": True,
            "exit_code": proc.returncode,
            "stdout": proc.stdout.strip(),
            "stderr": proc.stderr.strip(),
        }
    except subprocess.TimeoutExpired as exc:
        out = exc.stdout.decode(errors="replace") if isinstance(exc.stdout, bytes) else (exc.stdout or "")
        err = exc.stderr.decode(errors="replace") if isinstance(exc.stderr, bytes) else (exc.stderr or "")
        return {
            "completed": False,
            "note": f"Stopped after {timeout_sec}s capture window.",
            "stdout": out.strip(),
            "stderr": err.strip(),
        }


if __name__ == "__main__":
    mcp.run()
