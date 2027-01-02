"""Blender 5, one orthographic render for all 280 poses of each miniature."""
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
ELITES={"hell-pyre":"hell-liar","hell-harrier":"hell-bird","hell-reaver":"hell-knight","hell-crusher":"hell-ram"}
CLIPS={"Idle":6,"Walk":6,"Attack":8,"Death":6,"Hit":4,"Block":5}
columns=sum(CLIPS.values())
names=list(figures.DESIGNS)
if src:
    names+=list(ELITES)
    names+=["hell-"+i for i in ("bird","ram","ember","knight","liar","tidelord")]
    names+=["navy-"+p.stem for p in sorted((src/"navy").glob("*.glb"))]
def imported_motion(rig,name,clip,t):
    # Pose imported skeletons in armature space, preserving each joint basis.
    def turn(key,x=0,y=0,z=0):
        bone=rig.pose.bones.get(key)
        if not bone:return
        basis=bone.bone.matrix_local.to_quaternion()
        q=Matrix.Rotation(x,3,'X')@Matrix.Rotation(y,3,'Y')@Matrix.Rotation(z,3,'Z')
        bone.rotation_mode='QUATERNION'
        bone.rotation_quaternion=bone.rotation_quaternion@basis.inverted()@q.to_quaternion()@basis
    p='Rider.' if 'Rider.Torso' in rig.pose.bones else ''
    a=math.sin(math.pi*t)
    if clip=='Block':
        s=min(1,t*4,(1-t)*4)
        turn(p+'Torso',-.32*s,0,.33*s)
        turn(p+'UpperArm.L',-1.27*s,0,.55*s)
        turn(p+'Hand.L',1.1*s)
        turn(p+'UpperArm.R',-.77*s,0,-.6*s)
        turn(p+'Head',-.36*s)
        turn('Body',-.22*s)
        turn('HorseNeck',-.27*s)
        for side,sign in [('L',-1),('R',1)]:
            turn('Wing.'+side,0,-sign*.95*s,-sign*.84*s)
            turn('Oars.'+side,0,-sign*.6*s)
        if name.startswith('navy-'):turn('Root',-.11*s,.19*s,.13*s)
    elif clip=='Hit':
        turn(p+'Torso',.26*a,-.26*a)
        turn(p+'Head',.19*a)
        turn('Root',.05*a,-.15*a)
    elif clip=='Attack':
        swing=math.exp(-((t-.57)/.18)**2)
        if name not in ['hell-liar','hell-pyre']:
            turn(p+'Hand.R',2.53*swing)
            turn(p+'Torso',-.16*swing,0,-.46*swing)
        else:
            for side in ['L','R']:turn('UpperArm.'+side,-.79*a)
        turn('Body',-.21*swing)
        if name.startswith('navy-'):turn('Root',.10*swing,-.08*swing)
    elif clip=='Idle':
        turn(p+'Head',0,0,.16*math.sin(t*math.tau))
        turn('Body',.07*math.sin(t*math.tau))
    bpy.context.view_layer.update()

