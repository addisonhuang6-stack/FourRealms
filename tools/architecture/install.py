"""Validate the original renders, copy them and preserve all actor clips."""
from pathlib import Path
from PIL import Image
import json,sys,shutil
root=Path(__file__).resolve().parents[2]
folder=Path(sys.argv[1])
target=root/"assets"/"sprites"
index=target/"manifest.json"
records=json.loads(index.read_text())
names=[k for k in records if k.startswith(("europe-","islam-","east-","road-")) or k in ("hell-keep","hell-gate")]
assert len(names)==56, names
if len(sys.argv)>2:
    assert set(sys.argv[2:]).issubset(names)
    names = sys.argv[2:]
for name in sorted(names):
    record=json.loads((folder/(name+".json")).read_text())
    path=folder/(name+".png")
    with Image.open(path) as im:
        assert im.mode=="RGBA" and list(im.size)==record["pixels"]
        bounds=im.getchannel("A").getbbox()
        assert bounds and bounds[0]>0 and bounds[1]>0 and bounds[2]<im.width and bounds[3]<im.height,(name,bounds)
        assert 0<record["pivot"][0]<im.width and 0<record["pivot"][1]<im.height
        record.update(source="tools/architecture/render.py",license="Original Four Realms artwork. No third-party assets.",technical_checks_passed=True)
    records[name]=record
for name in names:
    shutil.copyfile(folder/(name+".png"),target/(name+".png"))
index.write_text(json.dumps(records,separators=(",",":"))+"\n")
print("Verified and installed",len(names),"renders")
