"""Assemble an isolated Godot project from this slice and shared art."""
from pathlib import Path
import argparse
import shutil
import tempfile

source = Path(__file__).resolve().parent
repo = source.parent
stage = Path(tempfile.gettempdir()) / "shelter-ridge" / "game"
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("directory", nargs="?", type=Path, default=stage)
parser.add_argument("--android", action="store_true", help="Enable mobile textures and launcher icon before import")
args = parser.parse_args()
stage = args.directory.resolve()
if stage == repo or repo in stage.parents or stage in repo.parents:
    raise SystemExit("Use a separate staging directory outside the checkout.")
if stage.exists() and any(stage.iterdir()) and not (stage / ".ridge-stage").exists():
    raise SystemExit("Choose an empty staging directory.")
stage.mkdir(parents=True, exist_ok=True)
(stage / ".ridge-stage").touch()
files = ["assets/fonts/DroidSansFallbackFull.ttf", "assets/fonts/DejaVuSans.ttf",
         "assets/fonts/DejaVuSans-LICENSE.txt", "assets/fonts/DroidSansFallback-LICENSE.txt",
         "assets/audio/wind_open.wav", "assets/audio/wind_muffled.wav",
         "assets/models/char_survivor.glb", "scripts/player/hiker_visual.gd",
         "assets/models/fallen_log_A.glb", "assets/models/fallen_log_B.glb",
         "assets/models/rock_outcrop_A.glb", "assets/models/rock_outcrop_B.glb", "assets/models/rock_outcrop_C.glb",
         "assets/models/spruce_near_A.glb", "assets/models/spruce_near_B.glb", "assets/models/spruce_near_C.glb"]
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
if args.android:
    # Keep the editor project portable. Apply the same two export settings as the signed builds.
    shutil.copy2(repo / "icon.svg", stage / "icon.svg")
    settings = stage / "project.godot"
    text = settings.read_text(encoding="utf-8")
    for section, option in (("application", 'config/icon="res://icon.svg"'),
                            ("rendering", "textures/vram_compression/import_etc2_astc=true")):
        if option.partition("=")[0] + "=" not in text:
            header = f"[{section}]"
            if header not in text:
                raise SystemExit(f"Missing {header} in project.godot")
            text = text.replace(header, header + "\n" + option, 1)
    settings.write_bytes(text.encode("utf-8"))
print(stage)
