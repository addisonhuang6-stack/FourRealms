"""Validate the packed, directional atlases before install."""
import sys,json,shutil
from pathlib import Path
from PIL import Image

root=Path(__file__).resolve().parents[2]/"assets"/"sprites"
src=Path(sys.argv[1])
index=root/"manifest.json"
art=json.loads(index.read_text())
pending={}
for path in sorted(src.glob("*.json")):
    key=path.stem
    rec=json.loads(path.read_text())
    moves=["sweep","slash","cleave","thrust"] if key.startswith("hell-") else []
    assert rec.get("strikes",[])==moves
    assert set(rec["clips"])=={"idle","walk","attack","death","block","hit",*moves}
    if moves:
        assert [rec["clips"][k] for k in moves]==[[12,8],[35,8],[43,8],[51,8]]
    assert len(rec["frames"])==8*rec["columns"]==(472 if moves else 280) and len(rec["bounds"])==8
    with Image.open(path.with_suffix(".png")) as img:
        assert img.mode=="RGBA" and max(img.size)<=4096
        alpha=img.getchannel("A")
        for col,(x,y,w,h,left,top) in enumerate(rec["frames"]):
            assert x>=8 and y>=8 and x+w+8<=img.width and y+h+8<=img.height
            assert 0<left<left+w<rec["size"] and 0<top<top+h<rec["size"]
            # Check a six-pixel transparent gutter for adjacent mip levels.
            assert alpha.crop((x-6,y-6,x+w+6,y+h+6)).getbbox()==(6,6,6+w,6+h),(key,col)
    pending[key]=rec
    print(key,rec["size"],img.size)
assert pending
for key,rec in pending.items():
    art[key]=rec
    shutil.copyfile(src/(key+".png"),root/(key+".png"))
    imp=root/(key+".png.import")
    if imp.exists():
        text=imp.read_text().replace("mipmaps/generate=false","mipmaps/generate=true")
        if text!=imp.read_text():imp.write_text(text)
index.write_text(json.dumps(art,separators=(",",":"))+"\n")