def trophies(rig,name):
    from types import SimpleNamespace
    m=figures.Miniature(SimpleNamespace(ob=rig,defs=rig.data.bones),name)
    kind=ELITES.get(name,name)
    # Faceted armour and cinders follow the skeleton, including the hands
    # and horse. The silhouettes must survive a small isometric projection.
    for side,sign in [('L',-1),('R',1)]:
        if kind=='hell-ram':
            for i in range(4):
                y=-.25+.237*i
                m.oval((sign*.205,y,.93),(.177,.19,.23),"mail" if i%2 else "lacquer","Body",7,4)
                m.rod((sign*.31,y,.79),(sign*.35,y+.11,1.08),.032,.018,"rust","Body",5)
            m.rod((sign*.18,-.54,.79),(sign*.37,-.76,1.14),.109,.018,"cream","Head")
            m.oval((sign*.19,-.731,.76),(.062,.073,.047),"scarlet","Head",7,4)
        if kind=='hell-ember':
            m.oval((sign*.146,0,.96),(.098,.113,.103),"lacquer","UpperArm."+side,7,4)
            m.rod((0,-.145,.89),(sign*.112,-.134,1.015),.029,.019,"scarlet","Torso",6)
            m.oval((sign*.041,-.084,1.138),(.031,.026,.017),"straw","Head",7,4)
            if sign==1:
                m.rod((.22,-.096,.69),(.27,-.18,1.21),.046,.075,"dark","Hand.R")
                m.rod((.27,-.18,1.18),(.28,-.19,1.32),.076,.03,"rust","Hand.R")
                m.rod((.28,-.19,1.3),(.28,-.19,1.36),.04,.016,"straw","Hand.R")
        if kind=='hell-knight':
            m.rod((sign*.15,.02,1.78),(sign*.25,.10,2.06),.073,.008,"cream","Rider.Head")
            m.oval((sign*.21,0,1.57),(.15,.22,.16),"mail","Rider.UpperArm."+side,7,4)
            m.rod((sign*.10,-.56,1.36),(sign*.18,-.656,1.55),.065,.009,"cream","HorseHead")
            m.rod((sign*.19,-.22,.62),(sign*.19,.295,.52),.12,.123,"oxide","Horse")
            m.rod((sign*.19,-.22,.56),(sign*.19,.29,.46),.054,.044,"bronze","Horse")
        if kind=='hell-tidelord':
            for i in range(3):
                m.rod((sign*.36,0,1.9-.085*i),(sign*(.62+i*.081),.24,2.43-i*.22),.141,.009,"cream","Torso")
                m.rod((0,-.28,1.63-i*.156),(sign*.33,-.22,1.83-i*.156),.041,.067,"bronze" if i==0 else "cream","Torso")
        if kind=='hell-bird':
            m.rod((sign*.1,-.055,.89),(sign*.56,-.012,1.01),.081,.038,"cream","Wing."+side)
            m.rod((sign*.48,0,1.02),(sign*.97,.21,.83),.048,.008,"cream","Wingtip."+side)
        if kind=='hell-liar':
            m.rod((sign*.18,0,1.39),(sign*.28,.069,1.74),.16,.018,"oxide","Torso")
            m.rod((sign*.066,-.16,1.77),(0,-.165,1.55),.059,.01,"cream","Head")
        if name=='hell-crusher':
            for i in range(4):
                m.rod((sign*.23,-.35+.3*i,.94),(sign*.44,-.52+.34*i,1.44-.06*i),.16,.003,"cream","Body")
            m.rod((sign*.22,-.58,.74),(sign*.31,-1.24,.89),.14,.006,"bronze","Head")
        elif name=='hell-harrier':
            for i in range(4):
                m.rod((sign*(.43+.17*i),0,.87),(sign*(.61+.21*i),.64-.05*i,1.11),.084,.004,"edge","Wing."+side if i<2 else "Wingtip."+side)
        elif name=='hell-reaver':
            m.rod((sign*.15,0,1.95),(sign*.48,.08,2.34),.116,.006,"cream","Rider.Head")
            m.rod((sign*.16,-.5,1.29),(sign*.18,-.92,1.61),.092,.006,"indigo","HorseHead")
        elif name=='hell-pyre':
            m.rod((sign*.2,0,1.35),(sign*.35,.19,2.02),.148,.005,"scarlet","Torso")
            m.oval((sign*.32,-.16,1.06),(.15,.16,.2),"bronze","Hand."+side)
            m.rod((sign*.32,-.16,1.10),(sign*.32,-.19,1.55),.151,.003,"straw","Hand."+side)
    m.finish()
    return m.rig.mesh

