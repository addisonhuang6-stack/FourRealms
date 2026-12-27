"""Blender 5, one orthographic render for all 192 poses of each miniature."""
import sys,math,json
from pathlib import Path
import bpy,numpy as np
from mathutils import Matrix, Vector
sys.path.insert(0,str(Path(__file__).parent))
import figures
args=sys.argv[sys.argv.index("--")+1:]
out=Path(args[0]).resolve()
out.mkdir(exist_ok=True,parents=True)
src=Path(args[1]).resolve() if len(args)>1 else None
names=list(figures.DESIGNS)
if src:
    names+=["hell-"+i for i in ("bird","ram","ember","knight","liar","tidelord")]
    names+=["navy-"+p.stem for p in sorted((src/"navy").glob("*.glb"))]
def bake(name):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc=bpy.context.scene
    sc.render.fps=30
    if name in figures.DESIGNS:
        rig,parts=figures.generate(name)
    else:
        bpy.ops.import_scene.gltf(filepath=str(src/(name.replace("navy-","navy/")+".glb")))
        rig=next(o for o in sc.objects if o.type=="ARMATURE")
        parts=[o for o in sc.objects if o.type=="MESH" and any(m.type=="ARMATURE" for m in o.modifiers)]
        assert parts
        raw=(src/(name.replace("navy-","navy/")+".glb")).read_bytes()
        doc=json.loads(raw[20:20+int.from_bytes(raw[12:16],"little")])
        colors={m['name']:m.get('pbrMetallicRoughness',{}).get('baseColorFactor',[1,1,1,1]) for m in doc['materials']}
        for mat in bpy.data.materials:
            if mat.name in colors: mat.diffuse_color=colors[mat.name]
    rig.animation_data_create()
    for t in rig.animation_data.nla_tracks:t.mute=True
    projects=[]
    extent=.01
    up=Vector((0,.5,math.sqrt(.75)))
    eye=Vector((0,-math.sqrt(.75),.5))
    for clip in ("Idle","Walk","Attack","Death"):
        cand={"Walk":["Walk","Fly","Move"],"Death":["Death","Sink"]}.get(clip,[clip])
        act=next((a for a in bpy.data.actions if a.name in cand),bpy.data.actions.get("Idle"))
        assert act,(name,[a.name for a in bpy.data.actions])
        rig.animation_data.action=act
        if act.slots:rig.animation_data.action_slot=act.slots[0]
        start,end=act.frame_range
        for frame in range(6):
            t=start+(end-start)*frame/(6 if clip in ("Idle","Walk") else 5)
            sc.frame_set(math.floor(t),subframe=t-math.floor(t))
            deps=bpy.context.evaluated_depsgraph_get()
            frozen=[]
            for ob in parts:
                ev=ob.evaluated_get(deps)
                data=bpy.data.meshes.new_from_object(ev)
                data.transform(ev.matrix_world)
                frozen.append(data)
                vs=np.empty(len(data.vertices)*3,dtype=np.float32)
                data.vertices.foreach_get('co',vs)
                vs=vs.reshape((-1,3))
                if not projects:
                    focus=(.91 if name in figures.DESIGNS else max(.05,float(vs[:,2].max())*.46))
                r=np.linalg.norm(vs[:,:2],axis=1)
                extent=max(extent,float(r.max()),float((np.abs(vs[:,2]-focus)*up.z+r*.5).max()))
            projects.append(frozen)
    for obj in list(sc.objects): bpy.data.objects.remove(obj,do_unlink=True)
    span=extent*2.15
    for col,meshes in enumerate(projects):
        for row in range(8):
            for me in meshes:
                obj=bpy.data.objects.new("Pose",me)
                sc.collection.objects.link(obj)
                obj.rotation_euler.z=math.pi-row*math.pi/4
                obj.location=Vector(((col-11.5)*span,0,-focus))+up*((3.5-row)*span)
    bpy.ops.object.camera_add()
    cam=bpy.context.object
    cam.data.type='ORTHO'
    cam.data.ortho_scale=24*span
    cam.location=eye*55
    cam.rotation_euler=(-eye).to_track_quat('-Z','Y').to_euler()
    sc.camera=cam
    sc.render.engine='BLENDER_WORKBENCH'
    sh=sc.display.shading
    sh.light='STUDIO'
    sh.studio_light='paint.sl'
    sh.studiolight_rotate_z=.42
    sh.color_type='MATERIAL'
    sh.show_cavity=True
    sh.cavity_type='BOTH'
    sh.show_shadows=True
    sh.show_object_outline=True
    sh.object_outline_color=(.03,.018,.012)
    sc.display.render_aa='8'
    sc.view_settings.view_transform='Standard'
    sc.view_settings.exposure=.42
    size=112
    sc.render.dither_intensity=0
    sc.render.image_settings.compression=78
    sc.render.resolution_x=24*size
    sc.render.resolution_y=8*size
    sc.render.resolution_percentage=100
    sc.render.film_transparent=True
    sc.render.image_settings.color_mode="RGBA"
    sc.render.filepath=str(out/(name+".png"))
    bpy.ops.render.render(write_still=True)
    (out/(name+".json")).write_text(json.dumps(dict(elevation=30,size=size,scale=span,anchor=size*(.5+focus*up.z/span),clips=dict(idle=[0,6],walk=[6,6],attack=[12,6],death=[18,6]))))
    print("BAKED",name,span,flush=True)
for name in (args[2:] or names):
    if len(args)>2 or not (out/(name+".json")).exists():bake(name)

