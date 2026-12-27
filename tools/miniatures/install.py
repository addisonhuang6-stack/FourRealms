"""Validate all rendered poses, measure picking bounds and install the atlases."""
import sys,json,shutil
from pathlib import Path
from PIL import Image
root=Path(__file__).resolve().parents[2]/"assets"/"sprites"
src=Path(sys.argv[1])
index=root/"manifest.json"
art=json.loads(index.read_text())
for path in sorted(src.glob('*.json')):
    key=path.stem
    rec=json.loads(path.read_text())
    n=rec['size']
    rec["bounds"]=[]
    with Image.open(path.with_suffix(".png")) as img:
        assert img.mode=="RGBA" and img.size==(24*n,8*n)
        alpha=img.getchannel("A")
        for i in range(8):
            for j in range(24):
                box=alpha.crop((j*n,i*n,(j+1)*n,(i+1)*n)).getbbox()
                assert box and min(box[:2])>0 and max(box[2:])<n,(key,i,j,box)
                if j==0:rec['bounds'].append(box)
    art[key]=rec
    print(key,rec["bounds"][3],round(rec["anchor"]))
    shutil.copyfile(path.with_suffix(".png"),root/(key+".png"))
index.write_text(json.dumps(art,separators=(",",":"))+"\n")

