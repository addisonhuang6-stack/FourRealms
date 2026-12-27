"""Install the gate and scenery renders emitted by render.py -- <dir> town."""
import json, shutil, sys
from pathlib import Path
from PIL import Image
dest=Path(__file__).resolve().parents[2]/'assets'/'sprites'
source=Path(sys.argv[1])
catalog=json.loads((dest/'manifest.json').read_text())
items=['well','stone-0','stone-1']+['oak-'+str(i) for i in range(4)]
for style in ('europe','east','islam'):
    items+=['ward-'+style]+[f'facing-{style}-{i}' for i in range(8)]
for name in items:
    entry=json.loads((source/(name+'.json')).read_text())
    path=source/(name+'.png')
    with Image.open(path) as im:
        assert list(im.size)==entry['pixels'] and im.mode=='RGBA' and im.getbbox()
    entry['source']='tools/architecture/town.py'
    catalog[name]=entry
    shutil.copyfile(path,dest/path.name)
(dest/'manifest.json').write_text(json.dumps(catalog,separators=(',',':'))+'\n')
print('Installed',len(items),'town sprites')
