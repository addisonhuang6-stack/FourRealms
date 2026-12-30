"""Install the original rampart renders and their camera registration data."""
import json
import shutil
import sys
from pathlib import Path

dest = Path(__file__).resolve().parents[2] / "assets" / "sprites"
source = Path(sys.argv[1])
manifest = dest / "manifest.json"
catalog = json.loads(manifest.read_text())
keys = []
for culture in ("europe", "islam", "east"):
    names = [culture+"-wall", culture+"-corner"] + [f"facing-{culture}-{i}" for i in range(8)]
    for tier in (0, 1, 3, 4):
        keys.extend(f"{name}-t{tier}" for name in names)
for key in keys:
    entry = json.loads((source / (key+".json")).read_text())
    path = source / (key+".png")
    header = path.read_bytes()[:24]
    assert header.startswith(b"\x89PNG") and entry["footprint"] == [1,1]
    assert entry["pixels"] == [int.from_bytes(header[i:i+4], "big") for i in (16,20)]
    entry["source"] = "tools/architecture/ramparts.py"
    catalog[key] = entry
    shutil.copyfile(path, dest / path.name)
manifest.write_text(json.dumps(catalog, separators=(",",":"))+"\n")
print("Installed", len(keys), "fortification sprites")
