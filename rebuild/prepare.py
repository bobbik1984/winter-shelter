"""Assemble an isolated Godot project from this slice and shared art."""
from pathlib import Path
import shutil
import sys
import tempfile

source = Path(__file__).resolve().parent
repo = source.parent
stage = Path(tempfile.gettempdir()) / "shelter-ridge" / "game"
if len(sys.argv) > 1:
    stage = Path(sys.argv[1]).resolve()
if stage == repo or repo in stage.parents or stage in repo.parents:
    raise SystemExit("Use a separate staging directory outside the checkout.")
if stage.exists() and any(stage.iterdir()) and not (stage / ".ridge-stage").exists():
    raise SystemExit("Choose an empty staging directory.")
stage.mkdir(parents=True, exist_ok=True)
(stage / ".ridge-stage").touch()
files = ["assets/fonts/DroidSansFallbackFull.ttf", "assets/fonts/DejaVuSans.ttf",
         "assets/fonts/DejaVuSans-LICENSE.txt", "assets/fonts/DroidSansFallback-LICENSE.txt",
         "assets/audio/wind_open.wav", "assets/audio/wind_muffled.wav",
         "assets/models/char_survivor.glb", "scripts/player/hiker_visual.gd"]
for kind in ("RaisedCave", "SnowTrench", "LeanTo", "FallenLog"):
    for suffix in ("", "_section"):
        files.append(f"assets/models/shelters/{kind}{suffix}.glb")
for name in files:
    (stage / name).parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(repo / name, stage / name)
for p in (source / "game").rglob("*"):
    if p.is_file() and p.suffix in {".gd", ".tscn", ".tres", ".godot", ".gdshader"}:
        dest = stage / p.relative_to(source / "game")
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(p, dest)
print(stage)