def bake(name):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc=bpy.context.scene
    sc.render.fps=30
    if name in figures.DESIGNS:
        rig,parts=figures.generate(name)
    else:
        source=ELITES.get(name,name)
        bpy.ops.import_scene.gltf(filepath=str(src/(source.replace("navy-","navy/")+".glb")))
        rig=next(o for o in sc.objects if o.type=="ARMATURE")
        parts=[o for o in sc.objects if o.type=="MESH" and any(m.type=="ARMATURE" for m in o.modifiers)]
        assert parts
        raw=(src/(source.replace("navy-","navy/")+".glb")).read_bytes()
        doc=json.loads(raw[20:20+int.from_bytes(raw[12:16],"little")])
        colors={m['name']:m.get('pbrMetallicRoughness',{}).get('baseColorFactor',[1,1,1,1]) for m in doc['materials']}
        for mat in bpy.data.materials:
            if mat.name in colors: mat.diffuse_color=colors[mat.name]
        if name.startswith("hell-"):parts.append(trophies(rig,name))
    rig.animation_data_create()
    for t in rig.animation_data.nla_tracks:t.mute=True
    projects=[]
    extent=.01
    up=Vector((0,.5,math.sqrt(.75)))
    eye=Vector((0,-math.sqrt(.75),.5))
    for clip,n in CLIPS.items():
        cand={"Walk":["Walk","Fly","Move"],"Death":["Death","Sink"]}.get(clip,[clip])
        act=next((a for a in bpy.data.actions if a.name in cand),bpy.data.actions.get("Idle"))
        assert act,(name,[a.name for a in bpy.data.actions])
        rig.animation_data.action=act
        if act.slots:rig.animation_data.action_slot=act.slots[0]
        start,end=act.frame_range
        for frame in range(n):
            phase=frame/(n if clip in ("Idle","Walk") else n-1)
            t=start+(end-start)*phase
            sc.frame_set(math.floor(t),subframe=t-math.floor(t))
            if name not in figures.DESIGNS:imported_motion(rig,name,clip,phase)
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
                if not projects and len(frozen)==1:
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
                obj.location=Vector(((col-(columns-1)*.5)*span,0,-focus))+up*((3.5-row)*span)
    bpy.ops.object.camera_add()
    cam=bpy.context.object
    cam.data.type='ORTHO'
    cam.data.ortho_scale=columns*span
    cam.location=eye*55
    cam.rotation_euler=(-eye).to_track_quat('-Z','Y').to_euler()
    sc.camera=cam
    sc.render.engine='BLENDER_WORKBENCH'
    sh=sc.display.shading
    sh.light='STUDIO'
    sh.studio_light='paint.sl'
    sh.studiolight_rotate_z=.23
    sh.color_type='MATERIAL'
    sh.show_cavity=True
    sh.cavity_type='BOTH'
    sh.show_shadows=name in figures.DESIGNS or name in ("hell-ram","hell-ember")
    sh.show_object_outline=False
    sh.object_outline_color=(.03,.018,.012)
    sc.display.render_aa='16' if sh.show_shadows else '8'
    sc.view_settings.view_transform='Standard'
    sc.view_settings.exposure=.51
    # The longest weapons need extra canvas without reducing the pixels per
    # metre on the body. Render oversized, trim individual frames on export.
    size=min(336,4*math.ceil(max(196,span*54)/4)) if name in figures.DESIGNS else 228
    # Heavy beasts project larger than human infantry at the same zoom.
    size={"hell-tidelord":368,"hell-crusher":288,"hell-ram":260}.get(name,size)
    sc.render.dither_intensity=0
    sc.render.image_settings.compression=78
    sc.render.resolution_x=columns*size
    sc.render.resolution_y=8*size
    sc.render.resolution_percentage=100
    sc.render.film_transparent=True
    sc.render.image_settings.color_mode="RGBA"
    sc.render.filepath=str(out/(name+".png"))
    bpy.ops.render.render(write_still=True)
    (out/(name+".json")).write_text(json.dumps(dict(elevation=30,size=size,scale=span,anchor=size*(.5+focus*up.z/span),clips={k.lower():[sum(list(CLIPS.values())[:i]),n] for i,(k,n) in enumerate(CLIPS.items())})))
    print("BAKED",name,span,flush=True)
for name in (args[2:] or names):
    if len(args)>2 or not (out/(name+".json")).exists():bake(name)

