def render(name,w,d):
    geo=bpy.data.meshes.new(name)
    geo.from_pydata(verts,[],faces)
    geo.update()
    ob=bpy.data.objects.new(name,geo)
    sc.collection.objects.link(ob)
    geo.materials.append(mat)
    pigment=geo.color_attributes.new(name="pigment",type="FLOAT_COLOR",domain="CORNER")
    ember=geo.attributes.new("ember","FLOAT","FACE")
    pigment=geo.color_attributes["pigment"]
    data=[]
    for c,f in zip(colors,faces): data.extend((*rgb(c),1.0)*len(f))
    pigment.data.foreach_set("color",data)
    ember.data.foreach_set("value",[1.4 if c in (FIRE,LIGHT) else 0 for c in colors])
    cam=sc.camera
    vec=Vector((cos(EL)/sqrt(2),-cos(EL)/sqrt(2),sin(EL)))
    cam.rotation_euler=(-vec).to_track_quat("-Z","Y").to_euler()
    u=Vector((1,1,0)).normalized()
    v=vec.cross(u)
    px=[Vector(a).dot(u)*PPU for a in verts]
    py=[Vector(a).dot(v)*PPU for a in verts]
    lo,hi=floor(min(px))-4,ceil(max(px))+4
    bottom,top=floor(min(py))-4,ceil(max(py))+4
    width,height=hi-lo,top-bottom
    cam.location=vec*30+u*((lo+hi)*.5/PPU)+v*((bottom+top)*.5/PPU)
    cam.data.ortho_scale=max(width,height)/PPU
    sc.render.resolution_x=width
    sc.render.resolution_y=height
    sc.render.filepath=str(OUT/(name+".png"))
    bpy.ops.render.render(write_still=True)
    (OUT/(name+".json")).write_text(json.dumps(dict(footprint=[w,d],pivot=[-lo,top],ppu=PPU,elevation=30,pixels=[width,height])))
    print("DONE",name,width,height,len(geo.polygons),flush=True)
    bpy.data.objects.remove(ob,do_unlink=True)
    bpy.data.meshes.remove(geo)
    verts.clear();faces.clear();colors.clear()

def produce(name,dims):
    global culture,wall,ivory,wood,roof,slate,trim,flag
    culture,kind=name.split("-",1)
    wall,ivory,wood,roof,slate,trim,flag=palettes[culture]
    rng.seed(zlib.crc32(name.encode()))
    w,d=dims
    if culture=="hell": nether(kind)
    elif culture=="road": road(kind)
    elif kind=="keep":keep()
    else: civic(kind,w,d)
    render(name,w,d)
items={f"{c}-{k}":v for c in ["europe","islam","east"] for k,v in footprints.items()}
items.update({"hell-keep":(5,5),"hell-gate":(2,2),"road-straight":(1,1),"road-corner":(1,1),"road-cross":(1,1)})
for key,dims in items.items():
    if not ARGS[1:] or key in ARGS[1:] or "missing" in ARGS[1:] and not (OUT/(key+".json")).exists():
        produce(key,dims)

if "town" in ARGS[1:]:
    exec(Path(__file__).with_name("town.py").read_text())

if "ramparts" in ARGS[1:]:
    exec(Path(__file__).with_name("ramparts.py").read_text())
